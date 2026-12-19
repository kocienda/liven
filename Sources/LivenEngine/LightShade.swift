import Foundation
import Metal
import simd

/// The shade one surface casts on another from the scene's light: before the main pass, every surface that casts
/// (`SurfacePaint.casts`) is drawn into a depth picture as the light sees it, along the light's way through an
/// orthographic view fitted to them, each through the vertex function it is painted by, so it is bent, carried
/// and pressed as it stands in the frame. The view is built in the world from each surface's own space to the
/// world (`Draw.Surface.world`), so a flat plan and a deep one take it alike. Drawn only where the picture holds a
/// lit surface (`PaintSurfaceRow.lit`), which alone is shaded by it. A translucent caster, drawn at less than its
/// whole opacity, is drawn apart: into a veil, the share of the light every translucent caster lets through
/// multiplied together, and a depth picture of the nearest of them, so a lit surface past it takes that share of the
/// light it would have taken, and a skin fading away lets its shade fade with it.
package enum LightShade {
    /// Texels a side of the light's picture.
    package static let side = 2048

    /// The light's view: the world to the light's picture, its x and y in its texels with y down, and its z, the
    /// depth, from 0 nearest the light to 1 farthest from it, through the box of every caster.
    package struct View: Equatable {
        package var toPicture: simd_double4x4
        package var side: Int

        /// The view along `light`, the way toward the light in the world, fitted to the casters, each a ball in the
        /// world that holds it; nil where there is no light's way or no caster.
        package static func fitted(light: SIMD3<Double>, balls: [(center: SIMD3<Double>, radius: Double)], side: Int) -> View? {
            let length = simd_length(light)
            guard length > 0, !balls.isEmpty else { return nil }
            let z = light / length
            // Any way across the light's will do for the picture's up; the world's least like the light's way.
            let a = abs(z)
            let across: SIMD3<Double> = a.x <= a.y && a.x <= a.z ? SIMD3(1, 0, 0) : (a.y <= a.z ? SIMD3(0, 1, 0) : SIMD3(0, 0, 1))
            let x = simd_normalize(simd_cross(across, z))
            let y = simd_cross(z, x)
            var lo = SIMD3<Double>(repeating: .infinity), hi = SIMD3<Double>(repeating: -.infinity)
            for b in balls {
                let c = SIMD3(simd_dot(b.center, x), simd_dot(b.center, y), simd_dot(b.center, z))
                lo = simd_min(lo, c - b.radius)
                hi = simd_max(hi, c + b.radius)
            }
            guard lo.x.isFinite, hi.x.isFinite else { return nil }
            // Square texels: the larger of the two half-widths across, about the middle of the box.
            let half = max(hi.x - lo.x, hi.y - lo.y, 1e-6) / 2
            let mid = SIMD2((lo.x + hi.x) / 2, (lo.y + hi.y) / 2)
            // A little room at both ends of the depth, so nothing of a caster is clipped at the near or far plane.
            let room = max(hi.z - lo.z, 1e-6) * 0.01 + 1e-3
            let near = hi.z + room, far = lo.z - room
            let s = Double(side)
            let k = s / (2 * half)
            let rows = [
                SIMD4(x.x * k, x.y * k, x.z * k, s / 2 - mid.x * k),
                SIMD4(-y.x * k, -y.y * k, -y.z * k, s / 2 + mid.y * k),
                SIMD4(-z.x, -z.y, -z.z, near) / (near - far),
                SIMD4<Double>(0, 0, 0, 1),
            ]
            return View(toPicture: simd_double4x4(rows: rows), side: side)
        }
    }

    /// A caster's draw as the light's picture takes it: its draw with its row placing it in the light's picture.
    static func casting(_ surface: MetalPainter.Draw.Surface, world: simd_float4x4, view: View) -> MetalPainter.Draw.Surface {
        var s = surface
        var row = PaintSurfaceRow()
        row.place = MetalPainter.float(view.toPicture) * world
        row.press = surface.row.press
        row.pressBand = surface.row.pressBand
        row.pressShare = surface.row.pressShare
        row.floor = surface.row.floor
        row.cut = surface.row.cut
        // Its opacity, which a translucent caster's veil is drawn by.
        row.color = SIMD4(0, 0, 0, min(max(surface.row.color.w, 0), 1))
        s.row = row
        return s
    }

    /// Whether a caster's draw, as `casting` made it, is translucent, and drawn into the veil.
    static func veils(_ casting: MetalPainter.Draw.Surface) -> Bool { casting.row.color.w < 1 }

    /// A ball in the world that holds a caster as it stands in the frame: its mesh's box in its own space, carried
    /// by each place its bones and carriers give it and then into the world. A place between a joint's rest and its
    /// whole turn is held by the balls of the two and the half way, and the whole is grown a little for the arc
    /// between them and for a press.
    static func ball(of surface: MetalPainter.Draw.Surface, world: simd_float4x4) -> (center: SIMD3<Double>, radius: Double) {
        let box = surface.drawnBounds
        let lo = box.min.vector, hi = box.max.vector
        let c = (lo + hi) / 2
        var r = simd_length(hi - lo) / 2
        var centers: [SIMD3<Double>] = [c]
        func turned(_ q: SIMD4<Float>) -> simd_quatd {
            let v = SIMD4<Double>(Double(q.x), Double(q.y), Double(q.z), Double(q.w))
            return simd_length(v) > 0 ? simd_normalize(simd_quatd(vector: v)) : simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
        }
        func three(_ v: SIMD4<Float>) -> SIMD3<Double> { SIMD3(Double(v.x), Double(v.y), Double(v.z)) }
        for b in surface.bones ?? [] {
            let base = turned(b.baseTurn), bend = turned(b.bend), pivot = three(b.pivot)
            centers.append(base.act(c) + three(b.baseMove))
            for s in [0.5, 1.0] {
                let part = simd_slerp(simd_quatd(ix: 0, iy: 0, iz: 0, r: 1), bend, s)
                let local = pivot - part.act(pivot) + s * three(b.bendMove)
                centers.append((base * part).act(c) + base.act(local) + three(b.baseMove))
            }
        }
        for carrier in surface.carriers ?? [] { centers.append(turned(carrier.turn).act(c) + three(carrier.move)) }
        if surface.row.press > 0 { r += Double(surface.row.press) * (1 + Double(surface.row.pressShare)) }
        r *= surface.bones == nil ? 1.01 : 1.1
        // Into the world: its centers carried, and its radius by the most the world's place stretches a length.
        func column(_ v: SIMD4<Float>) -> SIMD4<Double> { SIMD4(Double(v.x), Double(v.y), Double(v.z), Double(v.w)) }
        let m = simd_double4x4(columns: (column(world.columns.0), column(world.columns.1), column(world.columns.2), column(world.columns.3)))
        let stretch = sqrt(max(simd_length_squared(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z)),
                               simd_length_squared(SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z)),
                               simd_length_squared(SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))) * 3)
        var lo3 = SIMD3<Double>(repeating: .infinity), hi3 = SIMD3<Double>(repeating: -.infinity)
        for p in centers {
            let w = m * SIMD4(p, 1)
            let q = SIMD3(w.x, w.y, w.z) / (w.w == 0 ? 1 : w.w)
            lo3 = simd_min(lo3, q)
            hi3 = simd_max(hi3, q)
        }
        return ((lo3 + hi3) / 2, simd_length(hi3 - lo3) / 2 + r * stretch)
    }

    /// What the light's picture saw: its view, and each caster's mesh and the rows it was drawn by, its own placing
    /// it in the picture and its bones' and carriers'. Two pictures that see the same draw the same depth, so the
    /// later takes the earlier's (`PaintStore.keptLight`): a caster that stirs changes its rows, and the picture is
    /// drawn again.
    struct Seen: Equatable {
        let view: View
        let meshes: [SurfaceMesh]
        let rows: Data

        init(view: View, casters: [MetalPainter.Draw.Surface]) {
            self.view = view
            meshes = casters.map(\.mesh)
            var bytes = Data()
            func append<T>(_ values: [T]?) {
                // None and nil choose different vertex functions, so the two are told apart.
                var count = values.map { UInt32($0.count) } ?? .max
                withUnsafeBytes(of: &count) { bytes.append(contentsOf: $0) }
                values?.withUnsafeBytes { bytes.append(contentsOf: $0) }
            }
            for c in casters {
                var row = c.row
                withUnsafeBytes(of: &row) { bytes.append(contentsOf: $0) }
                append(c.bones)
                append(c.carriers)
                // Shapes at other amounts are another depth; a surface with none tells its nil apart from none.
                append(c.morph == nil ? nil : c.amounts)
            }
            rows = bytes
        }

        static func == (a: Seen, b: Seen) -> Bool {
            a.view == b.view && a.meshes.count == b.meshes.count && zip(a.meshes, b.meshes).allSatisfy { $0 === $1 } && a.rows == b.rows
        }
    }

    /// What the main pass reads of the light's picture: the picture, the world to it and, where a translucent
    /// surface casts, its veil and its nearest depth.
    struct Picture {
        let texture: MTLTexture
        let view: View
        var veil: (share: MTLTexture, near: MTLTexture)? = nil

        /// The row the lit fragment reads it by.
        var read: PaintLightRead {
            let x = SIMD3(view.toPicture[0][0], view.toPicture[1][0], view.toPicture[2][0])
            return PaintLightRead(toPicture: MetalPainter.float(view.toPicture), side: Float(view.side), texel: Float(1 / simd_length(x)), on: 1,
                                  veiled: veil == nil ? 0 : 1)
        }
    }
}

