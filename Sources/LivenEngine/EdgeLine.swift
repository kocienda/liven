import Foundation
import Metal

// The edge line's first half: which surface each sample of a picture is. A picture seen through a camera in which a
// surface asks for an edge line (`SurfacePaint.edgeLine`) numbers its surfaces from 1 as it paints them, each row
// carrying its own (`PaintSurfaceRow.number`), keeps its main pass's depth, and after that pass draws every surface
// again by the vertex function it was painted by, writing no depth and only where it stands no nearer than the depth
// kept, into a target of numbers. So a sample holds the number of the surface nearest it there: art writes no depth
// and is never drawn again, so a sample of art holds its host's; and a flat mark in front of a surface wrote its depth,
// so the surface is not the nearest there and the sample holds 0, as the ground does. A picture in which no surface
// asks makes none of it and is painted as it always was.

/// The edge line's measures, settled on the engine's tests by numbers.
package enum EdgeLines {
    /// The most a channel of the picture, 0 to 1 as it is stored, may differ across a boundary that is one tone:
    /// 16 of 255. One tone painted on either side is the same to a few levels, and blended tones beside it a few
    /// more; two tones of one ramp differ by a step, about 30. Settled on the Lincoln ring, where 8 broke the jaw's
    /// line into dashes along the neck's blended tones.
    package static let tolerance: Float = 16 / 255
    /// Texels of the supersampled picture that two neighbors' distances must differ by, read as a length at the
    /// nearer's distance, for one surface to end in front of the other rather than cross it. Two surfaces that cross
    /// differ across a texel only by how differently they slope, which a few texels hold.
    package static let step: Float = 4
    /// The farthest a seed reaches that the spread looks, in texels of the supersampled picture.
    package static let mostReach: UInt32 = 32
    /// The most surfaces a picture numbers, which a seed carries in 16 bits; past them a surface draws no line.
    package static let mostSurfaces = 65535
    /// The texels a side of a tile the seed pass marks where it seeds, so the spread looks only near a seed: as
    /// `edge_tile` in the shaders.
    package static let tile = 16
}

/// One numbered surface as the line's pass reads it, as `EdgeEntry` in the shaders: 32 bytes.
struct PaintEdgeEntry {
    var color: SIMD4<Float>
    var width: Float
    var flags: UInt32
    var group: UInt32
    var pad: UInt32 = 0
}

/// The tiles the line's pass is drawn over, as `EdgeGrid` in the shaders: 32 bytes.
struct PaintEdgeGrid {
    var across: UInt32
    var down: UInt32
    var width: UInt32
    var height: UInt32
    var most: UInt32
    var pad0: UInt32 = 0
    var pad1: UInt32 = 0
    var pad2: UInt32 = 0
}

/// The line's pass's frame, as `EdgeFrame` in the shaders: 32 bytes.
struct PaintEdgeFrame {
    var near: Float
    var far: Float
    var orthographic: UInt32
    var perUnit: Float
    var tolerance: Float
    var step: Float
    var count: UInt32
    var most: UInt32
}

extension MetalPainter {
    /// What draws a picture's surfaces into its numbers, one pipeline for each vertex function a surface is drawn by,
    /// the state that draws each where it stands no nearer than the kept depth, and what reads the numbers back.
    struct Numbering {
        let plain: MTLRenderPipelineState
        let bent: MTLRenderPipelineState
        let carried: MTLRenderPipelineState
        let morph: MTLRenderPipelineState
        let morphCarried: MTLRenderPipelineState
        let state: MTLDepthStencilState
        let read: MTLRenderPipelineState
        /// What finds where a line is, seeding the texels beside each boundary that draws one, a tile at a time.
        let seed: MTLComputePipelineState
        /// What spreads each seed over its reach and paints the line onto the supersampled picture, drawn over the
        /// tiles a seed may reach alone.
        let line: MTLRenderPipelineState
        /// What lists those tiles.
        let tiles: MTLComputePipelineState

        func pipeline(_ kind: PaintPicture.SurfaceVertex) -> MTLRenderPipelineState {
            switch kind {
            case .plain: plain
            case .bent: bent
            case .carried: carried
            case .morph: morph
            case .morphCarried: morphCarried
            }
        }
    }

