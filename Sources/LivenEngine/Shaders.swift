/// The GPU painter's shaders, in the Metal Shading Language, kept as text because `swift build` compiles no
/// `.metal` file; `MetalPainter` compiles it once a process. `PaintVertex` and `PaintSlot` are the Swift faces of
/// `Vertex` and `Slot`, and the two must be laid out alike.
package enum Shaders {
    package static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // A vertex in its shape's own space, naming its row of the slot table.
    struct Vertex {
        packed_float2 position;
        uint slot;
    };

    // One row of a frame's slot table: 112 bytes.
    struct Slot {
        float2 m0;       // the columns of the affine from the shape's space to the picture's pixels
        float2 m1;
        float2 m2;
        float2 offset;   // added in the picture's pixels after the transform
        float4 color;    // premultiplied, sRGB-encoded; for a gradient or an image, what its texels are multiplied by
                         // and for a tinted image, what its alpha is multiplied by
        float2 g0;       // a linear gradient's ends, a radial one's half box, or an image's origin and size,
        float2 g1;       // in the shape's space; for a layer, what takes a fragment to its texel, and its cell's corner
        uint kind;       // 0 flat, 1 linear gradient, 2 radial gradient, 3 image, 4 tinted image, 5 a layer,
                         // 6 a layer's shadow
        uint ramp;       // a gradient's row of the ramp texture
        uint flags;      // bit 0: hidden; bit 1: inside masks, whose coverage is in the clip texture;
                         // bit 2: a shadow read from a blurred page, which holds coverage alone
        uint pad;
        float4 clip;     // the masks' rect in the picture's pixels: its origin, then its size
        float2 clipAt;   // where that rect's corner is in the clip texture, in texels
        float2 spare;    // for a layer, its cell's far corner, in texels
    };

    struct Frame {
        float2 size;     // the picture's pixels
        uint by;         // the supersample: pixels a side painted for each
        uint pad;
    };

    struct Raster {
        float4 position [[position]];
        float2 at;                    // the vertex in its shape's space
        uint slot [[flat]];
    };

    vertex Raster paint_vertex(uint id [[vertex_id]],
                               const device Vertex *vertices [[buffer(0)]],
                               const device Slot *slots [[buffer(1)]],
                               constant Frame &frame [[buffer(2)]]) {
        Vertex v = vertices[id];
        Slot s = slots[v.slot];
        float2 p = float2(v.position);
        float2 px = s.m0 * p.x + s.m1 * p.y + s.m2 + s.offset;
        Raster out;
        out.position = float4(px.x / frame.size.x * 2.0 - 1.0, 1.0 - px.y / frame.size.y * 2.0, 0.0, 1.0);
        // A hidden slot's triangles collapse to one point outside the clip volume.
        if (s.flags & 1u) { out.position = float4(-2.0, -2.0, 0.0, 1.0); }
        out.at = p;
        out.slot = v.slot;
        return out;
    }

    fragment float4 paint_fragment(Raster in [[stage_in]],
                                   const device Slot *slots [[buffer(1)]],
                                   constant Frame &frame [[buffer(2)]],
                                   texture2d<float> image [[texture(0)]],
                                   texture2d<float> ramps [[texture(1)]],
                                   texture2d<float> clips [[texture(2)]],
                                   sampler samples [[sampler(0)]],
                                   sampler smooth [[sampler(1)]],
                                   sampler detailed [[sampler(2)]]) {
        Slot s = slots[in.slot];
        float4 color = s.color;
        if (s.kind == 3u || s.kind == 4u) {
            // A picture across its rect, or a color wherever the picture has alpha. Drawn at its own size or
            // larger it is read once for each pixel painted, at the pixel's middle, as Core Graphics reads
            // one, so a picture set down texel on pixel is itself. Drawn smaller it is read at each of the
            // pixel's samples, which is more of what the pixel covers; between the two the reads move apart
            // by degrees. The edge of its rect is cut sample by sample either way.
            float by = float(frame.by);
            float2 uv = (in.at - s.g0) / s.g1;
            float2 across = dfdx(uv), down = dfdy(uv);
            float2 texels = float2(image.get_width(), image.get_height());
            float smaller = max(length(across * texels), length(down * texels)) * by;
            float2 px = in.position.xy / by;
            float2 off = (floor(px) + 0.5 - px) * (1.0 - clamp((smaller - 1.0) * 2.0, 0.0, 1.0));
            float det = s.m0.x * s.m1.y - s.m1.x * s.m0.y;
            float2 at = in.at;
            if (det != 0.0) { at += float2(s.m1.y * off.x - s.m1.x * off.y, s.m0.x * off.y - s.m0.y * off.x) / det; }
            float4 texel = image.sample(detailed, (at - s.g0) / s.g1, gradient2d(across, down));
            color = s.kind == 3u ? texel * s.color : s.color * texel.a;
        } else if (s.kind == 1u || s.kind == 2u) {
            // How far along the gradient the fragment is: along the line between a linear one's ends, or out
            // from the origin in units of a radial one's half box. Past either end the end's color carries on.
            float t;
            if (s.kind == 1u) {
                float2 along = s.g1 - s.g0;
                float span = dot(along, along);
                t = span > 0.0 ? dot(in.at - s.g0, along) / span : 1.0;
            } else {
                t = length(in.at / s.g0);
            }
            float row = (float(s.ramp) + 0.5) / float(ramps.get_height());
            color = ramps.sample(smooth, float2(clamp(t, 0.0, 1.0), row)) * s.color;
        }
        else if (s.kind == 5u || s.kind == 6u) {
            // A layer flattened in its cell of a page, set down texel on pixel; or its shadow, the cell's alpha
            // in the shadow's color, read between texels because a shadow's offset need not be whole.
            float2 texel = in.position.xy + s.g0;
            if (texel.x < s.g1.x || texel.y < s.g1.y || texel.x >= s.spare.x || texel.y >= s.spare.y) { discard_fragment(); }
            if (s.kind == 5u) {
                color = image.read(uint2(texel)) * s.color;
            } else {
                // A blurred page is at the picture's own pixels, `by` of the layer's texels a side to each.
                float coarse = (s.flags & 4u) ? float(frame.by) : 1.0;
                float2 at = clamp(texel, s.g1 + 0.5 * coarse, s.spare - 0.5 * coarse) / (float2(image.get_width(), image.get_height()) * coarse);
                float4 cast = image.sample(smooth, at);
                color = s.color * ((s.flags & 4u) ? cast.r : cast.a);
            }
        }
        if (s.flags & 2u) {
            // A mask is applied as Core Graphics applies one: by how much of the whole pixel it covers,
            // whichever part of the pixel the mark covers. The texture holds the pixel's block of samples.
            float by = float(frame.by);
            float2 pixel = floor(in.position.xy / by) - s.clip.xy;
            if (pixel.x < 0.0 || pixel.y < 0.0 || pixel.x >= s.clip.z || pixel.y >= s.clip.w) { discard_fragment(); }
            // Read texel by texel, so a cell gives the same wherever in its page it lies.
            uint2 corner = uint2(pixel * by + s.clipAt);
            float inside = 0.0;
            for (uint j = 0; j < frame.by; j++) {
                for (uint i = 0; i < frame.by; i++) { inside += clips.read(corner + uint2(i, j)).r; }
            }
            color *= inside / (by * by);
        }
        return color;
    }

    struct Whole {
        float4 position [[position]];
    };

    // One triangle over the whole target.
    vertex Whole reduce_vertex(uint id [[vertex_id]]) {
        Whole out;
        out.position = float4(float((id << 1) & 2) * 2.0 - 1.0, float(id & 2) * 2.0 - 1.0, 0.0, 1.0);
        return out;
    }

    struct Reduce {
        uint by;         // the supersample: texels a side to a pixel
    };

    // Each pixel the mean of its block of the supersampled picture.
    fragment float4 reduce_fragment(Whole in [[stage_in]],
                                    texture2d<float> picture [[texture(0)]],
                                    constant Reduce &reduce [[buffer(0)]]) {
        uint2 corner = uint2(in.position.xy) * reduce.by;
        float4 sum = float4(0.0);
        for (uint y = 0; y < reduce.by; y++) {
            for (uint x = 0; x < reduce.by; x++) {
                sum += picture.read(corner + uint2(x, y));
            }
        }
        return sum / float(reduce.by * reduce.by);
    }

    struct Blur {
        float4 rect;     // the cell blurred, in the picture's pixels of its page: its origin, then its size
        float2 size;     // the page, in the picture's pixels
        float2 step;     // one pixel along the pass's direction
        float sigma;     // in pixels
        uint radius;     // how many pixels each way are read
        uint channel;    // what is blurred: 0 the source's alpha, 1 its red
        uint by;         // the source's texels a side to a pixel
    };

    vertex Whole blur_vertex(uint id [[vertex_id]], constant Blur &blur [[buffer(0)]]) {
        float2 corner = float2((id == 1 || id == 3 || id == 4) ? 1.0 : 0.0, (id == 2 || id == 4 || id == 5) ? 1.0 : 0.0);
        float2 at = blur.rect.xy + corner * blur.rect.zw;
        Whole out;
        out.position = float4(at.x / blur.size.x * 2.0 - 1.0, 1.0 - at.y / blur.size.y * 2.0, 0.0, 1.0);
        return out;
    }

    // One direction of a Gaussian over a cell's coverage, at the picture's own pixels: a layer's page is read
    // between its texels, at the middle of each pixel's block of them. Nothing is read from outside the cell,
    // where another layer may stand: there the coverage is none.
    fragment float4 blur_fragment(Whole in [[stage_in]],
                                  texture2d<float> source [[texture(0)]],
                                  sampler smooth [[sampler(0)]],
                                  constant Blur &blur [[buffer(0)]]) {
        float sum = 0.0, weight = 0.0;
        int radius = int(blur.radius);
        float2 low = blur.rect.xy, high = blur.rect.xy + blur.rect.zw;
        for (int i = -radius; i <= radius; i++) {
            float w = exp(-0.5 * float(i * i) / (blur.sigma * blur.sigma));
            weight += w;
            float2 p = in.position.xy + blur.step * float(i);
            if (p.x >= low.x && p.y >= low.y && p.x < high.x && p.y < high.y) {
                if (blur.channel == 0u) {
                    sum += w * source.sample(smooth, p * float(blur.by) / float2(source.get_width(), source.get_height())).a;
                } else {
                    sum += w * source.read(uint2(p)).r;
                }
            }
        }
        return float4(sum / weight);
    }
    """
}

/// A vertex as the shaders read it: 12 bytes.
package struct PaintVertex {
    package var x: Float, y: Float
    package var slot: UInt32
}

/// A row of a frame's slot table as the shaders read it: 112 bytes.
package struct PaintSlot {
    package var m0 = SIMD2<Float>(1, 0), m1 = SIMD2<Float>(0, 1), m2 = SIMD2<Float>(0, 0)
    package var offset = SIMD2<Float>(0, 0)
    package var color = SIMD4<Float>(1, 1, 1, 1)
    package var g0 = SIMD2<Float>(0, 0), g1 = SIMD2<Float>(1, 1)
    package var kind: UInt32 = 0
    package var ramp: UInt32 = 0
    package var flags: UInt32 = 0
    package var pad: UInt32 = 0
    package var clip = SIMD4<Float>(0, 0, 0, 0)
    package var clipAt = SIMD2<Float>(0, 0)
    package var spare = SIMD2<Float>(0, 0)

    package static let flat: UInt32 = 0
    package static let linear: UInt32 = 1
    package static let radial: UInt32 = 2
    package static let image: UInt32 = 3
    package static let tinted: UInt32 = 4
    package static let layer: UInt32 = 5
    package static let shadow: UInt32 = 6

    package static let hidden: UInt32 = 1
    package static let clipped: UInt32 = 2
    package static let blurred: UInt32 = 4
}

/// What the shaders are told of the target they paint into.
package struct PaintFrame {
    package var size: SIMD2<Float>
    package var by: UInt32
    package var pad: UInt32 = 0
}

/// What the blur's shaders are told of one cell and one direction: 48 bytes.
package struct PaintBlur {
    package var rect: SIMD4<Float>
    package var size: SIMD2<Float>
    package var step: SIMD2<Float>
    package var sigma: Float
    package var radius: UInt32
    package var channel: UInt32
    package var by: UInt32
}