/// What the lit fragment is told of the light's picture: 80 bytes, the shaders' `LightRead`.
package struct PaintLightRead {
    package var toPicture = matrix_identity_float4x4
    /// Texels a side.
    package var side: Float = 1
    /// The world's length a texel spans.
    package var texel: Float = 1
    /// 0 where there is no picture and nothing is shaded.
    package var on: UInt32 = 0
    /// 1 where a translucent surface casts, and its veil and nearest depth are read.
    package var veiled: UInt32 = 0
}

/// The pipelines and the depth state the light's picture is drawn with: one a vertex function a surface is painted
/// by, each writing depth alone, nearer the light less.
package struct LightCasting {
    let plain: MTLRenderPipelineState
    let bent: MTLRenderPipelineState
    let carried: MTLRenderPipelineState
    let morph: MTLRenderPipelineState
    let morphCarried: MTLRenderPipelineState
    /// The veil's pipelines, a vertex function a surface is painted by, each multiplying what a translucent caster
    /// lets through into the veil.
    let veils: [PaintPicture.SurfaceVertex: MTLRenderPipelineState]
    let depth: MTLDepthStencilState

    /// The pipeline a caster drawn by `kind` takes.
    func pipeline(_ kind: PaintPicture.SurfaceVertex) -> MTLRenderPipelineState {
        switch kind {
        case .plain: plain
        case .bent: bent
        case .carried: carried
        case .morph: morph
        case .morphCarried: morphCarried
        }
    }
    /// A picture of one texel, bound where there is no light's picture so every lit fragment has one to name.
    let blank: MTLTexture
    /// A veil of one texel, bound where nothing translucent casts.
    let blankVeil: MTLTexture

    init(device: MTLDevice, library: MTLLibrary) throws {
        func pipeline(_ vertex: String) throws -> MTLRenderPipelineState {
            guard let v = library.makeFunction(name: vertex), let f = library.makeFunction(name: "surface_light_fragment") else {
                throw LivenError("the GPU painter's shaders have no `\(vertex)` or `surface_light_fragment`")
            }
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = v
            d.fragmentFunction = f
            d.depthAttachmentPixelFormat = .depth32Float
            do {
                return try device.makeRenderPipelineState(descriptor: d)
            } catch {
                throw LivenError("the GPU painter's light pipelines could not be made: \(error.localizedDescription)")
            }
        }
        plain = try pipeline("surface_vertex")
        bent = try pipeline("surface_bent_vertex")
        carried = try pipeline("surface_carried_vertex")
        morph = try pipeline("surface_morph_vertex")
        morphCarried = try pipeline("surface_morph_carried_vertex")
        func veil(_ vertex: String) throws -> MTLRenderPipelineState {
            guard let v = library.makeFunction(name: vertex), let f = library.makeFunction(name: "surface_light_veil_fragment") else {
                throw LivenError("the GPU painter's shaders have no `\(vertex)` or `surface_light_veil_fragment`")
            }
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = v
            d.fragmentFunction = f
            let c = d.colorAttachments[0]!
            c.pixelFormat = .r16Float
            // What is there times what this lets through.
            c.isBlendingEnabled = true
            c.rgbBlendOperation = .add
            c.alphaBlendOperation = .add
            c.sourceRGBBlendFactor = .zero
            c.sourceAlphaBlendFactor = .zero
            c.destinationRGBBlendFactor = .sourceColor
            c.destinationAlphaBlendFactor = .sourceAlpha
            do {
                return try device.makeRenderPipelineState(descriptor: d)
            } catch {
                throw LivenError("the GPU painter's veil pipelines could not be made: \(error.localizedDescription)")
            }
        }
        veils = [.plain: try veil("surface_vertex"), .bent: try veil("surface_bent_vertex"), .carried: try veil("surface_carried_vertex"),
                 .morph: try veil("surface_morph_vertex"), .morphCarried: try veil("surface_morph_carried_vertex")]
        let d = MTLDepthStencilDescriptor()
        d.depthCompareFunction = .less
        d.isDepthWriteEnabled = true
        guard let state = device.makeDepthStencilState(descriptor: d) else { throw LivenError("the GPU painter could not make the light's depth state") }
        depth = state
        let b = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 1, height: 1, mipmapped: false)
        b.usage = [.shaderRead]
        b.storageMode = .private
        guard let one = device.makeTexture(descriptor: b) else { throw LivenError("the GPU painter could not make the light's blank picture") }
        blank = one
        let v = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 1, height: 1, mipmapped: false)
        v.usage = [.shaderRead]
        v.storageMode = .private
        guard let veil = device.makeTexture(descriptor: v) else { throw LivenError("the GPU painter could not make the light's blank veil") }
        blankVeil = veil
    }
}