    /// The numbering's pipelines, made the first time a picture draws an edge line, so a painter that never draws
    /// one compiles none of them.
    func numbering() throws -> Numbering {
        numberingLock.lock()
        defer { numberingLock.unlock() }
        if let made = numberingMade { return made }
        func function(_ name: String) throws -> MTLFunction {
            guard let f = library.makeFunction(name: name) else { throw LivenError("the GPU painter's shaders have no `\(name)`") }
            return f
        }
        let fragment = try function("surface_number_fragment")
        func drawing(_ vertex: String) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = try function(vertex)
            d.fragmentFunction = fragment
            d.rasterSampleCount = samples
            d.colorAttachments[0].pixelFormat = .r32Uint
            d.depthAttachmentPixelFormat = Self.depthStencilFormat
            return try device.makeRenderPipelineState(descriptor: d)
        }
        let reading = MTLRenderPipelineDescriptor()
        reading.vertexFunction = try function("reduce_vertex")
        reading.fragmentFunction = try function(samples > 1 ? "numbers_read_fragment" : "numbers_read_single_fragment")
        reading.colorAttachments[0].pixelFormat = .r32Uint
        let lining = MTLRenderPipelineDescriptor()
        lining.vertexFunction = try function("edge_tile_vertex")
        lining.fragmentFunction = try function(samples > 1 ? "edge_line_fragment" : "edge_line_single_fragment")
        lining.colorAttachments[0].pixelFormat = .rgba8Unorm
        // Over the picture, premultiplied.
        lining.colorAttachments[0].isBlendingEnabled = true
        lining.colorAttachments[0].sourceRGBBlendFactor = .one
        lining.colorAttachments[0].sourceAlphaBlendFactor = .one
        lining.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        lining.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        // Reversed z: the nearer is the greater, so a surface is drawn where it stands at the kept depth or nearer,
        // which is where it is the nearest thing painted.
        let d = MTLDepthStencilDescriptor()
        d.depthCompareFunction = .greaterEqual
        d.isDepthWriteEnabled = false
        guard let state = device.makeDepthStencilState(descriptor: d) else { throw LivenError("the GPU painter could not make its numbering's state") }
        let made: Numbering
        do {
            made = Numbering(plain: try drawing("surface_vertex"), bent: try drawing("surface_bent_vertex"), carried: try drawing("surface_carried_vertex"),
                             morph: try drawing("surface_morph_vertex"), morphCarried: try drawing("surface_morph_carried_vertex"), state: state,
                             read: try device.makeRenderPipelineState(descriptor: reading),
                             seed: try device.makeComputePipelineState(function: try function(samples > 1 ? "edge_seed_kernel" : "edge_seed_single_kernel")),
                             line: try device.makeRenderPipelineState(descriptor: lining),
                             tiles: try device.makeComputePipelineState(function: try function("edge_tiles_kernel")))
        } catch let error as LivenError {
            throw error
        } catch {
            throw LivenError("the GPU painter's numbering could not be made: \(error.localizedDescription)")
        }
        numberingMade = made
        return made
    }

    /// The surface numbers a plan's picture holds, the first sample of each texel of its supersampled target, rows
    /// top first; nil where the picture draws no edge line and so numbers nothing.
    package func numbers(_ plan: FramePlan, store: PaintStore) throws -> (width: Int, height: Int, values: [UInt32])? {
        let picture = try PaintPicture(painter: self, plan: plan, store: store, surface: nil)
        picture.readsNumbers = true
        var timing = PaintTiming.Picture()
        _ = try picture.paint(timing: &timing)
        return picture.numbersRead
    }
}

extension PaintPicture {
    /// Whether the picture draws an edge line: seen through a camera, with a surface that asks for one.
    func asksForLines() -> Bool {
        guard plan.deep else { return false }
        for i in plan.items.indices {
            guard let (_, ops) = resolved(i) else { continue }
            for op in ops {
                if case let .surface(_, paint) = op, paint.edgeLine != nil { return true }
            }
        }
        return false
    }

    /// A surface's number in a picture that draws an edge line, its paint kept beside it, from 1; 0 for one the
    /// picture does not number.
    func number(_ paint: SurfacePaint) -> UInt32 {
        guard drawsLines, paint.numbered, numbered.count < EdgeLines.mostSurfaces else { return 0 }
        numbered.append(paint)
        return UInt32(numbered.count)
    }

    /// The frame a pass of the picture's own is told of: its world, its size, its supersample and its eye.
    func frameRow(w: Int, h: Int) -> PaintFrame {
        var frame = PaintFrame(world: plan.deep ? MetalPainter.float(world.matrix) : PaintFrame.flatWorld, size: SIMD2(Float(w), Float(h)), by: UInt32(by),
                               focal: Float(plan.focal), deep: plan.deep ? 1 : 0)
        frame.eye = Self.eye(of: plan.camera)
        return frame
    }

