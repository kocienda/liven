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
        let start = PaintTiming.now()
        let plan = try plan()
        record.plan = PaintTiming.since(start)
        let image = try painter.paint(plan, store: store, timing: &record)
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
        let compiled = painter.takeCompile()
        if let timing = PaintTiming.current {
            timing.record(record)
            if let compiled { timing.compile = compiled }
        }
        return surface
    }

    package let device: MTLDevice
    private let queue: MTLCommandQueue
    private let main: MTLRenderPipelineState
    /// The main pass's pipeline with nothing written to the color: a mask counted into the stencil.
    private let masking: MTLRenderPipelineState
    /// The two for the clip pass, whose target holds coverage alone: what is inside every mask of a set, and a
    /// mask counted into its stencil.
    private let cover: MTLRenderPipelineState
    private let coverMasking: MTLRenderPipelineState
    /// The main pass's pipeline with nothing written to the color: a group's marks again, writing their depth.
    private let depthWriting: MTLRenderPipelineState
    /// What the depth and the stencil are asked and told for each kind of draw, in a pass that tests depth or not.
    private let stencils: [DepthKey: MTLDepthStencilState]
    /// The format of the main pass's and the layer pages' depth and stencil, one texture.
    package static let depthStencilFormat = MTLPixelFormat.depth32Float_stencil8

    /// A kind of draw, and whether its pass settles what is in front by depth: the main pass of a picture seen
    /// through a camera alone.
    struct DepthKey: Hashable {
        var mode: Draw.Mode
        var deep: Bool
    }
    private let reduce: MTLRenderPipelineState
    /// The same onto a surface, whose bytes are in the other order.
    private let reduceSurface: MTLRenderPipelineState
    /// One direction of the blur a soft shadow is made by.
    private let blur: MTLRenderPipelineState
    /// Texel on pixel.
    private let nearest: MTLSamplerState
    /// Between texels: a gradient's ramp.
    private let smooth: MTLSamplerState
    /// Between texels and between a picture's smaller copies of itself: a picture drawn at any size.
    private let detailed: MTLSamplerState
    /// One clear texel, bound where a draw reads no picture.
    private let blank: MTLTexture
    /// The samples the device gives a pixel: `multisample`, or 1 where it cannot.
    private let samples: Int
    /// How long the shaders took to compile, in milliseconds, until the first picture has taken it.
    private var compile: Double?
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
            library = try device.makeLibrary(source: Shaders.source, options: nil)
        } catch {
            throw LivenError("the GPU painter's shaders did not compile: \(error.localizedDescription)")
        }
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
        let soften = MTLRenderPipelineDescriptor()
        soften.vertexFunction = try function("blur_vertex")
        soften.fragmentFunction = try function("blur_fragment")
        soften.colorAttachments[0].pixelFormat = .r8Unorm
        do {
            main = try device.makeRenderPipelineState(descriptor: paint)
            masking = try device.makeRenderPipelineState(descriptor: mask)
            depthWriting = try device.makeRenderPipelineState(descriptor: depth)
            cover = try device.makeRenderPipelineState(descriptor: inside)
            coverMasking = try device.makeRenderPipelineState(descriptor: insideMask)
            reduce = try device.makeRenderPipelineState(descriptor: box)
            reduceSurface = try device.makeRenderPipelineState(descriptor: boxSurface)
            blur = try device.makeRenderPipelineState(descriptor: soften)
        } catch {
            throw LivenError("the GPU painter's pipelines could not be made: \(error.localizedDescription)")
        }
        compile = PaintTiming.since(start)
        // A clip is a count in the stencil: each mask adds one where the count stands at the masks before it,
        // and what is inside them all is drawn where the count is all of them. Seen through a camera, a mark is
        // drawn where it stands no farther than what has written its depth, and a group's marks again write it.
        var states: [DepthKey: MTLDepthStencilState] = [:]
        for (mode, passed) in [(Draw.Mode.paint, MTLStencilOperation.keep), (.push, .incrementClamp), (.pop, .decrementClamp), (.depth, .keep)] {
            for deep in [false, true] {
                let face = MTLStencilDescriptor()
                face.stencilCompareFunction = .equal
                face.depthStencilPassOperation = passed
                let d = MTLDepthStencilDescriptor()
                d.frontFaceStencil = face
                d.backFaceStencil = face
                d.depthCompareFunction = deep && (mode == .paint || mode == .depth) ? .lessEqual : .always
                d.isDepthWriteEnabled = deep && mode == .depth
                guard let state = device.makeDepthStencilState(descriptor: d) else { throw LivenError("the GPU painter could not make its stencil states") }
                states[DepthKey(mode: mode, deep: deep)] = state
            }
        }
        stencils = states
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
    private final class Targets {
        let width: Int, height: Int, by: Int
        /// The supersampled target, multisampled where the device can.
        let color: MTLTexture
        let depthStencil: MTLTexture
        /// What `color` resolves to; `color` itself with one sample a pixel.
        let resolved: MTLTexture
        /// The picture, at its own pixels.
        let picture: MTLTexture

        init(width: Int, height: Int, by: Int, color: MTLTexture, depthStencil: MTLTexture, resolved: MTLTexture, picture: MTLTexture) {
            self.width = width; self.height = height; self.by = by
            self.color = color; self.depthStencil = depthStencil; self.resolved = resolved; self.picture = picture
        }
    }

    /// The largest side of a texture.
    private static let side = 16384

    /// The texels a side of a page layers are flattened in.
    package static let layerPage = 4096

    /// A soft shadow is its layer's coverage under a Gaussian whose deviation is this share of the shadow's
    /// blur, in the picture's pixels. Core Graphics does not say what its blur is; half is what its shadows
    /// measure as (`GPUPainterTests.testASoftShadowSpreadsAsCoreGraphicsSpreadsOne`).
    package static let shadowSigma = 0.5

    /// A target or a texture of one pass.
    private func texture(_ format: MTLPixelFormat, _ w: Int, _ h: Int, samples: Int = 1, usage: MTLTextureUsage, storage: MTLStorageMode = .private) throws -> MTLTexture {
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
    private func factor(_ width: Int, _ height: Int) throws -> Int {
        let longer = max(width, height)
        if longer * Self.supersample <= Self.side { return Self.supersample }
        guard longer <= Self.side else {
            throw LivenError("the GPU painter paints a picture up to \(Self.side) px a side, not \(width) × \(height)")
        }
        return 1
    }

    /// A set of targets for a picture, from the pool where it has one of that size, so pictures painted on many
    /// threads at once do not each make a set a picture.
    private func targets(_ width: Int, _ height: Int, by: Int) throws -> Targets {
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

    private func give(back targets: Targets) {
        lock.lock()
        pool.append(targets)
        if pool.count > Self.pooled { pool.removeFirst() }
        lock.unlock()
    }

    // MARK: Textures

    /// A texture of a picture's pixels, sRGB-encoded, premultiplied, the top row first, with its smaller copies
    /// of itself, each made whole before any picture reads the texture: the one kept for the picture, or one
    /// made now and kept.
    private func texture(of image: CGImage) throws -> MTLTexture {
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
            /// A mask: one more where the count is `stencil`.
            case push
            /// A mask taken back: one fewer where the count is `stencil`.
            case pop
            /// A mark again, after its group, writing its depth where it is opaque and the count is `stencil`.
            case depth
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
    }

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
        let width = plan.pixels.width, height = plan.pixels.height
        guard width > 0, height > 0 else { throw LivenError("a picture is at least one pixel a side, not \(width) × \(height)") }
        let by = try factor(width, height)
        let start = PaintTiming.now()

        // What one pass draws: its vertices, its rows of the slot table, its calls, and the lines its strokes
        // widened on the picture are laid out from.
        final class Stream {
            var vertices: [PaintVertex] = [], slots: [PaintSlot] = [], draws: [Draw] = []
            var lines: [PaintLine] = []

            /// A run that follows the last one in the buffer, under its textures and its scissor, is one call
            /// with it.
            func add(_ draw: Draw) {
                if draw.mode == .paint || draw.mode == .depth, let last = draws.last, last.mode == draw.mode, last.kept == draw.kept, last.stencil == draw.stencil, last.texture === draw.texture, last.layer == draw.layer, last.blurred == draw.blurred,
                   last.scissor == draw.scissor, last.first + last.count == draw.first, last.page == nil || draw.page == nil || last.page == draw.page {
                    draws[draws.count - 1].count += draw.count
                    draws[draws.count - 1].page = last.page ?? draw.page
                } else {
                    draws.append(draw)
                }
            }

            /// A mesh's triangles under `slot`, as the call `draw` says but for where its vertices are.
            /// With `lines`, the index of the first of the mesh's `PaintLine`s in this stream, the row reads them.
            func add(_ mesh: [Tessellator.Point], _ slot: PaintSlot, _ draw: Draw, lines first: Int? = nil) {
                if mesh.isEmpty { return }
                let n = UInt32(slots.count)
                var slot = slot
                if let first {
                    slot.flags |= PaintSlot.line
                    slot.lineDelta = Int32(first - vertices.count)
                }
                slots.append(slot)
                var draw = draw
                draw.first = vertices.count
                draw.count = mesh.count
                add(draw)
                for p in mesh { vertices.append(PaintVertex(x: p.x, y: p.y, slot: n)) }
            }

            /// `rect` as two triangles under `slot`.
            func quad(_ rect: CGRect, _ slot: PaintSlot, _ draw: Draw) {
                let n = UInt32(slots.count)
                slots.append(slot)
                var draw = draw
                draw.first = vertices.count
                draw.count = 6
                add(draw)
                let x0 = Float(rect.minX), y0 = Float(rect.minY), x1 = Float(rect.maxX), y1 = Float(rect.maxY)
                vertices += [
                    PaintVertex(x: x0, y: y0, slot: n), PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x0, y: y1, slot: n),
                    PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x1, y: y1, slot: n), PaintVertex(x: x0, y: y1, slot: n),
                ]
            }
        }
        // The main pass's.
        let body = Stream()
        var tessellating = 0.0
        // How many meshes the picture asks the tessellation cache for, cut or found.
        var meshes = 0
        // A row of the ramp texture for each gradient the picture names.
        var rampOf: [ObjectIdentifier: UInt32] = [:], ramps: [UInt8] = []
        func ramp(_ gradient: CGGradient) throws -> UInt32 {
            if let row = rampOf[ObjectIdentifier(gradient)] { return row }
            let row = UInt32(rampOf.count)
            ramps += try Self.ramp(of: gradient)
            rampOf[ObjectIdentifier(gradient)] = row
            return row
        }
        // A pixel of the picture is `by` pixels a side of what is painted, which is what an outline is flattened for.
        let deviceScale = Tessellator.stretch(plan.toPixels) * Double(by)
        // How a shape's own space reaches the picture: the row's place, which the shader reads, and the whole way to
        // the picture's pixels. Flat, the row goes straight to the pixels and is the whole way; under a camera the
        // row goes to the plan's space and the frame's `world` takes it on.
        struct Through {
            var row: simd_float4x4
            var total: Transform3
            /// The shape's space to the plan's.
            var place: Transform3
        }
        let world = plan.world
        func through(_ place: Transform3) -> Through {
            if plan.deep { return Through(row: Self.float(place.matrix), total: world * place, place: place) }
            let m = place.flattened.concatenating(plan.toPixels)
            return Through(row: PaintSlot.place(m), total: Transform3(m), place: place)
        }
        // How finely a shape's outlines are cut, for marks reaching `reach` of its space through `place`: flat, by
        // the affine's stretch; under a camera, by the most it is stretched on screen at the reach's corners.
        func cutTolerance(_ place: Transform3, over reach: CGRect) -> Double {
            guard plan.deep else { return Tessellator.tolerance(for: place.flattened, deviceScale: deviceScale) }
            return Tessellator.tolerance(stretch: FramePlan.stretch(of: reach, through: world * place), deviceScale: Double(by))
        }
        // The masks a run of items is drawn inside are painted before the main pass, into a cell of a clip
        // texture's page: each mask counted in the page's stencil, then the cell filled where the count is all
        // of them, so the cell holds how much of each pixel is inside every mask. A mark of the run multiplies
        // by that, which is how Core Graphics applies a clip: by a pixel's coverage, not by which of its
        // samples a mask and a mark share.
        struct Cell {
            var page: Int
            /// The cell's corner in its page, and the rect of the picture it holds, both in the picture's pixels.
            var x: Int, y: Int
            var rect: CGRect
        }
        enum Inside {
            /// No mask.
            case open
            case cell(Cell)
            /// Masks that leave nothing of the picture.
            case nothing
        }
        struct Page {
            var draws: [Draw] = []
            /// Where the next cell goes: along a shelf as tall as its tallest cell.
            var x = 0, y = 0, shelf = 0
            var height = 0
            /// A page as large as the picture, each cell at its own place in the picture: a cell painted to be
            /// kept, which must come out the same wherever a page of the picture's own would have put it, since
            /// an outline moved to another place in a page falls on its samples a little otherwise.
            var aligned = false
            var rects: [CGRect] = []
        }
        var pages: [Page] = [], cells = 0
        // The page the next cell of the picture's own goes in.
        var packed: Int?
        var maskVertices: [PaintVertex] = [], maskSlots: [PaintSlot] = []
        // A page is as wide as the picture and at most four pictures tall, or as tall as a texture may be.
        let pageMost = max(height, min(Self.side / by, 4 * height))
        var run: (item: FramePlan.Item, inside: Inside)?
        // Every set of masks the picture has painted a cell for, with the cell.
        var entered: [(item: FramePlan.Item, inside: Inside)] = []
        // The store's pages of kept cells this picture reads, a cell's `page` counting them down from -1, and
        // the cells it paints into them: each painted in a page of the picture's own and then copied across.
        let keeping = plan.view
        var restPages: [MTLTexture] = []
        var fresh: [(key: PaintStore.ClipKey, cell: PaintStore.ClipCell, from: Cell)] = []
        func restPage(_ texture: MTLTexture) -> Int {
            if let i = restPages.firstIndex(where: { $0 === texture }) { return -(i + 1) }
            restPages.append(texture)
            return -restPages.count
        }
        func enter(_ item: FramePlan.Item) -> Inside {
            if let run, FramePlan.sameClips(run.item, item) { return run.inside }
            // Items apart in the picture's order that are drawn inside the same masks, as a union's many clipped
            // shapes are between the shapes it covers, read the one cell painted for the first of them.
            if let found = entered.first(where: { FramePlan.sameClips($0.item, item) && $0.item.clipsMoved == item.clipsMoved }) {
                run = found
                return found.inside
            }
            var inside = Inside.open
            defer {
                run = (item, inside)
                if !item.clips.isEmpty { entered.append((item, inside)) }
            }
            if item.clips.isEmpty { return inside }
            inside = .nothing
            // The masks of an item that has stopped have stopped too, so their coverage is kept with it.
            let key = keeping != nil && item.keep != nil && item.scissor == nil && !item.clipsMoved ? PaintStore.ClipKey(shapes: item.clips.map(\.shape), widths: item.clips.map(\.width)) : nil
            if let key, let keeping, let found = store.clipCell(key, in: keeping.set) {
                cells += 1
                inside = .cell(Cell(page: restPage(found.texture), x: found.x, y: found.y, rect: found.rect))
                return inside
            }
            // What of the picture every mask's box holds, inside the item's scissor.
            let m = through(item.clipSpace)
            var rect = CGRect(x: 0, y: 0, width: width, height: height)
            if let scissor = item.scissor { rect = rect.intersection(scissor.integral) }
            for mask in item.clips {
                let box = mask.box
                guard !box.isNull, !box.isInfinite, !rect.isNull else { return inside }
                rect = rect.intersection(plan.pixelBox(box, through: m.total).integral)
            }
            guard !rect.isNull, rect.width >= 1, rect.height >= 1 else { return inside }
            let w = Int(rect.width), h = Int(rect.height)
            var reserved: PaintStore.ClipCell?
            if key != nil, let keeping {
                reserved = store.reserveClip(width: w, height: h, pageWidth: width, pageHeight: pageMost, by: by, in: keeping.set, device: device)
                reserved?.rect = rect
            }
            let p: Int, cell: Cell
            if reserved != nil {
                if let free = pages.firstIndex(where: { page in page.aligned && !page.rects.contains { $0.intersects(rect) } }) {
                    p = free
                } else {
                    pages.append(Page(height: height, aligned: true))
                    p = pages.count - 1
                }
                pages[p].rects.append(rect)
                cell = Cell(page: p, x: Int(rect.minX), y: Int(rect.minY), rect: rect)
            } else {
                var q = packed ?? pages.count
                if q == pages.count { pages.append(Page()) }
                if pages[q].x + w > width {
                    pages[q].y += pages[q].shelf
                    pages[q].x = 0
                    pages[q].shelf = 0
                }
                if pages[q].y + h > pageMost {
                    pages.append(Page())
                    q = pages.count - 1
                }
                packed = q
                p = q
                cell = Cell(page: p, x: pages[p].x, y: pages[p].y, rect: rect)
                pages[p].x += w
                pages[p].shelf = max(pages[p].shelf, h)
                pages[p].height = max(pages[p].height, cell.y + h)
            }
            cells += 1
            let area = CGRect(x: cell.x, y: cell.y, width: w, height: h)
            let began = PaintTiming.now()
            let tolerance = cutTolerance(item.clipSpace, over: item.clips.reduce(CGRect.null) { $0.union($1.box) })
            for (level, mask) in item.clips.enumerated() {
                var slot = PaintSlot()
                slot.place = m.row
                slot.offset = SIMD2(Float(Double(cell.x) - rect.minX), Float(Double(cell.y) - rect.minY))
                let n = UInt32(maskSlots.count)
                maskSlots.append(slot)
                // Each part is counted at the mask's level where the count still stands at the level, so where
                // parts overlap the count rises once: the mask covers where any part does.
                for part in mask.parts {
                    let mesh = TessellationCache.shared.fill(part.path, rule: part.rule, tolerance: tolerance)
                    meshes += 1
                    if mesh.isEmpty { continue }
                    pages[p].draws.append(Draw(texture: blank, first: maskVertices.count, count: mesh.count, scissor: area, mode: .push, stencil: UInt32(level)))
                    for point in mesh { maskVertices.append(PaintVertex(x: point.x, y: point.y, slot: n)) }
                }
            }
            tessellating += PaintTiming.since(began)
            let n = UInt32(maskSlots.count)
            maskSlots.append(Self.screenSlot())
            pages[p].draws.append(Draw(texture: blank, first: maskVertices.count, count: 6, scissor: area, stencil: UInt32(item.clips.count)))
            let x0 = Float(area.minX), y0 = Float(area.minY), x1 = Float(area.maxX), y1 = Float(area.maxY)
            maskVertices += [
                PaintVertex(x: x0, y: y0, slot: n), PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x0, y: y1, slot: n),
                PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x1, y: y1, slot: n), PaintVertex(x: x0, y: y1, slot: n),
            ]
            if let key, let reserved {
                fresh.append((key, reserved, cell))
                inside = .cell(Cell(page: restPage(reserved.texture), x: reserved.x, y: reserved.y, rect: rect))
            } else {
                inside = .cell(cell)
            }
            return inside
        }
        // A slot inside a run's masks reads their cell.
        func clip(_ slot: inout PaintSlot, _ cell: Cell?) {
            guard let cell else { return }
            slot.flags |= PaintSlot.clipped
            slot.clip = SIMD4(Float(cell.rect.minX), Float(cell.rect.minY), Float(cell.rect.width), Float(cell.rect.height))
            slot.clipAt = SIMD2(Float(cell.x * by), Float(cell.y * by))
        }
        // The layers of the picture, each flattened in a cell of a page before the main pass. A page is
        // measured in the picture's pixels and painted, as the picture is, `by` texels a side to each.
        var atlas = LayerAtlas(side: Self.layerPage / by)
        var layerPages: [Stream] = []
        // The cells of each page whose coverage is blurred for a soft shadow, with how far.
        var softs: [[(cell: CGRect, sigma: Double)]] = []
        let whole = CGRect(x: 0, y: 0, width: width, height: height)
        // While an item's marks are made to be kept, each row that is a mark's shadow, with how solid its mark is.
        var castLog: [(slot: Int, alpha: Float)]?

        // Marks under slots that take them from the shape's own space through `m` to the picture's pixels and
        // on by `shift`, at `opacity`, in each mark's color or its gradient across the mark's box. A mark's
        // triangles never overlap one another, so one mark at any alpha, and several at an alpha of 1, are
        // what a flattened layer would show. With `shadow`, which is hard, each mark's triangles go down a
        // second time before it, moved by the shadow's offset in the shadow's color.
        func marks(_ ops: [PaintOp], of source: FramePlan.Source, through m: Through, tolerance: Double, opacity: Double, shift: SIMD2<Float>, shadow: PaintShadow?, scissor: CGRect?, cell: Cell?, into s: Stream, flattening: Bool) throws {
            // How many masks the operations have opened, counted in the pass's own stencil, innermost last.
            var level = 0
            var opened: [[Tessellator.Point]] = []
            // A mesh in no color: what a mask is counted by.
            func mask(_ mesh: [Tessellator.Point], _ mode: Draw.Mode) {
                var slot = PaintSlot()
                slot.place = m.row
                slot.offset = shift
                slot.color = SIMD4(0, 0, 0, 0)
                s.add(mesh, slot, Draw(texture: blank, first: 0, count: 0, scissor: scissor, mode: mode, stencil: UInt32(level)))
            }
            var i = 0
            while i < ops.count {
                let op = ops[i]
                i += 1
                let began = PaintTiming.now()
                let mesh: [Tessellator.Point], ink: Fill, size: CGSize
                // A stroke widened on the picture: where its lines begin in the stream, and its line units' size.
                var lines: Int?, lineScale: Float = 1
                switch op {
                case let .fill(path, rule, paint, box):
                    mesh = TessellationCache.shared.fill(path, rule: rule, tolerance: tolerance)
                    meshes += 1
                    ink = paint
                    size = box
                case let .stroke(path, style, paint, box, lineSpace) where plan.deep && !style.narrows:
                    let made = TessellationCache.shared.screenStroke(path, style, lineSpace: lineSpace, tolerance: tolerance)
                    meshes += 1
                    mesh = made.points
                    lines = s.lines.count
                    s.lines += made.lines
                    lineScale = Float((m.place * Transform3(lineSpace ?? .identity)).planeStretch)
                    ink = paint
                    size = box
                case let .stroke(path, style, paint, box, lineSpace):
                    mesh = TessellationCache.shared.stroke(path, style, lineSpace: lineSpace, tolerance: tolerance)
                    meshes += 1
                    ink = paint
                    size = box
                case let .beginClip(path, rule):
                    // One more mask, in the shape's own space, inside the item's own.
                    let mesh = TessellationCache.shared.fill(path, rule: rule, tolerance: tolerance)
                    tessellating += PaintTiming.since(began)
                    meshes += 1
                    mask(mesh, .push)
                    opened.append(mesh)
                    level += 1
                    continue
                case .endClip:
                    guard let mesh = opened.popLast() else { throw LivenError("\(source) ends a clip it did not begin") }
                    mask(mesh, .pop)
                    level -= 1
                    continue
                case let .beginLayer(inner, cast):
                    // Everything up to the layer's own end is flattened and set down here, among the marks
                    // about it.
                    var depth = 1, j = i
                    while j < ops.count {
                        if case .beginLayer = ops[j] { depth += 1 }
                        if case .endLayer = ops[j] {
                            depth -= 1
                            if depth == 0 { break }
                        }
                        j += 1
                    }
                    guard j < ops.count else { throw LivenError("\(source) begins a layer it does not end") }
                    guard !flattening else { throw LivenError("the GPU painter cannot yet paint a layer inside a layer, which \(source) asks for") }
                    try layer(Array(ops[i ..< j]), of: source, through: m, tolerance: tolerance, opacity: inner * opacity, shadow: cast, scissor: scissor, level: level, cell: cell, into: s)
                    i = j + 1
                    continue
                case .endLayer:
                    throw LivenError("\(source) ends a layer it did not begin")
                case let .image(image, rect, tint, alpha):
                    // The picture across its rect, the right way up; with a tint, the tint wherever the
                    // picture has alpha.
                    let rect = rect.standardized
                    guard rect.width > 0, rect.height > 0, alpha > 0 else { continue }
                    guard shadow == nil else { throw LivenError("the GPU painter casts a picture's shadow from a layer, and \(source) asks for it directly") }
                    var slot = PaintSlot()
                    clip(&slot, cell)
                    slot.place = m.row
                    slot.offset = shift
                    slot.g0 = SIMD2(Float(rect.minX), Float(rect.minY))
                    slot.g1 = SIMD2(Float(rect.width), Float(rect.height))
                    if let tint {
                        slot.kind = PaintSlot.tinted
                        slot.color = Self.flat(tint, opacity: alpha * opacity)
                    } else {
                        slot.kind = PaintSlot.image
                        let o = Float(alpha * opacity)
                        slot.color = SIMD4(o, o, o, o)
                    }
                    s.quad(rect, slot, Draw(texture: try texture(of: image), first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page))
                    continue
                }
                tessellating += PaintTiming.since(began)
                if mesh.isEmpty { continue }
                var slot = PaintSlot()
                clip(&slot, cell)
                slot.place = m.row
                slot.offset = shift
                slot.lineScale = lineScale
                switch ink {
                case let .color(color):
                    slot.color = Self.flat(color, opacity: opacity)
                    slot.kind = PaintSlot.flat
                case let .gradient(gradient, colors):
                    // The ramp's texels hold the stops' own alpha; the slot's color is the item's.
                    let o = Float(opacity)
                    slot.color = SIMD4(o, o, o, o)
                    slot.ramp = try ramp(colors)
                    if gradient.radial {
                        slot.kind = PaintSlot.radial
                        slot.g0 = SIMD2(Float(max(size.width, 1e-9) / 2), Float(max(size.height, 1e-9) / 2))
                    } else {
                        let line = gradient.ends(w: size.width, h: size.height)
                        slot.kind = PaintSlot.linear
                        slot.g0 = SIMD2(Float(line.start.x), Float(line.start.y))
                        slot.g1 = SIMD2(Float(line.end.x), Float(line.end.y))
                    }
                }
                let draw = Draw(texture: blank, first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page)
                if let shadow, shadow.color.w > 0 {
                    // The shadow of a mark in one color is the mark's own triangles, as dark as the mark is solid.
                    guard case .color = ink, shadow.blur == 0 else { throw LivenError("the GPU painter casts only a hard shadow of a mark in one color directly, and \(source) asks for another") }
                    var cast = slot
                    cast.kind = PaintSlot.flat
                    cast.flags |= PaintSlot.cast
                    cast.color = shadow.color * slot.color.w
                    cast.offset = shift + SIMD2(Float(shadow.dx), Float(shadow.dy))
                    castLog?.append((s.slots.count, slot.color.w))
                    s.add(mesh, cast, draw, lines: lines)
                }
                s.add(mesh, slot, draw, lines: lines)
            }
            guard opened.isEmpty else { throw LivenError("\(source) begins a clip it does not end") }
        }

        // Marks flattened: painted at an alpha of 1 into a cell of a layer page, then set down in `s` as one
        // quad at `opacity`, texel on pixel, over their shadow, which is the cell's alpha, blurred where the
        // shadow is soft, in the shadow's color at the shadow's offset. The cell holds what of the picture the
        // marks reach, and for a soft shadow as far again as its blur spreads them.
        func layer(_ ops: [PaintOp], of source: FramePlan.Source, through m: Through, tolerance: Double, opacity: Double, shadow: PaintShadow?, scissor: CGRect?, level: Int, cell: Cell?, into s: Stream) throws {
            var box = CGRect.null
            // Under a camera the layer's quads stand at the depth of the nearest corner of what it holds.
            var near = 1.0
            for op in ops {
                let reach = FramePlan.reach(of: [op])
                if reach.isNull { continue }
                box = box.union(plan.pixelBox(reach, through: m.total))
                if plan.deep {
                    for corner in [CGPoint(x: reach.minX, y: reach.minY), CGPoint(x: reach.maxX, y: reach.minY), CGPoint(x: reach.minX, y: reach.maxY), CGPoint(x: reach.maxX, y: reach.maxY)] {
                        let h = m.total.homogeneous(Point3(Double(corner.x), Double(corner.y), 0))
                        if h.w > 1e-6 { near = min(near, h.z / h.w) }
                    }
                }
            }
            let cast = shadow.flatMap { $0.color.w > 0 ? $0 : nil }
            let sigma = abs(cast?.blur ?? 0) * Self.shadowSigma
            let margin = sigma > 0 ? Int((3 * sigma).rounded(.up)) : 0
            // What falls outside the picture is kept only as far as its shadow could fall back into it.
            let dx = cast?.dx ?? 0, dy = cast?.dy ?? 0
            let limit = whole.insetBy(dx: -(abs(dx).rounded(.up) + Double(margin)), dy: -(abs(dy).rounded(.up) + Double(margin)))
            guard !box.isNull, box.width.isFinite, box.height.isFinite else { return }
            let rect = box.insetBy(dx: -2, dy: -2).integral.intersection(limit)
            guard !rect.isNull, rect.width >= 1, rect.height >= 1 else { return }
            let w = Int(rect.width) + 2 * margin, h = Int(rect.height) + 2 * margin
            let place = atlas.place(width: w, height: h)
            while layerPages.count <= place.page {
                layerPages.append(Stream())
                softs.append([])
            }
            // Where the marks stand in the page: inside the room left about them for the blur.
            let inner = CGRect(x: Double(place.x + margin), y: Double(place.y + margin), width: rect.width, height: rect.height)
            let shift = SIMD2<Float>(Float(inner.minX - rect.minX), Float(inner.minY - rect.minY))
            try marks(ops, of: source, through: m, tolerance: tolerance, opacity: 1, shift: shift, shadow: nil, scissor: inner, cell: nil, into: layerPages[place.page], flattening: true)

            let scale = Float(by)
            let low = SIMD2<Float>(Float(place.x), Float(place.y)) * scale, high = low + SIMD2<Float>(Float(w), Float(h)) * scale
            let draw = Draw(texture: blank, first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page, layer: place.page)
            if let cast {
                var slot = Self.screenSlot()
                if plan.deep { slot.place.columns.3.z = Float(near) }
                clip(&slot, cell)
                slot.kind = PaintSlot.shadow
                slot.color = cast.color * Float(opacity)
                slot.g0 = (shift - SIMD2<Float>(Float(dx), Float(dy))) * scale
                slot.g1 = low
                slot.spare = high
                var draw = draw
                if sigma > 0 {
                    slot.flags |= PaintSlot.blurred
                    draw.blurred = true
                    softs[place.page].append((CGRect(x: place.x, y: place.y, width: w, height: h), sigma))
                }
                s.quad(rect.insetBy(dx: -Double(margin), dy: -Double(margin)).offsetBy(dx: dx, dy: dy).insetBy(dx: -1, dy: -1), slot, draw)
            }
            var slot = Self.screenSlot()
            if plan.deep { slot.place.columns.3.z = Float(near) }
            clip(&slot, cell)
            slot.kind = PaintSlot.layer
            let o = Float(opacity)
            slot.color = SIMD4(o, o, o, o)
            slot.g0 = shift * scale
            slot.g1 = low
            slot.spare = high
            s.quad(rect, slot, draw)
        }

        // Nothing before the last item that hides everything under it is painted.
        let view = plan.view
        var firstItem = 0
        for i in plan.items.indices.reversed() where !plan.deep {
            let item = plan.items[i]
            if item.stored ? (item.moved == nil && item.keep.flatMap { view?.kept($0) }?.covers ?? false) : plan.covers(item) {
                firstItem = i
                break
            }
        }
        // What this picture changes in its copy of the store's slot table: the rows drawn inside a cell of
        // masks, and the shadows' rows where the ground stands otherwise than when they were written.
        var clipPatches: [(rows: Range<Int>, cell: Cell)] = [], castPatches: [(row: Int, color: SIMD4<Float>)] = []
        // And the rows of what the Stage is moving, each with the affine it takes in the picture's pixels, or seen
        // through a camera, the transform it takes in the plan's space.
        var movePatches: [(rows: Range<Int>, by: CGAffineTransform)] = []
        var deepMovePatches: [(rows: Range<Int>, by: Transform3)] = []
        var keptTriangles = 0, keptRows = 0
        var painted = (direct: 0, layered: 0, kept: 0)
        // Marks that are one color or a picture, with no mask or layer of their own, lie in the arena as they
        // are; a gradient's ramp, a mask's count and a layer's cell are a picture's own.
        func lies(_ item: FramePlan.Item) -> Bool {
            guard case .direct = item.route else { return false }
            for op in item.ops {
                switch op {
                case .fill(_, _, .color, _), .stroke(_, _, .color, _, _), .image: continue
                default: return false
                }
            }
            return true
        }

        // The items in the order their groups are painted, each marked where it ends a group whose marks are to
        // write their depth before the next: under a camera, every group but the last.
        let groups = plan.groups(world: world) { item in
            guard item.stored else { return (item.place, FramePlan.reach(of: item.ops)) }
            guard let keep = item.keep, let kept = view?.kept(keep) else { return nil }
            return ((item.moved ?? .identity) * kept.place, kept.box)
        }.map { $0.filter { $0 >= firstItem } }.filter { !$0.isEmpty }
        var sequence: [(index: Int, ends: Bool)] = []
        for (g, group) in groups.enumerated() {
            for (k, i) in group.enumerated() { sequence.append((i, plan.deep && g < groups.count - 1 && k == group.count - 1)) }
        }
        // Where the group being painted began among the main pass's draws.
        var groupStart = body.draws.count
        for (i, ends) in sequence {
            // A group painted, its marks are drawn again writing their depth where they are opaque: its masks
            // counted and taken back as they were, so each stands at the count it was painted at.
            defer {
                if ends {
                    for var draw in body.draws[groupStart ..< body.draws.count] {
                        if draw.mode == .paint { draw.mode = .depth }
                        body.add(draw)
                    }
                    groupStart = body.draws.count
                }
            }
            var item = plan.items[i]
            var kept: PaintStore.Kept?
            if item.stored {
                guard let keep = item.keep, let k = view?.kept(keep) else { throw LivenError("the GPU painter was told \(item.source) is kept, and it is not") }
                kept = k
                if k.marks == nil, var whole = k.item {
                    whole.shadow = item.shadow
                    whole.scissor = item.scissor
                    whole.clipMoment = item.clipMoment
                    whole.clips = item.clips
                    whole.clipsMoved = item.clipsMoved
                    if let moved = item.moved { whole.place = moved * whole.place }
                    item = whole
                }
            }
            var cell: Cell?
            switch enter(item) {
            case .open: break
            case let .cell(c): cell = c
            case .nothing: continue
            }
            let m = through(item.place)
            let reach = FramePlan.reach(of: item.ops)
            let tolerance = cutTolerance(item.place, over: plan.deep ? reach : .null)
            if let keep = item.keep, let view, kept == nil {
                var made = PaintStore.Kept(keep: keep, cast: (item.shadow?.color.w ?? 0) > 0, covers: plan.covers(item), clips: item.clips,
                                           tolerance: tolerance, place: item.place, box: reach)
                if lies(item) {
                    let scratch = Stream()
                    castLog = []
                    try marks(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shift: SIMD2(0, 0), shadow: item.shadow, scissor: nil, cell: nil, into: scratch, flattening: false)
                    made.marks = PaintStore.Marks(draws: scratch.draws, slots: 0 ..< scratch.slots.count, casts: castLog ?? [], shadow: item.shadow?.color ?? SIMD4(0, 0, 0, 0), triangles: scratch.vertices.count / 3)
                    castLog = nil
                    kept = try store.keep(made, vertices: scratch.vertices, lines: scratch.lines, slots: scratch.slots, in: view.set, device: device)
                } else {
                    made.item = item
                    kept = try store.keep(made, vertices: [], slots: [], in: view.set, device: device)
                }
            }
            if let marks = kept?.marks {
                // Seen through a camera, a kept thing now drawn at another scale step is drawn as kept this once
                // and forgotten, so the next picture cuts it again at its new step.
                if plan.deep, item.stored, let k = kept, let keep = item.keep, let view,
                   cutTolerance((item.moved ?? .identity) * k.place, over: k.box) != k.tolerance {
                    store.stale(keep, in: view.set)
                }
                for var draw in marks.draws {
                    draw.scissor = item.scissor
                    draw.page = cell?.page
                    draw.kept = true
                    body.add(draw)
                }
                if let cell, !marks.slots.isEmpty { clipPatches.append((marks.slots, cell)) }
                if let moved = item.moved, !marks.slots.isEmpty {
                    if plan.deep {
                        deepMovePatches.append((marks.slots, moved))
                    } else {
                        movePatches.append((marks.slots, plan.toPixels.inverted().concatenating(moved.flattened).concatenating(plan.toPixels)))
                    }
                }
                let color = item.shadow?.color ?? SIMD4(0, 0, 0, 0)
                if !marks.casts.isEmpty, color != marks.shadow { for c in marks.casts { castPatches.append((c.slot, color * c.alpha)) } }
                keptTriangles += marks.triangles
                keptRows += marks.slots.count
                painted.direct += 1
                painted.kept += 1
                continue
            }
            switch item.route {
            case .layered:
                painted.layered += 1
                try layer(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shadow: item.shadow, scissor: item.scissor, level: 0, cell: cell, into: body)
            case .direct:
                painted.direct += 1
                try marks(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shift: SIMD2(0, 0), shadow: item.shadow, scissor: item.scissor, cell: cell, into: body, flattening: false)
            }
        }

        let targets = try targets(width, height, by: by)
        var rampTexture = blank
        if !ramps.isEmpty {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: Self.rampWidth, height: rampOf.count, mipmapped: false)
            guard let texture = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make its gradients' ramps") }
            texture.replace(region: MTLRegionMake2D(0, 0, Self.rampWidth, rampOf.count), mipmapLevel: 0, withBytes: ramps, bytesPerRow: Self.rampWidth * 4)
            rampTexture = texture
        }
        guard let commands = queue.makeCommandBuffer() else { throw LivenError("the GPU painter could not start a picture") }

        // A run of draws encoded into a pass over a target `w` by `h` pixels of the picture.
        // `deep` says whether the pass settles what is in front by depth, and `depthWriting` is the pipeline its
        // `.depth` draws use: the main pass of a picture seen through a camera alone, whatever its pages' frame says.
        func encode(_ draws: [Draw], in encoder: MTLRenderCommandEncoder, vertices: [PaintVertex], slots: [PaintSlot], lines: [PaintLine] = [], kept: (vertices: MTLBuffer, slots: MTLBuffer, lines: MTLBuffer?)? = nil, w: Int, h: Int, paint: MTLRenderPipelineState, mask: MTLRenderPipelineState,
                    deep: Bool = false, depthWriting: MTLRenderPipelineState? = nil, clips: [MTLTexture], rest: [MTLTexture] = [], layers: [MTLTexture] = [], blurs: [MTLTexture?] = []) throws -> Int {
            if vertices.isEmpty, kept == nil { return 0 }
            var own: (vertices: MTLBuffer, slots: MTLBuffer)?
            if !vertices.isEmpty {
                guard let vertexBuffer = vertices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
                      let slotBuffer = slots.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
                    throw LivenError("the GPU painter could not make its buffers")
                }
                own = (vertexBuffer, slotBuffer)
            }
            // Every pass, a page's as the picture's, is told the picture's world: a page's rows reach their cell by
            // an offset added in pixels, after the world has laid them on the picture.
            var frame = PaintFrame(world: plan.deep ? Self.float(world.matrix) : PaintFrame.flatWorld, size: SIMD2(Float(w), Float(h)), by: UInt32(by),
                                   focal: Float(plan.focal), deep: plan.deep ? 1 : 0)
            encoder.setVertexBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
            // The lines the pass's own strokes are widened from, or one blank line where it has none.
            var ownLines: MTLBuffer?
            if !lines.isEmpty {
                guard let lineBuffer = lines.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
                    throw LivenError("the GPU painter could not make its buffers")
                }
                ownLines = lineBuffer
            }
            func bindLines(_ buffer: MTLBuffer?) {
                if let buffer {
                    encoder.setVertexBuffer(buffer, offset: 0, index: 3)
                } else {
                    var blankLine = PaintLine(middle: SIMD2(0, 0), along: SIMD2(1, 0), offset: SIMD2(0, 0))
                    encoder.setVertexBytes(&blankLine, length: MemoryLayout<PaintLine>.stride, index: 3)
                }
            }
            encoder.setFragmentBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
            encoder.setFragmentSamplerState(nearest, index: 0)
            encoder.setFragmentSamplerState(smooth, index: 1)
            encoder.setFragmentSamplerState(detailed, index: 2)
            encoder.setFragmentTexture(rampTexture, index: 1)
            encoder.setFragmentTexture(blank, index: 2)
            let bounds = CGRect(x: 0, y: 0, width: w * by, height: h * by)
            let whole = MTLScissorRect(x: 0, y: 0, width: w * by, height: h * by)
            var mode: Draw.Mode?, page: Int?, drawn = 0, reading: Bool?
            for draw in draws {
                // The store's vertices and rows, or the picture's own.
                if reading != draw.kept {
                    guard let from = draw.kept ? kept.map({ ($0.vertices, $0.slots) }) : own else { continue }
                    encoder.setVertexBuffer(from.0, offset: 0, index: 0)
                    encoder.setVertexBuffer(from.1, offset: 0, index: 1)
                    encoder.setFragmentBuffer(from.1, offset: 0, index: 1)
                    bindLines(draw.kept ? kept?.lines : ownLines)
                    reading = draw.kept
                }
                var scissor = whole
                if let rect = draw.scissor {
                    // Outward to whole pixels: what is cut inside a pixel was cut when the item was drawn.
                    let r = rect.applying(CGAffineTransform(scaleX: Double(by), y: Double(by))).integral.intersection(bounds)
                    if r.isNull || r.width < 1 || r.height < 1 { continue }
                    scissor = MTLScissorRect(x: Int(r.minX), y: Int(r.minY), width: Int(r.width), height: Int(r.height))
                }
                encoder.setScissorRect(scissor)
                if mode != draw.mode, let state = stencils[DepthKey(mode: draw.mode, deep: deep)] {
                    switch draw.mode {
                    case .paint: encoder.setRenderPipelineState(paint)
                    case .push, .pop: encoder.setRenderPipelineState(mask)
                    case .depth:
                        guard let depthWriting else { continue }
                        encoder.setRenderPipelineState(depthWriting)
                    }
                    encoder.setDepthStencilState(state)
                    mode = draw.mode
                }
                if let p = draw.page, p != page, p >= 0 ? p < clips.count : -p <= rest.count {
                    encoder.setFragmentTexture(p >= 0 ? clips[p] : rest[-p - 1], index: 2)
                    page = p
                }
                encoder.setStencilReferenceValue(draw.stencil)
                var read = draw.texture
                if let p = draw.layer, p < layers.count { read = (draw.blurred ? blurs[p] : nil) ?? layers[p] }
                encoder.setFragmentTexture(read, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: draw.first, vertexCount: draw.count)
                drawn += 1
            }
            return drawn
        }

        // The layer pages, each painted in a pass of its own, and then, for a page with a soft shadow, its
        // cells' coverage blurred across and then down at the picture's own pixels.
        var layerTextures: [MTLTexture] = [], blurTextures: [MTLTexture?] = []
        let scratch: MTLStorageMode = device.hasUnifiedMemory ? .memoryless : .private
        for (p, page) in atlas.pages.enumerated() {
            let pw = max(page.width, 1), ph = max(page.height, 1)
            let w = pw * by, h = ph * by
            let resolved = try texture(.rgba8Unorm, w, h, usage: [.renderTarget, .shaderRead])
            let color = samples > 1 ? try texture(.rgba8Unorm, w, h, samples: samples, usage: .renderTarget, storage: scratch) : resolved
            let flat = MTLRenderPassDescriptor()
            flat.colorAttachments[0].texture = color
            flat.colorAttachments[0].loadAction = .clear
            flat.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
            if samples > 1 {
                flat.colorAttachments[0].resolveTexture = resolved
                flat.colorAttachments[0].storeAction = .multisampleResolve
            } else {
                flat.colorAttachments[0].storeAction = .store
            }
            let depthStencil = try texture(Self.depthStencilFormat, w, h, samples: samples, usage: .renderTarget, storage: scratch)
            flat.stencilAttachment.texture = depthStencil
            flat.stencilAttachment.loadAction = .clear
            flat.stencilAttachment.clearStencil = 0
            flat.stencilAttachment.storeAction = .dontCare
            flat.depthAttachment.texture = depthStencil
            flat.depthAttachment.loadAction = .clear
            flat.depthAttachment.clearDepth = 1
            flat.depthAttachment.storeAction = .dontCare
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: flat) else { throw LivenError("the GPU painter could not start its layer pass") }
            if !plan.deep { encoder.setDepthClipMode(.clamp) }
            _ = try encode(layerPages[p].draws, in: encoder, vertices: layerPages[p].vertices, slots: layerPages[p].slots, lines: layerPages[p].lines, w: pw, h: ph, paint: main, mask: masking, clips: [])
            encoder.endEncoding()
            layerTextures.append(resolved)
            if softs[p].isEmpty {
                blurTextures.append(nil)
                continue
            }
            var source = resolved
            for (channel, step) in [SIMD2<Float>(1, 0), SIMD2<Float>(0, 1)].enumerated() {
                let target = try texture(.r8Unorm, pw, ph, usage: [.renderTarget, .shaderRead])
                let soften = MTLRenderPassDescriptor()
                soften.colorAttachments[0].texture = target
                soften.colorAttachments[0].loadAction = .clear
                soften.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
                soften.colorAttachments[0].storeAction = .store
                guard let encoder = commands.makeRenderCommandEncoder(descriptor: soften) else { throw LivenError("the GPU painter could not start its blur pass") }
                encoder.setRenderPipelineState(blur)
                encoder.setFragmentTexture(source, index: 0)
                encoder.setFragmentSamplerState(smooth, index: 0)
                for soft in softs[p] {
                    var told = PaintBlur(rect: SIMD4(Float(soft.cell.minX), Float(soft.cell.minY), Float(soft.cell.width), Float(soft.cell.height)), size: SIMD2(Float(pw), Float(ph)), step: step,
                                         sigma: Float(soft.sigma), radius: UInt32((3 * soft.sigma).rounded(.up)), channel: UInt32(channel), by: UInt32(channel == 0 ? by : 1))
                    encoder.setVertexBytes(&told, length: MemoryLayout<PaintBlur>.stride, index: 0)
                    encoder.setFragmentBytes(&told, length: MemoryLayout<PaintBlur>.stride, index: 0)
                    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                }
                encoder.endEncoding()
                source = target
            }
            blurTextures.append(source)
        }

        // The clip texture's pages, each painted in a pass of its own before anything reads it.
        var clipTextures: [MTLTexture] = []
        for page in pages {
            let w = width * by, h = max(page.height, 1) * by
            func texture(_ format: MTLPixelFormat, samples: Int, usage: MTLTextureUsage, storage: MTLStorageMode) throws -> MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
                if samples > 1 {
                    d.textureType = .type2DMultisample
                    d.sampleCount = samples
                }
                d.usage = usage
                d.storageMode = storage
                guard let t = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make a \(w) × \(h) page of clips") }
                return t
            }
            let resolved = try texture(.r8Unorm, samples: 1, usage: [.renderTarget, .shaderRead], storage: .private)
            let color = samples > 1 ? try texture(.r8Unorm, samples: samples, usage: .renderTarget, storage: scratch) : resolved
            let stencil = try texture(.stencil8, samples: samples, usage: .renderTarget, storage: scratch)
            let masks = MTLRenderPassDescriptor()
            masks.colorAttachments[0].texture = color
            masks.colorAttachments[0].loadAction = .clear
            masks.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
            if samples > 1 {
                masks.colorAttachments[0].resolveTexture = resolved
                masks.colorAttachments[0].storeAction = .multisampleResolve
            } else {
                masks.colorAttachments[0].storeAction = .store
            }
            masks.stencilAttachment.texture = stencil
            masks.stencilAttachment.loadAction = .clear
            masks.stencilAttachment.clearStencil = 0
            masks.stencilAttachment.storeAction = .dontCare
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: masks) else { throw LivenError("the GPU painter could not start its clip pass") }
            _ = try encode(page.draws, in: encoder, vertices: maskVertices, slots: maskSlots, w: width, h: max(page.height, 1), paint: cover, mask: coverMasking, clips: [])
            encoder.endEncoding()
            clipTextures.append(resolved)
        }
        // Each cell painted to be kept is copied to where it lies in the store's page.
        if !fresh.isEmpty, let blit = commands.makeBlitCommandEncoder() {
            for f in fresh where f.from.page >= 0 && f.from.page < clipTextures.count {
                blit.copy(from: clipTextures[f.from.page], sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: f.from.x * by, y: f.from.y * by, z: 0),
                          sourceSize: MTLSize(width: Int(f.from.rect.width) * by, height: Int(f.from.rect.height) * by, depth: 1),
                          to: f.cell.texture, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin(x: f.cell.x * by, y: f.cell.y * by, z: 0))
            }
            blit.endEncoding()
        }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targets.color
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        if samples > 1 {
            pass.colorAttachments[0].resolveTexture = targets.resolved
            pass.colorAttachments[0].storeAction = .multisampleResolve
        } else {
            pass.colorAttachments[0].storeAction = .store
        }
        pass.stencilAttachment.texture = targets.depthStencil
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.clearStencil = 0
        pass.stencilAttachment.storeAction = .dontCare
        pass.depthAttachment.texture = targets.depthStencil
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .dontCare
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start its main pass") }
        if !plan.deep { encoder.setDepthClipMode(.clamp) }
        // The store's arena and this picture's copy of its table, read after the last item was kept, so every
        // kept item drawn lies in both.
        var keptBuffers: (vertices: MTLBuffer, slots: MTLBuffer, lines: MTLBuffer?)?
        if let view, keptRows > 0 {
            let frame = store.frame(of: view.set)
            var table = frame.slots
            for patch in clipPatches { for row in patch.rows { clip(&table[row], patch.cell) } }
            for patch in movePatches {
                let a = patch.by
                func turned(_ v: SIMD4<Float>) -> SIMD4<Float> { SIMD4(Float(a.a) * v.x + Float(a.c) * v.y, Float(a.b) * v.x + Float(a.d) * v.y, v.z, v.w) }
                for row in patch.rows {
                    table[row].place.columns.0 = turned(table[row].place.columns.0)
                    table[row].place.columns.1 = turned(table[row].place.columns.1)
                    table[row].place.columns.3 = turned(table[row].place.columns.3) + SIMD4(Float(a.tx), Float(a.ty), 0, 0)
                }
            }
            for patch in castPatches { table[patch.row].color = patch.color }
            for patch in deepMovePatches {
                let by = Self.float(patch.by.matrix), stretch = Float(patch.by.planeStretch)
                for row in patch.rows {
                    table[row].place = by * table[row].place
                    table[row].lineScale *= stretch
                }
            }
            guard let arena = frame.arena, let rows = table.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
                throw LivenError("the GPU painter could not make its buffers")
            }
            keptBuffers = (arena, rows, frame.lines)
        }
        let drawn = try encode(body.draws, in: encoder, vertices: body.vertices, slots: body.slots, lines: body.lines, kept: keptBuffers, w: width, h: height, paint: main, mask: masking,
                                 deep: plan.deep, depthWriting: depthWriting, clips: clipTextures, rest: restPages, layers: layerTextures, blurs: blurTextures)
        encoder.endEncoding()

        let down = MTLRenderPassDescriptor()
        var final = targets.picture
        if let surface {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = device.hasUnifiedMemory ? .shared : .managed
            guard let on = device.makeTexture(descriptor: d, iosurface: surface, plane: 0) else {
                throw LivenError("the GPU painter could not paint onto a \(width) × \(height) surface")
            }
            final = on
        }
        down.colorAttachments[0].texture = final
        down.colorAttachments[0].loadAction = .dontCare
        down.colorAttachments[0].storeAction = .store
        guard let reducer = commands.makeRenderCommandEncoder(descriptor: down) else { throw LivenError("the GPU painter could not start its reducing pass") }
        var factor = UInt32(by)
        reducer.setRenderPipelineState(surface == nil ? reduce : reduceSurface)
        reducer.setFragmentTexture(targets.resolved, index: 0)
        reducer.setFragmentBytes(&factor, length: MemoryLayout<UInt32>.stride, index: 0)
        reducer.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        reducer.endEncoding()
        if final.storageMode == .managed, let blit = commands.makeBlitCommandEncoder() {
            blit.synchronize(resource: final)
            blit.endEncoding()
        }

        timing.tessellate = tessellating
        timing.meshes = meshes
        timing.encode = PaintTiming.since(start) - tessellating
        let committed = PaintTiming.now()
        commands.commit()
        // Committed, so a picture committed after this one finds the cells painted.
        if let keeping { store.publish(fresh.map { ($0.key, $0.cell) }, in: keeping.set) }
        commands.waitUntilCompleted()
        timing.gpu = PaintTiming.since(committed)
        if let error = commands.error {
            throw LivenError("the GPU painter's picture failed: \(error.localizedDescription)")
        }

        let read = PaintTiming.now()
        var image: CGImage?
        if surface == nil {
            var data = Data(count: width * height * 4)
            data.withUnsafeMutableBytes { bytes in
                targets.picture.getBytes(bytes.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            }
            guard let provider = CGDataProvider(data: data as CFData),
                  let made = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
                throw LivenError("could not make a \(width) × \(height) picture")
            }
            image = made
        }
        give(back: targets)
        timing.readback = PaintTiming.since(read)
        timing.direct = painted.direct
        timing.layered = painted.layered
        timing.kept = painted.kept
        timing.layerPages = atlas.pages.count
        timing.clipPages = pages.count
        timing.draws = drawn
        timing.clips = cells
        timing.slots = keptRows + body.slots.count + layerPages.reduce(0) { $0 + $1.slots.count }
        timing.triangles = keptTriangles + (body.vertices.count + layerPages.reduce(0) { $0 + $1.vertices.count }) / 3
        return image
    }
}