extension PaintPicture {
    /// Every surface draw of the picture, the body's and its layer pages'.
    var allSurfaces: [MetalPainter.Draw.Surface] {
        (body.draws + layerPages.flatMap(\.draws)).compactMap(\.surface)
    }

    /// The light's picture of the surfaces that cast, drawn into `commands`; nil where the picture holds no lit
    /// surface, no toned one that takes cast shade (`SurfacePaint.shaded`), or nothing casts.
    func paintLight(_ commands: MTLCommandBuffer) throws -> LightShade.Picture? {
        let surfaces = allSurfaces
        guard let lit = surfaces.first(where: { ($0.row.flags & PaintSurfaceRow.lit != 0 || $0.row.shaded != 0) && !$0.depthOnly }) else { return nil }
        // A caster drawn at no opacity lets all the light through, and is no caster.
        let casters = surfaces.compactMap { s in s.depthOnly || s.row.color.w <= 0 ? nil : s.world.map { (s, $0) } }
        let l = lit.row.light
        guard let view = LightShade.View.fitted(light: SIMD3(Double(l.x), Double(l.y), Double(l.z)),
                                                balls: casters.map { LightShade.ball(of: $0.0, world: $0.1) }, side: LightShade.side) else { return nil }
        let all = casters.map { LightShade.casting($0.0, world: $0.1, view: view) }
        let castings = all.filter { !LightShade.veils($0) }, veiling = all.filter(LightShade.veils)
        let seen = LightShade.Seen(view: view, casters: castings + veiling)
        // Nothing it sees has stirred since a picture drew it: that picture's is this one's.
        if let kept = store.keptLight(seen) { return kept }
        let texture = try depthPicture(castings, view: view, in: commands)
        var picture = LightShade.Picture(texture: texture, view: view)
        if !veiling.isEmpty {
            picture.veil = (try veilPicture(veiling, view: view, in: commands), try depthPicture(veiling, view: view, in: commands))
        }
        lightDraws += casters.count
        freshLight = (seen, picture)
        return picture
    }