    /// Every numbered surface the main pass drew, drawn again into the picture's numbers where it stands no nearer
    /// than the depth that pass kept.
    func paintNumbers(_ commands: MTLCommandBuffer, into targets: MetalPainter.Targets) throws {
        guard drawsLines, let depth = keptDepth else { return }
        let numbering = try painter.numbering()
        let numbers = try painter.numbers(of: targets)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = numbers
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        pass.colorAttachments[0].storeAction = .store
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .load
        pass.depthAttachment.storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start its numbering pass") }
        var frame = frameRow(w: width, h: height)
        encoder.setVertexBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
        encoder.setDepthStencilState(numbering.state)
        let bounds = CGRect(x: 0, y: 0, width: width * by, height: height * by)
        for draw in body.draws {
            guard draw.mode == .solid, let surface = draw.surface, surface.row.number != 0 else { continue }
            var scissor = MTLScissorRect(x: 0, y: 0, width: width * by, height: height * by)
            if let rect = draw.scissor {
                let r = rect.applying(CGAffineTransform(scaleX: Double(by), y: Double(by))).integral.intersection(bounds)
                if r.isNull || r.width < 1 || r.height < 1 { continue }
                scissor = MTLScissorRect(x: Int(r.minX), y: Int(r.minY), width: Int(r.width), height: Int(r.height))
            }
            encoder.setScissorRect(scissor)
            let (kind, indices) = try bindSurface(surface, in: encoder)
            encoder.setRenderPipelineState(numbering.pipeline(kind))
            var row = surface.row
            encoder.setVertexBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
            encoder.setFragmentBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
            encoder.drawIndexedPrimitives(type: .triangle, indexCount: surface.mesh.indices.count, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0)
            numberDraws += 1
        }
        encoder.endEncoding()
        if readsNumbers { numbersReading = try readNumbers(commands, from: numbers) }
    }

    /// Each numbered surface as the line's pass reads it: its line's width, color and rule, or no width where it
    /// asks for none, and the use it belongs to.
    func edgeEntries() -> [PaintEdgeEntry] {
        numbered.map { paint in
            guard let line = paint.edgeLine else { return PaintEdgeEntry(color: .zero, width: 0, flags: 0, group: UInt32(truncatingIfNeeded: paint.band)) }
            let color = line.color ?? paint.deeper.last ?? paint.shade ?? paint.color
            return PaintEdgeEntry(color: MetalPainter.flat(color, opacity: 1), width: Float(line.width), flags: (line.always ? 1 : 0) | (line.outline ? 2 : 0),
                                  group: UInt32(truncatingIfNeeded: paint.band))
        }
    }

