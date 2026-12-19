import CoreGraphics
import Foundation
import CoreVideo
import IOSurface
import Metal
import simd

/// The GPU painter: a plan painted in Metal and read back as a picture laid out as `makeCanvas` lays one out, sRGB
/// with premultiplied alpha last, so everything that reads a picture reads this one unchanged.
///
/// A picture is painted `supersample` times its pixels a side under multisampling and reduced by a box, so an edge
/// has sixteen levels of coverage. Its targets are `.rgba8Unorm` and its colors are written sRGB-encoded and
/// premultiplied, blended source over on those values, which is how Core Graphics blends in the canvas the
/// reference is painted in.
package final class MetalPainter {
    /// Pixels a side painted for each pixel of the picture.
    package static let supersample = 2
    /// The samples a pixel of the supersampled target is asked for.
    package static let multisample = 4

    private static let made = Result { try MetalPainter() }

    /// The one painter of the process. Throws where the Mac has no Metal device: the GPU painter never paints with
    /// Core Graphics in its place.
    package static var shared: MetalPainter {
        get throws { try made.get() }
    }

    /// The picture of the plan `plan` builds, painted on the GPU: what a drawing gives for an image. The plan's
    /// time and the paint's are written into the thread's `PaintTiming` where there is one.
    package static func picture(store: PaintStore, _ plan: () throws -> FramePlan) throws -> CGImage {
        let painter = try shared
        var record = PaintTiming.Picture()
        let made = SurfaceCache.shared.made
        let start = PaintTiming.now()
        let plan = try plan()
        record.plan = PaintTiming.since(start)
        let image = try painter.paint(plan, store: store, timing: &record)
        record.surfacesMade = SurfaceCache.shared.made - made
        let compiled = painter.takeCompile()
        if let timing = PaintTiming.current {
            timing.record(record)
            if let compiled { timing.compile = compiled }
        }
        return image
    }

    /// The same picture painted onto a surface the window server reads as it is, with no copy of its pixels
    /// through the CPU: BGRA, 8 bits, premultiplied, sRGB-encoded, the top row first, with the sRGB color space
    /// attached.
    package static func surface(store: PaintStore, _ plan: () throws -> FramePlan) throws -> IOSurface {
        let painter = try shared
        var record = PaintTiming.Picture()
        let made = SurfaceCache.shared.made
        let start = PaintTiming.now()
        let plan = try plan()
        record.plan = PaintTiming.since(start)
        let width = plan.pixels.width, height = plan.pixels.height
        guard width > 0, height > 0,
              let surface = IOSurface(properties: [.width: width, .height: height, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA]) else {
            throw LivenError("the GPU painter could not make a \(width) × \(height) surface")
        }
        if let name = CGColorSpace(name: CGColorSpace.sRGB)?.copyPropertyList() { surface.setAttachment(name, forKey: kIOSurfaceColorSpace as String) }
        _ = try painter.paint(plan, store: store, timing: &record, onto: surface)
        record.surfacesMade = SurfaceCache.shared.made - made
        let compiled = painter.takeCompile()
        if let timing = PaintTiming.current {
            timing.record(record)
            if let compiled { timing.compile = compiled }
        }
        return surface
    }

    package let device: MTLDevice
    let queue: MTLCommandQueue
    let main: MTLRenderPipelineState
    /// The main pass's pipeline with nothing written to the color: a mask counted into the stencil.
    let masking: MTLRenderPipelineState
    /// The two for the clip pass, whose target holds coverage alone: what is inside every mask of a set, and a
    /// mask counted into its stencil.
    let cover: MTLRenderPipelineState
    let coverMasking: MTLRenderPipelineState
    /// The main pass's pipeline with nothing written to the color: a group's marks again, writing their depth.
    let depthWriting: MTLRenderPipelineState
    /// A surface in depth, from its own vertices; and the same writing its depth alone, a faded surface's first draw.
    let surfacePaint: MTLRenderPipelineState
    let surfaceDepth: MTLRenderPipelineState
    /// The two again for a surface bent by its bones (`surface_bent_vertex`).
    let bentPaint: MTLRenderPipelineState
    let bentDepth: MTLRenderPipelineState
    /// The two again for a surface whose regions ride carriers (`surface_carried_vertex`).
    let carriedPaint: MTLRenderPipelineState
    let carriedDepth: MTLRenderPipelineState
    /// The two again for a surface with baked shapes (`surface_morph_vertex`), and for one whose regions ride
    /// carriers too (`surface_morph_carried_vertex`).
    let morphPaint: MTLRenderPipelineState
    let morphDepth: MTLRenderPipelineState
    let morphCarriedPaint: MTLRenderPipelineState
    let morphCarriedDepth: MTLRenderPipelineState
    /// What draws the light's picture of the surfaces that cast shade (`LightShade`).
    let lightCasting: LightCasting
    /// The pipeline a surface drawn by `kind` takes, in the shaded set or not, writing its depth alone or painting.
    func surfacePipeline(_ kind: PaintPicture.SurfaceVertex, shaded: Bool, depthOnly: Bool) -> MTLRenderPipelineState {
        switch (kind, shaded) {
        case (.plain, false): depthOnly ? surfaceDepth : surfacePaint
        case (.plain, true): depthOnly ? self.shaded.surfaceDepth : self.shaded.surfacePaint
        case (.bent, false): depthOnly ? bentDepth : bentPaint
        case (.bent, true): depthOnly ? self.shaded.bentDepth : self.shaded.bentPaint
        case (.carried, false): depthOnly ? carriedDepth : carriedPaint
        case (.carried, true): depthOnly ? self.shaded.carriedDepth : self.shaded.carriedPaint
        case (.morph, false): depthOnly ? morphDepth : morphPaint
        case (.morph, true): depthOnly ? self.shaded.morphDepth : self.shaded.morphPaint
        case (.morphCarried, false): depthOnly ? morphCarriedDepth : morphCarriedPaint
        case (.morphCarried, true): depthOnly ? self.shaded.morphCarriedDepth : self.shaded.morphCarriedPaint
        }
    }

    /// What the depth and the stencil are asked and told for each kind of draw, in a pass that tests depth or not.
    let stencils: [DepthKey: MTLDepthStencilState]
    /// What the depth and the stencil are asked and told around art laid on a surface (`Draw.Surface.host`): the
    /// surface drawn again where it is the nearest, setting its mark; the art, drawn where the mark is; and the
    /// surface once more, taking the mark back.
    let hostStencils: (mark: MTLDepthStencilState, art: MTLDepthStencilState, clear: MTLDepthStencilState)
    /// The format of the main pass's and the layer pages' depth and stencil, one texture.
    package static let depthStencilFormat = MTLPixelFormat.depth32Float_stencil8
    /// The stencil's bits that count the masks a mark is drawn inside, the one that marks where the surface art
    /// lies on is the nearest (`Draw.Surface.host`), and the one that says a hard shadow has darkened a sample
    /// since it was last painted.
    static let clipBits: UInt32 = 0x3F
    static let hostBit: UInt32 = 0x40
    static let shadowBit: UInt32 = 0x80
    /// The most masks one mark may be drawn inside: what the count's bits hold.
    package static let clipMost = Int(clipBits)

    /// A clip deeper than the stencil's count can hold, refused.
    static func checkClips(_ count: Int, _ source: Any) throws {
        guard count <= clipMost else { throw LivenError("\(source) is drawn inside \(count) clips, and the GPU painter holds at most \(clipMost)") }
    }

    /// A kind of draw, and whether its pass settles what is in front by depth: the main pass of a picture seen
    /// through a camera alone.
    struct DepthKey: Hashable {
        var mode: Draw.Mode
        var deep: Bool
    }
    let reduce: MTLRenderPipelineState
    /// The same onto a surface, whose bytes are in the other order.
    let reduceSurface: MTLRenderPipelineState
    /// One direction of the blur a soft shadow is made by.
    let blur: MTLRenderPipelineState
    /// Each pixel's distance from the camera, read from a picture's kept depth; and the reduced picture blurred by
    /// it about a camera's focus, into a texture and onto a surface.
    let focusDistance: MTLRenderPipelineState
    let focus: MTLRenderPipelineState
    let focusSurface: MTLRenderPipelineState
    /// The main pass's pipelines for a picture that holds a soft shadow, which keeps its shadows' amount in a second
    /// target: each the one above writing that target too, and `soft` writing it alone.
    struct Shaded {
        /// A mark, clearing the shadows' amount by as much as it covers.
        let paint: MTLRenderPipelineState
        let masking: MTLRenderPipelineState
        let depthWriting: MTLRenderPipelineState
        let surfacePaint: MTLRenderPipelineState
        let surfaceDepth: MTLRenderPipelineState
        let bentPaint: MTLRenderPipelineState
        let bentDepth: MTLRenderPipelineState
        let carriedPaint: MTLRenderPipelineState
        let carriedDepth: MTLRenderPipelineState
        let morphPaint: MTLRenderPipelineState
        let morphDepth: MTLRenderPipelineState
        let morphCarriedPaint: MTLRenderPipelineState
        let morphCarriedDepth: MTLRenderPipelineState
        /// A shadow, its premultiplied color taken into the amount channel by channel as the larger, or under its
        /// own layer painted onto the picture.
        let soft: MTLRenderPipelineState
        /// The picture reduced with its shadows laid on it, into a texture and onto a surface.
        let reduce: MTLRenderPipelineState
        let reduceSurface: MTLRenderPipelineState
    }
    let shaded: Shaded
    /// Texel on pixel.
    let nearest: MTLSamplerState
    /// Between texels: a gradient's ramp.
    let smooth: MTLSamplerState
    /// Between texels and between a picture's smaller copies of itself: a picture drawn at any size.
    let detailed: MTLSamplerState
    /// One clear texel, bound where a draw reads no picture.
    let blank: MTLTexture
    /// The samples the device gives a pixel: `multisample`, or 1 where it cannot.
    let samples: Int
    /// How long the shaders took to compile, in milliseconds, until the first picture has taken it.
    private var compile: Double?
    /// The shaders, kept for the pipelines made the first time a picture asks for them (`numbering()`).
    let library: MTLLibrary
    /// What numbers a picture's surfaces for its edge line, made the first time a picture draws one.
    var numberingMade: Numbering?
    let numberingLock = NSLock()
    private let lock = NSLock()
    private var pool: [Targets] = []
    /// The most sets of targets kept between pictures.
    private static let pooled = 16
    /// The textures of the pictures lately painted. Each holds its picture, so no other picture can come to
    /// stand at the same place in memory while its texture is kept.
    private var pictures: [ObjectIdentifier: (image: CGImage, texture: MTLTexture, bytes: Int, used: UInt64)] = [:]
    private var pictureBytes = 0
    private var pictureUses: UInt64 = 0
    /// The most bytes of pictures' textures kept; past it the one used longest ago goes.
    private static let pictureMost = 256 << 20

    private init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw LivenError("the GPU painter needs a Metal device, and this Mac has none")
        }
        self.device = device
        self.queue = queue
        samples = device.supportsTextureSampleCount(Self.multisample) ? Self.multisample : 1
        let start = PaintTiming.now()
        let library: MTLLibrary
        do {
            // A surface faded below 1 is drawn twice, into depth and then in color where nearest; its vertex shader's
            // position is invariant, so the two give one depth.
            let options = MTLCompileOptions()
            options.preserveInvariance = true
            library = try device.makeLibrary(source: Shaders.source, options: options)
        } catch {
            throw LivenError("the GPU painter's shaders did not compile: \(error.localizedDescription)")
        }
        self.library = library
        func function(_ name: String) throws -> MTLFunction {
            guard let f = library.makeFunction(name: name) else { throw LivenError("the GPU painter's shaders have no `\(name)`") }
            return f
        }
        let paint = MTLRenderPipelineDescriptor()
        paint.vertexFunction = try function("paint_vertex")
        paint.fragmentFunction = try function("paint_fragment")
        paint.rasterSampleCount = samples
        paint.depthAttachmentPixelFormat = Self.depthStencilFormat
        paint.stencilAttachmentPixelFormat = Self.depthStencilFormat
        let color = paint.colorAttachments[0]!
        color.pixelFormat = .rgba8Unorm
        // Source over, on premultiplied values.
        color.isBlendingEnabled = true
        color.rgbBlendOperation = .add
        color.alphaBlendOperation = .add
        color.sourceRGBBlendFactor = .one
        color.sourceAlphaBlendFactor = .one
        color.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        let mask = paint.copy() as! MTLRenderPipelineDescriptor
        mask.colorAttachments[0].writeMask = []
        let depth = mask.copy() as! MTLRenderPipelineDescriptor
        depth.fragmentFunction = try function("paint_depth_fragment")
        let inside = MTLRenderPipelineDescriptor()
        inside.vertexFunction = paint.vertexFunction
        inside.fragmentFunction = paint.fragmentFunction
        inside.rasterSampleCount = samples
        inside.stencilAttachmentPixelFormat = .stencil8
        inside.colorAttachments[0].pixelFormat = .r8Unorm
        let insideMask = inside.copy() as! MTLRenderPipelineDescriptor
        insideMask.colorAttachments[0].writeMask = []
        let box = MTLRenderPipelineDescriptor()
        box.vertexFunction = try function("reduce_vertex")
        box.fragmentFunction = try function("reduce_fragment")
        box.colorAttachments[0].pixelFormat = .rgba8Unorm
        let boxSurface = box.copy() as! MTLRenderPipelineDescriptor
        boxSurface.colorAttachments[0].pixelFormat = .bgra8Unorm
        let distance = box.copy() as! MTLRenderPipelineDescriptor
        distance.fragmentFunction = try function(samples > 1 ? "focus_distance_fragment" : "focus_distance_single_fragment")
        distance.colorAttachments[0].pixelFormat = .r32Float
        let focusing = box.copy() as! MTLRenderPipelineDescriptor
        focusing.fragmentFunction = try function("focus_fragment")
        let focusingSurface = focusing.copy() as! MTLRenderPipelineDescriptor
        focusingSurface.colorAttachments[0].pixelFormat = .bgra8Unorm
        let soften = MTLRenderPipelineDescriptor()
        soften.vertexFunction = try function("blur_vertex")
        soften.fragmentFunction = try function("blur_fragment")
        soften.colorAttachments[0].pixelFormat = .r8Unorm
        let solid = paint.copy() as! MTLRenderPipelineDescriptor
        solid.vertexFunction = try function("surface_vertex")
        solid.fragmentFunction = try function("surface_fragment")
        let solidDepth = solid.copy() as! MTLRenderPipelineDescriptor
        solidDepth.colorAttachments[0].writeMask = []
        let bent = solid.copy() as! MTLRenderPipelineDescriptor
        bent.vertexFunction = try function("surface_bent_vertex")
        let bentDepthOnly = solidDepth.copy() as! MTLRenderPipelineDescriptor
        bentDepthOnly.vertexFunction = bent.vertexFunction
        let carried = solid.copy() as! MTLRenderPipelineDescriptor
        carried.vertexFunction = try function("surface_carried_vertex")
        let carriedDepthOnly = solidDepth.copy() as! MTLRenderPipelineDescriptor
        carriedDepthOnly.vertexFunction = carried.vertexFunction
        let morph = solid.copy() as! MTLRenderPipelineDescriptor
        morph.vertexFunction = try function("surface_morph_vertex")
        let morphDepthOnly = solidDepth.copy() as! MTLRenderPipelineDescriptor
        morphDepthOnly.vertexFunction = morph.vertexFunction
        let morphCarried = solid.copy() as! MTLRenderPipelineDescriptor
        morphCarried.vertexFunction = try function("surface_morph_carried_vertex")
        let morphCarriedDepthOnly = solidDepth.copy() as! MTLRenderPipelineDescriptor
        morphCarriedDepthOnly.vertexFunction = morphCarried.vertexFunction
        // The shaded set: a second target of the shadows' amount, premultiplied. What paints scales it by what it
        // leaves showing (zero times its source, plus one less its alpha times what is there); a shadow takes the
        // larger of the two, channel by channel.
        func shading(_ d: MTLRenderPipelineDescriptor, _ fragment: String?, clears: Bool) throws -> MTLRenderPipelineDescriptor {
            let s = d.copy() as! MTLRenderPipelineDescriptor
            if let fragment { s.fragmentFunction = try function(fragment) }
            let amount = s.colorAttachments[1]!
            amount.pixelFormat = .rgba8Unorm
            if clears {
                amount.isBlendingEnabled = true
                amount.rgbBlendOperation = .add
                amount.alphaBlendOperation = .add
                amount.sourceRGBBlendFactor = .zero
                amount.sourceAlphaBlendFactor = .zero
                amount.destinationRGBBlendFactor = .oneMinusSourceAlpha
                amount.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            } else {
                amount.writeMask = []
            }
            return s
        }
        let shadedPaint = try shading(paint, "paint_shaded_fragment", clears: true)
        let shadedMask = try shading(mask, nil, clears: false)
        let shadedDepth = try shading(depth, nil, clears: false)
        let shadedSolid = try shading(solid, "surface_shaded_fragment", clears: true)
        let shadedSolidDepth = try shading(solidDepth, nil, clears: false)
        let shadedBent = try shading(bent, "surface_shaded_fragment", clears: true)
        let shadedBentDepth = try shading(bentDepthOnly, nil, clears: false)
        let shadedCarried = try shading(carried, "surface_shaded_fragment", clears: true)
        let shadedCarriedDepth = try shading(carriedDepthOnly, nil, clears: false)
        let shadedMorph = try shading(morph, "surface_shaded_fragment", clears: true)
        let shadedMorphDepth = try shading(morphDepthOnly, nil, clears: false)
        let shadedMorphCarried = try shading(morphCarried, "surface_shaded_fragment", clears: true)
        let shadedMorphCarriedDepth = try shading(morphCarriedDepthOnly, nil, clears: false)
        let soft = try shading(paint, "paint_soft_fragment", clears: true)
        soft.colorAttachments[1].rgbBlendOperation = .max
        soft.colorAttachments[1].alphaBlendOperation = .max
        soft.colorAttachments[1].sourceRGBBlendFactor = .one
        soft.colorAttachments[1].sourceAlphaBlendFactor = .one
        soft.colorAttachments[1].destinationRGBBlendFactor = .one
        soft.colorAttachments[1].destinationAlphaBlendFactor = .one
        let shadedBox = box.copy() as! MTLRenderPipelineDescriptor
        shadedBox.fragmentFunction = try function("reduce_shaded_fragment")
        let shadedBoxSurface = shadedBox.copy() as! MTLRenderPipelineDescriptor
        shadedBoxSurface.colorAttachments[0].pixelFormat = .bgra8Unorm
        do {
            main = try device.makeRenderPipelineState(descriptor: paint)
            masking = try device.makeRenderPipelineState(descriptor: mask)
            depthWriting = try device.makeRenderPipelineState(descriptor: depth)
            surfacePaint = try device.makeRenderPipelineState(descriptor: solid)
            surfaceDepth = try device.makeRenderPipelineState(descriptor: solidDepth)
            bentPaint = try device.makeRenderPipelineState(descriptor: bent)
            bentDepth = try device.makeRenderPipelineState(descriptor: bentDepthOnly)
            carriedPaint = try device.makeRenderPipelineState(descriptor: carried)
            carriedDepth = try device.makeRenderPipelineState(descriptor: carriedDepthOnly)
            morphPaint = try device.makeRenderPipelineState(descriptor: morph)
            morphDepth = try device.makeRenderPipelineState(descriptor: morphDepthOnly)
            morphCarriedPaint = try device.makeRenderPipelineState(descriptor: morphCarried)
            morphCarriedDepth = try device.makeRenderPipelineState(descriptor: morphCarriedDepthOnly)
            cover = try device.makeRenderPipelineState(descriptor: inside)
            coverMasking = try device.makeRenderPipelineState(descriptor: insideMask)
            reduce = try device.makeRenderPipelineState(descriptor: box)
            reduceSurface = try device.makeRenderPipelineState(descriptor: boxSurface)
            blur = try device.makeRenderPipelineState(descriptor: soften)
            focusDistance = try device.makeRenderPipelineState(descriptor: distance)
            focus = try device.makeRenderPipelineState(descriptor: focusing)
            focusSurface = try device.makeRenderPipelineState(descriptor: focusingSurface)
            shaded = Shaded(paint: try device.makeRenderPipelineState(descriptor: shadedPaint), masking: try device.makeRenderPipelineState(descriptor: shadedMask),
                            depthWriting: try device.makeRenderPipelineState(descriptor: shadedDepth), surfacePaint: try device.makeRenderPipelineState(descriptor: shadedSolid),
                            surfaceDepth: try device.makeRenderPipelineState(descriptor: shadedSolidDepth),
                            bentPaint: try device.makeRenderPipelineState(descriptor: shadedBent), bentDepth: try device.makeRenderPipelineState(descriptor: shadedBentDepth),
                            carriedPaint: try device.makeRenderPipelineState(descriptor: shadedCarried), carriedDepth: try device.makeRenderPipelineState(descriptor: shadedCarriedDepth), morphPaint: try device.makeRenderPipelineState(descriptor: shadedMorph), morphDepth: try device.makeRenderPipelineState(descriptor: shadedMorphDepth), morphCarriedPaint: try device.makeRenderPipelineState(descriptor: shadedMorphCarried), morphCarriedDepth: try device.makeRenderPipelineState(descriptor: shadedMorphCarriedDepth), soft: try device.makeRenderPipelineState(descriptor: soft),
                            reduce: try device.makeRenderPipelineState(descriptor: shadedBox), reduceSurface: try device.makeRenderPipelineState(descriptor: shadedBoxSurface))
        } catch {
            throw LivenError("the GPU painter's pipelines could not be made: \(error.localizedDescription)")
        }
        lightCasting = try LightCasting(device: device, library: library)
        compile = PaintTiming.since(start)
        // A clip is a count in the stencil: each mask adds one where the count stands at the masks before it,
        // and what is inside them all is drawn where the count is all of them. Seen through a camera, a mark is
        // drawn where it stands no farther than what has written its depth, and a group's marks again write it. A
        // surface settles by depth in every pass, flat or not: it writes its depth as it paints, and art laid on it
        // is drawn where it stands no farther, writing none.
        //
        // The count keeps the stencil's six low bits (`clipBits`), and its top bit (`shadowBit`) says a hard
        // shadow has darkened the sample since anything was last painted there: a shadow is drawn only where the bit
        // is clear and sets it, and anything that paints clears it, so overlapping shadows darken a sample once and a
        // shadow falling across a shape painted before its caster still shows.
        //
        // The bit between them (`hostBit`) is the mark of the surface art lies on. No state here reads it or
        // writes it: each asks of the count alone, or of the count and the shadow's bit, and writes inside those.
        //
        // A soft shadow has no edge a bit can hold, so it is counted by amount: it touches neither the stencil nor
        // the picture, and takes the larger of itself and what is there in the shadows' own target (`Shaded`),
        // which anything painted clears by as much as it covers and which is laid on the picture as it is reduced.
        var states: [DepthKey: MTLDepthStencilState] = [:]
        let modes: [(Draw.Mode, MTLStencilOperation, read: UInt32, write: UInt32)] = [
            (.paint, .zero, Self.clipBits, Self.shadowBit), (.cast, .invert, Self.clipBits | Self.shadowBit, Self.shadowBit), (.soft, .keep, Self.clipBits, 0), (.light, .keep, Self.clipBits, 0),
            (.push, .incrementClamp, Self.clipBits, Self.clipBits), (.pop, .decrementClamp, Self.clipBits, Self.clipBits),
            (.depth, .keep, Self.clipBits, 0), (.solid, .zero, Self.clipBits, Self.shadowBit), (.onSurface, .zero, Self.clipBits, Self.shadowBit),
        ]
        for (mode, passed, read, write) in modes {
            for deep in [false, true] {
                let face = MTLStencilDescriptor()
                face.stencilCompareFunction = .equal
                face.depthStencilPassOperation = passed
                face.readMask = read
                face.writeMask = write
                let d = MTLDepthStencilDescriptor()
                d.frontFaceStencil = face
                d.backFaceStencil = face
                // Reversed z: the nearer is the greater.
                let surface = mode == .solid || mode == .onSurface
                d.depthCompareFunction = surface || deep && (mode == .paint || mode == .cast || mode == .soft || mode == .light || mode == .depth) ? .greaterEqual : .always
                d.isDepthWriteEnabled = mode == .solid || deep && mode == .depth
                guard let state = device.makeDepthStencilState(descriptor: d) else { throw LivenError("the GPU painter could not make its stencil states") }
                states[DepthKey(mode: mode, deep: deep)] = state
            }
        }
        stencils = states
        // Art is painted only where the surface it lies on is the nearest. That surface is drawn again, writing no
        // color and no depth, where it stands no farther than what has written depth, which is where it wrote the
        // depth itself, and sets its mark there (`hostBit`); the art is drawn where the mark is, by depth as it
        // always was, so inside the mark it still loses to its own surface's far side; and the surface is drawn
        // once more, wherever its mark is, to take it back. Each asks of the count as any draw does, with a
        // reference that carries the mark's bit.
        func hostState(_ passed: MTLStencilOperation, read: UInt32, write: UInt32, depth: MTLCompareFunction) throws -> MTLDepthStencilState {
            let face = MTLStencilDescriptor()
            face.stencilCompareFunction = .equal
            face.depthStencilPassOperation = passed
            face.readMask = read
            face.writeMask = write
            let d = MTLDepthStencilDescriptor()
            d.frontFaceStencil = face
            d.backFaceStencil = face
            d.depthCompareFunction = depth
            d.isDepthWriteEnabled = false
            guard let state = device.makeDepthStencilState(descriptor: d) else { throw LivenError("the GPU painter could not make its stencil states") }
            return state
        }
        hostStencils = (mark: try hostState(.replace, read: Self.clipBits, write: Self.hostBit, depth: .greaterEqual),
                        art: try hostState(.zero, read: Self.clipBits | Self.hostBit, write: Self.shadowBit, depth: .greaterEqual),
                        clear: try hostState(.zero, read: Self.clipBits | Self.hostBit, write: Self.hostBit, depth: .always))
        let sampler = MTLSamplerDescriptor()
        sampler.minFilter = .nearest
        sampler.magFilter = .nearest
        sampler.sAddressMode = .clampToEdge
        sampler.tAddressMode = .clampToEdge
        guard let nearest = device.makeSamplerState(descriptor: sampler) else { throw LivenError("the GPU painter could not make a sampler") }
        self.nearest = nearest
        sampler.minFilter = .linear
        sampler.magFilter = .linear
        guard let smooth = device.makeSamplerState(descriptor: sampler) else { throw LivenError("the GPU painter could not make a sampler") }
        self.smooth = smooth
        sampler.mipFilter = .linear
        guard let detailed = device.makeSamplerState(descriptor: sampler) else { throw LivenError("the GPU painter could not make a sampler") }
        self.detailed = detailed
        let one = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        guard let blank = device.makeTexture(descriptor: one) else { throw LivenError("the GPU painter could not make a texture") }
        var clear: UInt32 = 0
        blank.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &clear, bytesPerRow: 4)
        self.blank = blank
    }

    private func takeCompile() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        defer { compile = nil }
        return compile
    }

    // MARK: Targets

    /// What one picture is painted into: the supersampled target, its depth and stencil, what it resolves to, and
    /// the picture itself.
    final class Targets {
        let width: Int, height: Int, by: Int
        /// The supersampled target, multisampled where the device can.
        let color: MTLTexture
        let depthStencil: MTLTexture
        /// What `color` resolves to; `color` itself with one sample a pixel.
        let resolved: MTLTexture
        /// The picture, at its own pixels.
        let picture: MTLTexture
        /// The shadows' amount, supersampled and resolved, made the first time a picture of the size holds a soft
        /// shadow.
        var shade: (color: MTLTexture, resolved: MTLTexture)?
        /// Kept for a picture painted with a focus, made the first time a picture of the size has one: the depth and
        /// stencil with their own memory, each pixel's distance read from it, and the picture reduced before it is
        /// blurred.
        var focus: Focusing?
        /// The depth and stencil with memory of their own, kept past the main pass for what reads them after it:
        /// made the first time a picture of the size is blurred about a focus or draws an edge line.
        var keptDepth: MTLTexture?
        /// Each sample's surface number (`PaintSurfaceRow.number`), made the first time a picture of the size draws
        /// an edge line.
        var numbers: MTLTexture?
        /// Where an edge line is seeded, a texel each, made the first time a picture of the size draws one.
        var edgeSeeds: MTLTexture?

        init(width: Int, height: Int, by: Int, color: MTLTexture, depthStencil: MTLTexture, resolved: MTLTexture, picture: MTLTexture) {
            self.width = width; self.height = height; self.by = by
            self.color = color; self.depthStencil = depthStencil; self.resolved = resolved; self.picture = picture
        }
    }

    /// The largest side of a texture.
    static let side = 16384

    /// The texels a side of a page layers are flattened in.
    package static let layerPage = 4096

    /// A soft shadow is its layer's coverage under a Gaussian whose deviation is this share of the shadow's
    /// blur, in the picture's pixels. Core Graphics does not say what its blur is; half is what its shadows
    /// measure as (`GPUPainterTests.testASoftShadowSpreadsAsCoreGraphicsSpreadsOne`).
    package static let shadowSigma = 0.5

    /// A target or a texture of one pass.
    func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int = 1, usage: MTLTextureUsage, storage: MTLStorageMode = .private) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
        if samples > 1 {
            d.textureType = .type2DMultisample
            d.sampleCount = samples
        }
        d.usage = usage
        d.storageMode = storage
        guard w > 0, h > 0, w <= Self.side, h <= Self.side, let t = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make a \(w) × \(h) target") }
        return t
    }

    /// The pixels a side painted for a pixel of a `width` by `height` picture: `supersample`, or 1 for a picture so
    /// large that its supersampled target is past what a texture holds.
    func factor(_ width: Int, _ height: Int) throws -> Int {
        let longer = max(width, height)
        guard longer <= Self.side else {
            throw LivenError("the GPU painter paints a picture up to \(Self.side) px a side, not \(width) × \(height)")
        }
        return Self.sampleFactor(width, height)
    }

    /// The same with nothing refused, for a plan that asks before its picture is painted.
    package static func sampleFactor(_ width: Int, _ height: Int) -> Int {
        max(width, height) * supersample <= side ? supersample : 1
    }

    /// A set of targets for a picture, from the pool where it has one of that size, so pictures painted on many
    /// threads at once do not each make a set a picture.
    func targets(_ width: Int, _ height: Int, by: Int) throws -> Targets {
        lock.lock()
        if let i = pool.lastIndex(where: { $0.width == width && $0.height == height && $0.by == by }) {
            let found = pool.remove(at: i)
            lock.unlock()
            return found
        }
        lock.unlock()
        let w = width * by, h = height * by
        func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int, usage: MTLTextureUsage, storage: MTLStorageMode) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
            if samples > 1 {
                d.textureType = .type2DMultisample
                d.sampleCount = samples
            }
            d.usage = usage
            d.storageMode = storage
            guard let t = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make a \(w) × \(h) target") }
            return t
        }
        // On a GPU that shades by tiles the samples, the depth and the stencil need no memory of their own: only
        // what they resolve to is kept.
        let scratch: MTLStorageMode = device.hasUnifiedMemory ? .memoryless : .private
        let resolved = try texture(.rgba8Unorm, w, h, samples: 1, usage: [.renderTarget, .shaderRead], storage: .private)
        let color = samples > 1 ? try texture(.rgba8Unorm, w, h, samples: samples, usage: .renderTarget, storage: scratch) : resolved
        let depthStencil = try texture(Self.depthStencilFormat, w, h, samples: samples, usage: .renderTarget, storage: scratch)
        let picture = try texture(.rgba8Unorm, width, height, samples: 1, usage: .renderTarget, storage: device.hasUnifiedMemory ? .shared : .managed)
        return Targets(width: width, height: height, by: by, color: color, depthStencil: depthStencil, resolved: resolved, picture: picture)
    }

    func give(back targets: Targets) {
        lock.lock()
        pool.append(targets)
        if pool.count > Self.pooled { pool.removeFirst() }
        lock.unlock()
    }

    /// The target of the shadows' amount for a set of targets, made once and kept with them: cleared to nothing in
    /// each picture that paints it, and only by a picture that holds a soft shadow.
    func shade(of targets: Targets) throws -> (color: MTLTexture, resolved: MTLTexture) {
        if let shade = targets.shade { return shade }
        let w = targets.width * targets.by, h = targets.height * targets.by
        let scratch: MTLStorageMode = device.hasUnifiedMemory ? .memoryless : .private
        let resolved = try texture(.rgba8Unorm, w, h, usage: [.renderTarget, .shaderRead])
        let color = samples > 1 ? try texture(.rgba8Unorm, w, h, samples: samples, usage: .renderTarget, storage: scratch) : resolved
        targets.shade = (color, resolved)
        return (color, resolved)
    }

    /// The targets a picture painted with a focus keeps, made once and kept with them.
    func focus(of targets: Targets) throws -> Focusing {
        if let focus = targets.focus { return focus }
        let made = Focusing(depthStencil: try keptDepth(of: targets),
                            distances: try texture(.r32Float, targets.width, targets.height, usage: [.renderTarget, .shaderRead]),
                            reduced: try texture(.rgba8Unorm, targets.width, targets.height, usage: [.renderTarget, .shaderRead]))
        targets.focus = made
        return made
    }

    /// The depth and stencil a picture keeps past its main pass, made once and kept with its targets.
    func keptDepth(of targets: Targets) throws -> MTLTexture {
        if let kept = targets.keptDepth { return kept }
        let made = try texture(Self.depthStencilFormat, targets.width * targets.by, targets.height * targets.by, samples: samples, usage: [.renderTarget, .shaderRead])
        targets.keptDepth = made
        return made
    }

    /// The seeds of a picture's edge line, supersampled, made once and kept with its targets.
    func edgeSeeds(of targets: Targets) throws -> MTLTexture {
        if let seeds = targets.edgeSeeds { return seeds }
        let made = try texture(.r32Uint, targets.width * targets.by, targets.height * targets.by, usage: [.shaderWrite, .shaderRead])
        targets.edgeSeeds = made
        return made
    }

    /// The surface numbers of a picture that draws an edge line, supersampled, made once and kept with its targets.
    func numbers(of targets: Targets) throws -> MTLTexture {
        if let numbers = targets.numbers { return numbers }
        let made = try texture(.r32Uint, targets.width * targets.by, targets.height * targets.by, samples: samples, usage: [.renderTarget, .shaderRead])
        targets.numbers = made
        return made
    }

    /// What a picture blurred about a focus keeps: its depth and stencil, supersampled, each pixel's distance from
    /// the camera and the picture reduced, at its own pixels.
    struct Focusing {
        let depthStencil: MTLTexture
        let distances: MTLTexture
        let reduced: MTLTexture
    }

    // MARK: Textures

    /// A texture of a picture's pixels, sRGB-encoded, premultiplied, the top row first, with its smaller copies
    /// of itself, each made whole before any picture reads the texture: the one kept for the picture, or one
    /// made now and kept.
    func texture(of image: CGImage) throws -> MTLTexture {
        let key = ObjectIdentifier(image)
        lock.lock()
        pictureUses += 1
        if let kept = pictures[key] {
            pictures[key]?.used = pictureUses
            lock.unlock()
            return kept.texture
        }
        lock.unlock()
        let texture = try makeTexture(of: image)
        let bytes = image.width * image.height * 16 / 3
        lock.lock()
        defer { lock.unlock() }
        if let kept = pictures[key] { return kept.texture }
        pictures[key] = (image, texture, bytes, pictureUses)
        pictureBytes += bytes
        while pictureBytes > Self.pictureMost, pictures.count > 1, let oldest = pictures.min(by: { $0.value.used < $1.value.used }), oldest.key != key {
            pictureBytes -= oldest.value.bytes
            pictures[oldest.key] = nil
        }
        return texture
    }

    /// The picture and each smaller copy of it, half the size of the one before, down to one texel. Core
    /// Graphics makes every copy from the picture itself, so a picture drawn small is reduced as Core Graphics
    /// reduces one: sharply, where halving and halving again would soften it.
    private func makeTexture(of image: CGImage) throws -> MTLTexture {
        let w = image.width, h = image.height
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: max(w, 1), height: max(h, 1), mipmapped: true)
        guard w > 0, h > 0, w <= Self.side, h <= Self.side, let texture = device.makeTexture(descriptor: d) else {
            throw LivenError("the GPU painter could not make a \(w) × \(h) texture")
        }
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        for level in 0 ..< texture.mipmapLevelCount {
            let lw = max(w >> level, 1), lh = max(h >> level, 1)
            let region = MTLRegionMake2D(0, 0, lw, lh)
            // A picture already laid out as the texture is, which every picture `makeCanvas` gives is, goes as
            // it is.
            let order = image.bitmapInfo.intersection(.byteOrderMask)
            if level == 0, image.bitsPerComponent == 8, image.bitsPerPixel == 32, image.alphaInfo == .premultipliedLast,
               order == [] || order == .byteOrder32Big, let data = image.dataProvider?.data, let bytes = CFDataGetBytePtr(data),
               CFDataGetLength(data) >= image.bytesPerRow * (h - 1) + w * 4 {
                texture.replace(region: region, mipmapLevel: 0, withBytes: bytes, bytesPerRow: image.bytesPerRow)
                continue
            }
            guard let ctx = CGContext(data: nil, width: lw, height: lh, bitsPerComponent: 8, bytesPerRow: lw * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let bytes = ctx.data else {
                throw LivenError("could not make a \(lw) × \(lh) canvas")
            }
            ctx.interpolationQuality = level == 0 ? .none : .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: lw, height: lh))
            texture.replace(region: region, mipmapLevel: level, withBytes: bytes, bytesPerRow: lw * 4)
        }
        return texture
    }

    /// The texels a gradient's ramp is held in.
    package static let rampWidth = 256

    /// A gradient's colors from its start to its end as one row of `rampWidth` texels, sRGB-encoded and
    /// premultiplied, each the color at its center. Core Graphics fills the row, so the colors between two stops
    /// are its own.
    package static func ramp(of gradient: CGGradient) throws -> [UInt8] {
        let n = rampWidth
        var row = [UInt8](repeating: 0, count: n * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let drawn = row.withUnsafeMutableBytes { bytes -> Bool in
            guard let ctx = CGContext(data: bytes.baseAddress, width: n, height: 1, bitsPerComponent: 8, bytesPerRow: n * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: n, y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            return true
        }
        guard drawn else { throw LivenError("could not make a gradient's ramp") }
        return row
    }

    // MARK: A picture

    /// One call of the main pass: a run of vertices under one texture, one scissor and one count of masks.
    package struct Draw {
        package enum Mode {
            /// A mark, where the stencil's count is `stencil`.
            case paint
            /// A hard shadow, where the stencil's count is `stencil` and no shadow has darkened the sample since
            /// anything was last painted there.
            case cast
            /// A soft shadow, where the count is `stencil`: its amount taken as the larger of it and what is there,
            /// laid on the picture when the picture is reduced.
            case soft
            /// Light, a glow: painted as a mark is where the count is `stencil`, clearing the shadows' amount by as
            /// much as it covers but leaving the stencil's shadow bit as it is, so a faint halo never lets a later
            /// shadow darken a place a second time.
            case light
            /// A mask: one more where the count is `stencil`.
            case push
            /// A mask taken back: one fewer where the count is `stencil`.
            case pop
            /// A mark again, after its group, writing its depth where it is opaque and the count is `stencil`.
            case depth
            /// A surface, writing its depth as it paints where it stands no farther than what has written one.
            case solid
            /// A surface's color where it is nearest, or art laid on a surface, writing no depth.
            case onSurface
        }

        package var texture: MTLTexture
        package var first: Int
        package var count: Int
        /// In the picture's pixels; nil for the whole picture.
        package var scissor: CGRect?
        package var mode = Mode.paint
        package var stencil: UInt32 = 0
        /// The page of the clip texture its slots read; nil where none of them is inside a mask.
        package var page: Int?
        /// The layer page its slots read in the picture's place; nil where they read `texture`.
        package var layer: Int?
        /// Whether it is that page's blurred coverage they read.
        package var blurred = false
        /// Whether its vertices are the store's arena's and its slots the store's table's, not the picture's own.
        package var kept = false
        /// A surface drawn from its own vertices, which `first` and `count` say nothing of; nil for a run of the
        /// arena's or the picture's vertices.
        package var surface: Surface?

        /// A surface's mesh and the row it is painted by; `depthOnly` for a faded surface's first draw, which writes
        /// its depth and no color.
        package struct Surface {
            package var mesh: SurfaceMesh
            package var row: PaintSurfaceRow
            package var depthOnly: Bool
            /// The joints it bends by, a row each; nil for a surface painted as it was lofted, which is joined with
            /// others under its row and a bent one never is.
            package var bones: [PaintSurfaceBone]? = nil
            /// The places its carried regions ride, a row each, read with the shares its mesh keeps; nil for a
            /// surface that carries none, or whose mesh keeps no shares.
            package var carriers: [PaintSurfaceCarrier]? = nil
            /// For art, the surfaces it lies on (`SurfacePaint.host`), each drawn by this draw's own row; empty for
            /// a surface that is no art.
            package var host: [SurfaceMesh] = []
            /// For art, the places the carried regions of the surfaces it lies on ride, whether or not its own mesh
            /// keeps shares of them; nil where they carry none.
            package var hostCarriers: [PaintSurfaceCarrier]? = nil
            /// For art, the shapes the surface it lies on moves between and each one's amount this frame
            /// (`SurfacePaint.hostMorph`), by which that surface is marked where it is painted; nil for one that
            /// stands as its mesh does.
            package var hostMorph: SurfaceMorph? = nil
            package var hostAmounts: [Float] = []
            /// For a surface that casts shade from the scene's light (`SurfacePaint.casts`), its own space to the world
            /// after its bones, by which the light's picture places it; nil for one that casts none.
            package var world: simd_float4x4? = nil
            /// The shapes it moves between, whose `base` is `mesh`, and each one's amount this frame; nil for a
            /// surface drawn as its mesh stands.
            package var morph: SurfaceMorph? = nil
            package var amounts: [Float] = []
            /// Under the lit finish, its fill lights, which its row counts; bound beside the row as the fragment reads them.
            package var fills: [PaintFillLight] = []

            /// The box that holds it as drawn in its own space, before its bones and carriers.
            var drawnBounds: Box3 { morph?.bounds(amounts: amounts) ?? mesh.bounds }

            /// The row the surfaces art lies on are drawn again by, to mark where they are the nearest: what places
            /// a vertex and what leaves a sample out, as the art's own row has them, and no paint.
            var hostRow: PaintSurfaceRow {
                var h = PaintSurfaceRow()
                h.place = row.place
                h.flags = row.flags & (PaintSurfaceRow.flat | PaintSurfaceRow.clipped)
                h.depthScale = row.depthScale
                h.depthOffset = row.depthOffset
                h.press = row.press
                h.pressBand = row.pressBand
                h.pressShare = row.pressShare
                h.floor = row.floor
                h.cut = row.cut
                h.clip = row.clip
                h.clipAt = row.clipAt
                return h
            }
        }
    }

    /// How far back a group's depth is written, in the depth format's units and per its slope (reversed z, so
    /// back is less): enough to cover the rounding of a plane's depth in floats across its triangles, and a
    /// small fraction of a unit of the world at the distances a camera sees.
    static let depthBias: Float = 1024
    static let depthSlopeBias: Float = 2

    /// A row whose vertices are already in the picture's pixels: a layer's quad, its shadow's, a mask's cover.
    static func screenSlot() -> PaintSlot {
        var slot = PaintSlot()
        slot.place = PaintSlot.screenPlace
        slot.flags = PaintSlot.screen
        return slot
    }

    /// A matrix in the precision the shaders read.
    static func float(_ m: simd_double4x4) -> simd_float4x4 {
        simd_float4x4(columns: (SIMD4<Float>(m.columns.0), SIMD4<Float>(m.columns.1), SIMD4<Float>(m.columns.2), SIMD4<Float>(m.columns.3)))
    }

    /// A color as a slot holds it: sRGB-encoded, premultiplied by its own alpha times `opacity`.
    package static func flat(_ color: CGColor, opacity: Double) -> SIMD4<Float> {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let c = color.colorSpace?.name == CGColorSpace.sRGB ? color : color.converted(to: space, intent: .defaultIntent, options: nil) ?? color
        guard let k = c.components, k.count >= 2 else { return SIMD4(0, 0, 0, 0) }
        let a = Float(Double(k[k.count - 1]) * opacity)
        // Two components are a gray and its alpha.
        return k.count >= 4 ? SIMD4(Float(k[0]) * a, Float(k[1]) * a, Float(k[2]) * a, a) : SIMD4(Float(k[0]) * a, Float(k[0]) * a, Float(k[0]) * a, a)
    }

    /// The plan's picture. `store` is the drawing's; nothing of a picture is kept in it yet.
    package func paint(_ plan: FramePlan, store: PaintStore, timing: inout PaintTiming.Picture) throws -> CGImage {
        guard let image = try paint(plan, store: store, timing: &timing, onto: nil) else { throw LivenError("could not make a \(plan.pixels.width) × \(plan.pixels.height) picture") }
        return image
    }

    /// The plan's picture, or with a surface the picture painted onto it and nil: the surface is the plan's
    /// pixels a side.
    private func paint(_ plan: FramePlan, store: PaintStore, timing: inout PaintTiming.Picture, onto surface: IOSurface?) throws -> CGImage? {
        try PaintPicture(painter: self, plan: plan, store: store, surface: surface).paint(timing: &timing)
    }
}