    /// The depth of `castings` nearest the light, a picture `view` a side, drawn into `commands`.
    private func depthPicture(_ castings: [MetalPainter.Draw.Surface], view: LightShade.View, in commands: MTLCommandBuffer) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: view.side, height: view.side, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard let texture = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make the light's picture") }
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = texture
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 1
        pass.depthAttachment.storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start the light's picture") }
        encoder.setDepthClipMode(.clamp)
        encoder.setDepthStencilState(painter.lightCasting.depth)
        var frame = PaintFrame(size: SIMD2(Float(view.side), Float(view.side)), by: 1)
        encoder.setVertexBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
        for casting in castings {
            try castLight(casting, in: encoder) { painter.lightCasting.pipeline($0) }
        }
        encoder.endEncoding()
        return texture
    }

    /// The share of the light `castings`, each translucent, let through, multiplied together, a picture `view` a
    /// side, drawn into `commands`.
    private func veilPicture(_ castings: [MetalPainter.Draw.Surface], view: LightShade.View, in commands: MTLCommandBuffer) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: view.side, height: view.side, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        guard let texture = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make the light's veil") }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 1, green: 1, blue: 1, alpha: 1)
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start the light's veil") }
        var frame = PaintFrame(size: SIMD2(Float(view.side), Float(view.side)), by: 1)
        encoder.setVertexBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
        for casting in castings {
            try castLight(casting, in: encoder) { painter.lightCasting.veils[$0]! }
        }
        encoder.endEncoding()
        return texture
    }

    /// One caster drawn into the light's picture or its veil by the vertex function it is painted by.
    private func castLight(_ surface: MetalPainter.Draw.Surface, in encoder: MTLRenderCommandEncoder,
                           pipeline: (SurfaceVertex) -> MTLRenderPipelineState) throws {
        let (kind, indices) = try bindSurface(surface, in: encoder)
        encoder.setRenderPipelineState(pipeline(kind))
        var row = surface.row
        encoder.setVertexBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
        encoder.setFragmentBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: surface.mesh.indices.count, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0)
    }
}