    /// The line, found in the numbers and the kept depth and painted onto the supersampled picture before it is
    /// reduced: a pass that seeds each texel beside a boundary that draws one with the reach of its line, and a pass
    /// that spreads every seed over its reach. The seed pass marks each tile it seeds in, and the spread is drawn
    /// only over the tiles within the widest reach of a marked one, which a small pass lists, so a picture pays for
    /// its line where the line is and nowhere else.
    func paintLines(_ commands: MTLCommandBuffer, into targets: MetalPainter.Targets) throws {
        guard drawsLines, let depth = keptDepth, let camera = plan.camera, !numbered.isEmpty else { return }
        let numbering = try painter.numbering()
        let numbers = try painter.numbers(of: targets)
        let seeds = try painter.edgeSeeds(of: targets)
        var entries = edgeEntries()
        var orthographic: UInt32 = 0
        if case .orthographic = camera.lens { orthographic = 1 }
        var frame = PaintEdgeFrame(near: Float(camera.near), far: Float(camera.far), orthographic: orthographic, perUnit: Float(plan.focal * Double(by)),
                                   tolerance: EdgeLines.tolerance, step: EdgeLines.step, count: UInt32(entries.count), most: EdgeLines.mostReach)
        let across = (width * by + EdgeLines.tile - 1) / EdgeLines.tile, down = (height * by + EdgeLines.tile - 1) / EdgeLines.tile
        var grid = PaintEdgeGrid(across: UInt32(across), down: UInt32(down), width: UInt32(width * by), height: UInt32(height * by), most: EdgeLines.mostReach)
        // An indirect draw's arguments: two triangles, an instance a listed tile.
        var args: [UInt32] = [6, 0, 0, 0]
        guard let reach = device.makeBuffer(length: MemoryLayout<UInt32>.stride, options: .storageModeShared),
              let marked = device.makeBuffer(length: MemoryLayout<UInt32>.stride * across * down, options: .storageModeShared),
              let list = device.makeBuffer(length: MemoryLayout<UInt32>.stride * across * down, options: .storageModePrivate),
              let drawing = device.makeBuffer(bytes: &args, length: MemoryLayout<UInt32>.stride * args.count, options: .storageModeShared),
              let table = device.makeBuffer(bytes: &entries, length: MemoryLayout<PaintEdgeEntry>.stride * entries.count, options: .storageModeShared) else {
            throw LivenError("the GPU painter could not make its edge line's tables")
        }
        reach.contents().storeBytes(of: UInt32(0), as: UInt32.self)
        memset(marked.contents(), 0, marked.length)
        func pass(_ target: MTLTexture, _ state: MTLRenderPipelineState, _ third: MTLTexture, _ load: MTLLoadAction) throws -> MTLRenderCommandEncoder {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = load
            pass.colorAttachments[0].storeAction = .store
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start its edge line's pass") }
            encoder.setRenderPipelineState(state)
            encoder.setFragmentTexture(numbers, index: 0)
            encoder.setFragmentTexture(depth, index: 1)
            encoder.setFragmentTexture(third, index: 2)
            encoder.setFragmentBuffer(table, offset: 0, index: 0)
            encoder.setFragmentBytes(&frame, length: MemoryLayout<PaintEdgeFrame>.stride, index: 1)
            encoder.setFragmentBuffer(reach, offset: 0, index: 2)
            encoder.setFragmentBuffer(marked, offset: 0, index: 3)
            return encoder
        }
        // The seeds, a threadgroup a tile, and then the tiles within reach of a seed listed, in one serial encoder.
        guard let finding = commands.makeComputeCommandEncoder() else { throw LivenError("the GPU painter could not find its edge line") }
        finding.setComputePipelineState(numbering.seed)
        finding.setTexture(numbers, index: 0)
        finding.setTexture(depth, index: 1)
        finding.setTexture(targets.resolved, index: 2)
        finding.setTexture(seeds, index: 3)
        finding.setBuffer(table, offset: 0, index: 0)
        finding.setBytes(&frame, length: MemoryLayout<PaintEdgeFrame>.stride, index: 1)
        finding.setBuffer(reach, offset: 0, index: 2)
        finding.setBuffer(marked, offset: 0, index: 3)
        finding.dispatchThreadgroups(MTLSize(width: across, height: down, depth: 1), threadsPerThreadgroup: MTLSize(width: EdgeLines.tile, height: EdgeLines.tile, depth: 1))
        finding.setComputePipelineState(numbering.tiles)
        finding.setBuffer(marked, offset: 0, index: 0)
        finding.setBuffer(reach, offset: 0, index: 1)
        finding.setBuffer(drawing, offset: 0, index: 2)
        finding.setBuffer(list, offset: 0, index: 3)
        finding.setBytes(&grid, length: MemoryLayout<PaintEdgeGrid>.stride, index: 4)
        let group = min(numbering.tiles.maxTotalThreadsPerThreadgroup, 256)
        finding.dispatchThreadgroups(MTLSize(width: (across * down + group - 1) / group, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: group, height: 1, depth: 1))
        finding.endEncoding()
        let lining = try pass(targets.resolved, numbering.line, seeds, .load)
        lining.setVertexBuffer(list, offset: 0, index: 0)
        lining.setVertexBytes(&grid, length: MemoryLayout<PaintEdgeGrid>.stride, index: 1)
        lining.drawPrimitives(type: .triangle, indirectBuffer: drawing, indirectBufferOffset: 0)
        lining.endEncoding()
    }

    /// The numbers' first samples copied into a texture the CPU reads once the picture is done.
    func readNumbers(_ commands: MTLCommandBuffer, from numbers: MTLTexture) throws -> MTLTexture {
        let w = width * by, h = height * by
        let read = try painter.texture(.r32Uint, w, h, usage: .renderTarget, storage: device.hasUnifiedMemory ? .shared : .managed)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = read
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not read its numbers") }
        encoder.setRenderPipelineState(try painter.numbering().read)
        encoder.setFragmentTexture(numbers, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if read.storageMode == .managed, let blit = commands.makeBlitCommandEncoder() {
            blit.synchronize(resource: read)
            blit.endEncoding()
        }
        return read
    }

    /// What the numbers read back hold, once the picture is done.
    func takeNumbers() {
        guard let read = numbersReading else { return }
        let w = width * by, h = height * by
        var values = [UInt32](repeating: 0, count: w * h)
        values.withUnsafeMutableBytes { bytes in
            read.getBytes(bytes.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        numbersRead = (w, h, values)
    }
}
