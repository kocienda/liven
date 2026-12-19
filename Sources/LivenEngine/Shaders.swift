import CoreGraphics
import simd

/// The GPU painter's shaders, in the Metal Shading Language, kept as text because `swift build` compiles no
/// `.metal` file; `MetalPainter` compiles it once a process. `PaintVertex` and `PaintSlot` are the Swift faces of
/// `Vertex` and `Slot`, as `PaintFrame` and `PaintLine` are of `Frame` and `Line`, and each pair must be laid out
/// alike.
package enum Shaders {
    package static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // A vertex in its shape's own space, naming its row of the slot table.
    struct Vertex {
        packed_float2 position;
        uint slot;
    };

    // One row of a frame's slot table: 160 bytes.
    struct Slot {
        float4x4 place;  // flat: the shape's space to the picture's pixels; under a camera: the shape's space to the
                         // plan's; for a row already in the picture's pixels (`screen`): pixels to pixels, z the depth
        float4 color;    // premultiplied, sRGB-encoded; for a gradient or an image, what its texels are multiplied by
                         // and for a tinted image, what its alpha is multiplied by
        float4 clip;     // the masks' rect in the picture's pixels: its origin, then its size
        float2 offset;   // added in the picture's pixels after the transform
        float2 g0;       // a linear gradient's ends, a radial one's half box, or an image's origin and size,
        float2 g1;       // in the shape's space; for a layer, what takes a fragment to its texel, and its cell's corner
        float2 clipAt;   // where that rect's corner is in the clip texture, in texels
        float2 spare;    // for a layer, its cell's far corner, in texels
        uint kind;       // 0 flat, 1 linear gradient, 2 radial gradient, 3 image, 4 tinted image, 5 a layer,
                         // 6 a layer's shadow
        uint ramp;       // a gradient's row of the ramp texture; for a soft shadow, with `pad`, the bits of the floats
                         // that take its texel to its layer's: the cast's offset in texels
        uint flags;      // bit 0: hidden; bit 1: inside masks, whose coverage is in the clip texture;
                         // bit 2: a shadow read from a blurred page, which holds coverage alone; bit 3: a line
                         // widened on screen; bit 4: already in the picture's pixels; bit 5: a mark's hard shadow
        int lineDelta;   // a line vertex's `Line` is lines[vertex_id + lineDelta]
        float lineScale; // units of the plan's space per line unit
        uint pad;
    };

    // What a pass is told of the picture and its target: 112 bytes.
    struct Frame {
        float4x4 world;  // the plan's space to the picture's pixels, homogeneous; flat, it keeps x, y and w
        float2 size;     // the target's pixels
        uint by;         // the supersample: pixels a side painted for each
        float focal;     // pixels per unit of the plan's space at w = 1; 1 in a flat picture
        uint deep;       // 0 flat, 1 seen through a camera
        uint pad0, pad1, pad2;
        float4 eye;      // in the world: the eye's point with w 1 under a perspective lens, else the way toward the
                         // viewer with w 0, as under the flat lens
    };

    // A vertex of a line widened on screen: where on its middle line it is cut from, and how far off it.
    struct Line {
        packed_float2 middle;  // the nearest point of the middle line, in the shape's space
        packed_float2 along;   // the middle line's direction there, unit, in the shape's space
        packed_float2 offset;  // across, then along, in line units
    };

    struct Raster {
        float4 position [[position]];
        float2 at;                    // the vertex in its shape's space
        uint slot [[flat]];
    };

    vertex Raster paint_vertex(uint id [[vertex_id]],
                               const device Vertex *vertices [[buffer(0)]],
                               const device Slot *slots [[buffer(1)]],
                               constant Frame &frame [[buffer(2)]],
                               const device Line *lines [[buffer(3)]]) {
        Vertex v = vertices[id];
        Slot s = slots[v.slot];
        float2 p = float2(v.position);
        Raster out;
        if (frame.deep != 0u && (s.flags & 8u) && !(s.flags & 16u)) {
            // A line widened on the picture: its middle point projected, and the vertex's offset from it laid
            // out along the middle line's direction on the picture and across it, a line unit `k` pixels there.
            Line l = lines[int(id) + s.lineDelta];
            float4x4 m = frame.world * s.place;
            float4 hc = m * float4(float2(l.middle), 0.0, 1.0);
            float4 hd = m * float4(float2(l.along), 0.0, 0.0);
            float2 t = hd.xy * hc.w - hc.xy * hd.w;
            t = length(t) > 1e-12 ? normalize(t) : float2(1.0, 0.0);
            // Which way across is: the shape's plane may be seen from behind, which turns it over. The determinant
            // goes with w, so a vertex behind the eye, w below 0, has its sign turned back, keeping one side for the
            // whole line where it crosses the eye's plane; `t` is the same along a line either side of it.
            float2 jx = m[0].xy * hc.w - hc.xy * m[0].w, jy = m[1].xy * hc.w - hc.xy * m[1].w;
            float side = ((jx.x * jy.y - jx.y * jy.x) * hc.w) < 0.0 ? -1.0 : 1.0;
            float2 n = side * float2(-t.y, t.x);
            float k = s.lineScale * frame.focal / hc.w;
            float2 off = float2(l.offset);
            float2 px = hc.xy / hc.w + (off.x * n + off.y * t) * k + s.offset;
            out.position = float4((px.x / frame.size.x * 2.0 - 1.0) * hc.w, (1.0 - px.y / frame.size.y * 2.0) * hc.w, hc.z, hc.w);
        } else if ((s.flags & 16u) || frame.deep != 0u) {
            // Already in the picture's pixels, at a depth of its own; or, under a camera, the shape's space to the
            // plan's by the row and the plan's to the picture's pixels by the frame. The offset is added in pixels
            // after the division, then the whole multiplied by w again, so what is drawn between the vertices is
            // read in perspective.
            float4 h = (s.flags & 16u) ? s.place * float4(p, 0.0, 1.0) : frame.world * (s.place * float4(p, 0.0, 1.0));
            float2 px = h.xy / h.w + s.offset;
            out.position = float4((px.x / frame.size.x * 2.0 - 1.0) * h.w, (1.0 - px.y / frame.size.y * 2.0) * h.w, h.z, h.w);
        } else {
            // A flat picture's row takes the shape's space straight to the picture's pixels.
            float2 px = s.place[0].xy * p.x + s.place[1].xy * p.y + s.place[3].xy + s.offset;
            out.position = float4(px.x / frame.size.x * 2.0 - 1.0, 1.0 - px.y / frame.size.y * 2.0, 0.5, 1.0);
        }
        // A hidden slot's triangles collapse to one point outside the clip volume.
        if (s.flags & 1u) { out.position = float4(-2.0, -2.0, 0.0, 1.0); }
        out.at = p;
        out.slot = v.slot;
        return out;
    }

    // The color a fragment of a mark is painted in.
    static float4 shade(Raster in, Slot s, constant Frame &frame, texture2d<float> image, texture2d<float> ramps,
                        texture2d<float> clips, sampler smooth, sampler detailed) {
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
            float2 at = in.at;
            if (frame.deep == 0u || (s.flags & 16u)) {
                float2 m0 = s.place[0].xy, m1 = s.place[1].xy;
                float det = m0.x * m1.y - m1.x * m0.y;
                if (det != 0.0) { at += float2(m1.y * off.x - m1.x * off.y, m0.x * off.y - m0.y * off.x) / det; }
            } else {
                // Under a camera the shape's space moves across the screen as its derivatives say, a sample at a time.
                at += (dfdx(in.at) * off.x + dfdy(in.at) * off.y) * by;
            }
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
        float4 color = shade(in, s, frame, image, ramps, clips, smooth, detailed);
        // A picture's, a layer's or a layer's shadow's clear texel paints nothing, so it neither clears nor sets the
        // stencil's shadow bit: what is under it keeps the shadow it has. (A mask's slot is clear and must count.)
        if (s.kind >= 3u && s.kind <= 6u && color.a <= 0.0) { discard_fragment(); }
        return color;
    }

    // What a fragment of the main pass writes in a picture that holds a soft shadow: its color, and into the
    // shadows' amount what it takes away from it (the shaded pipeline's blend scales the amount by one less its
    // alpha) or, for a shadow, the shadow itself (taken as the larger).
    struct Shaded {
        float4 color [[color(0)]];
        float4 amount [[color(1)]];
    };

    fragment Shaded paint_shaded_fragment(Raster in [[stage_in]],
                                          const device Slot *slots [[buffer(1)]],
                                          constant Frame &frame [[buffer(2)]],
                                          texture2d<float> image [[texture(0)]],
                                          texture2d<float> ramps [[texture(1)]],
                                          texture2d<float> clips [[texture(2)]],
                                          sampler samples [[sampler(0)]],
                                          sampler smooth [[sampler(1)]],
                                          sampler detailed [[sampler(2)]]) {
        Slot s = slots[in.slot];
        float4 color = shade(in, s, frame, image, ramps, clips, smooth, detailed);
        if (s.kind >= 3u && s.kind <= 6u && color.a <= 0.0) { discard_fragment(); }
        Shaded out;
        out.color = color;
        out.amount = float4(0.0, 0.0, 0.0, color.a);
        return out;
    }

    // A shadow, soft or hard, in a picture that holds a soft one: its premultiplied color taken into the amount. A
    // soft shadow under its own layer is painted into the picture instead, as it always was, so a half-clear layer
    // shows its own shadow through it and is not darkened by it: the amount is laid over everything left in it.
    fragment Shaded paint_soft_fragment(Raster in [[stage_in]],
                                        const device Slot *slots [[buffer(1)]],
                                        constant Frame &frame [[buffer(2)]],
                                        texture2d<float> image [[texture(0)]],
                                        texture2d<float> ramps [[texture(1)]],
                                        texture2d<float> clips [[texture(2)]],
                                        texture2d<float> layer [[texture(3)]],
                                        sampler samples [[sampler(0)]],
                                        sampler smooth [[sampler(1)]],
                                        sampler detailed [[sampler(2)]]) {
        Slot s = slots[in.slot];
        float4 color = shade(in, s, frame, image, ramps, clips, smooth, detailed);
        if (color.a <= 0.0) { discard_fragment(); }
        float under = 0.0;
        if (s.kind == 6u && (s.flags & 4u)) {
            float2 texel = in.position.xy + s.g0 + float2(as_type<float>(s.ramp), as_type<float>(s.pad));
            if (texel.x >= s.g1.x && texel.y >= s.g1.y && texel.x < s.spare.x && texel.y < s.spare.y && layer.read(uint2(texel)).a > 0.0) { under = 1.0; }
        }
        Shaded out;
        out.color = color * under;
        out.amount = color * (1.0 - under);
        return out;
    }

    // A group's marks again, after the group is painted, writing their depth and no color: only where a fragment
    // is opaque. A layer writes it where its texel is opaque at an opacity of 1; a layer's shadow, a mark's shadow
    // and anything faded below 1 leave the depth as it stood.
    fragment float4 paint_depth_fragment(Raster in [[stage_in]],
                                         const device Slot *slots [[buffer(1)]],
                                         constant Frame &frame [[buffer(2)]],
                                         texture2d<float> image [[texture(0)]],
                                         texture2d<float> ramps [[texture(1)]],
                                         texture2d<float> clips [[texture(2)]],
                                         sampler samples [[sampler(0)]],
                                         sampler smooth [[sampler(1)]],
                                         sampler detailed [[sampler(2)]]) {
        Slot s = slots[in.slot];
        if (s.kind == 6u || (s.flags & 32u)) { discard_fragment(); }
        float4 color = shade(in, s, frame, image, ramps, clips, smooth, detailed);
        if (color.a < 0.999) { discard_fragment(); }
        return color;
    }

    // A vertex of a surface in depth, in the surface's own space, with its address on its loft: 52 bytes.
    struct SurfaceVertex {
        packed_float3 position;
        packed_float3 normal;
        packed_float2 address;  // along, a share, and around, in degrees; zeros off a loft
        float sunk;             // how far under its loft's ringed surface it stands, in the loft's hollows; 0 off one
        float open;             // its share of the hemisphere its use's surfaces leave open; 1 where none was cast
        packed_float2 lay;      // where it lies on the surface at rest, two lengths in px of the surface's own space;
                                // zeros where the surface has none, a cage's
        float bend;             // the surface's signed mean curvature there at rest, 1 over px; positive where convex
    };

    // How one surface is painted in one picture: 1024 bytes.
    struct SurfaceRow {
        float4x4 place;    // under a camera: the surface's space to the picture's pixels, homogeneous; flat: to the
                           // picture's pixels with z kept as the frame's
        float4x4 normals;  // the surface's space to the world for a normal: the inverse transpose of its turn
        float4 light;      // the unit way toward the light in the world
        float4 color;      // premultiplied, sRGB-encoded, the item's opacity folded in
        float4 shade;      // the same, painted where the surface faces from the light
        float threshold;   // the color where the normal's dot with the light is past it, else the shade
        float depthScale;  // flat: depth = depthOffset + depthScale * z, the band of surfaces it settles among
        float depthOffset;
        uint flags;        // bit 0: toned; bit 1: flat; bit 2: art laid on another surface; bit 3: smooth; bit 4:
                           // inside masks, whose coverage is in the clip texture; bit 5: the lit finish
        float4 deeper[10]; // the tones past the shade, as the color is
        float4 shine;      // the cap's color, as the color is
        float4 pattern[12]; // the pattern's color and its deeper tones, as the color is
        uint tones;        // the tones painted, 2 to 12
        float shineEdge;   // the cap is painted where the normal's dot with the light is past it; past 1, none
        uint patternKind;  // 0: none; 1: stripes along the axis; 2: bands round it; 3: checks
        float patternCount;
        float patternTurn; // degrees the pattern slides round
        float press;       // how far the surface gives against its floor, in the floor's units of height; 0 presses none
        float pressBand;   // how high over the floor it bulges, in those units
        float pressShare;  // the share of the press it bulges by at the floor
        float4 clip;       // inside masks: their rect in the picture's pixels, its origin, then its size
        float2 clipAt;     // where that rect's corner is in the clip texture, in texels
        uint inside;       // the color its back faces are painted, seen through a hole in it: premultiplied, sRGB-encoded,
                           // a byte a channel with red lowest; 0 paints them as its front is
        uint hollow;       // 0: no hollow is toned; else every tone the row holds, `tones` the light steps through and
                           // the rest stepped on into by a sample's `sunk`
        float4 cut;        // a plane in the surface's own space, after its bones: a sample where xyz · position + w
                           // is above 0 is not drawn; zeros cut nothing
        float4 floor;      // the floor it is pressed on, in the surface's own space, after its bones: xyz · position
                           // + w is a point's height over it
        float4 sky;        // lit: the sky that fills its side from the light, sRGB-encoded, and in w how much of it does
        float4 scatter;    // lit: the tint its terminator is widened toward, sRGB-encoded, and in w how much
        float4 highlight;  // lit: its highlight's size, 0 to 1, its strength, in z how far the open share darkens, and in w how
                           // wide the edge of a shade another surface casts on it is, the world's length
        float4x4 world;    // lit: the surface's space to the world for a point, after its bones
        uint fills;        // lit: how many fill lights the draw's fill buffer holds for it; 0 for none
        uint panels;       // lit: how many panels of the surround the draw's buffer holds after its pattern's numbers,
                           // two fill lights' places each; 0 for none
        float tone;        // lit: its tone curve's shoulder, 0 to 1, laid on once as it is encoded; 0 lays none
        uint toneStart;    // toned: how many steps down its ramp every sample starts, held to the last the light steps
        float4 variation;  // lit: its mottle's amount and one over its size, then its grain's amount and one over its
                           // length, read in the surface's own space at rest; zeros vary nothing
        float4 grainWay;   // lit: the way its grain runs in the surface's own space at rest; w 0 gives it no way
        uint seed;         // lit: the noise's seed, the shape's own
        float wet;         // lit: the strength of its tight second highlight, 0 to 1; 0 adds none
        uint number;       // in a picture that draws an edge line, its surface's number, from 1; else 0
        uint shaded;       // toned: how many steps deeper a sample is painted where another surface shades it from the light; 0 none
        float4 sheen;      // lit: its grazing sheen's tint, sRGB-encoded, and in w how much; 0 adds none
        float4x4 restToMember; // lit: the surface's own space at rest to its member's, the rest skeleton's place of its
                           // part with every turn none and a slab's place in it; identity where it stands in none
        uint patternLit;   // lit: its pattern's kind, 0 for none, 1 rings, 2 veins, 3 weave, 4 cells (`PatternPaint`)
        uint patternPlace; // lit: 0 in space, read in its member's space at rest; 1 on the surface, by its `lay`
        uint patternSeed;  // lit: the pattern's seed
        uint patternWords; // lit: how many of the pattern's numbers, float4s, the draw's buffer holds after its fills
        float4 patternWeights; // lit: how much of the pattern's color is laid on, how far its slope tilts the light and
                           // how far it moves the highlight
        float4 patternLay; // lit: on the surface, `lay` to the pattern's units, its turn's cosine and sine over its scale
        float4 polish;     // lit: its anisotropy, its coat's strength and size, and its highlight's Fresnel, 0 to 1
        float4 mirror;     // lit: in x how much of the sky above and the ground below it reflects, 0 to 1; in y the angle
                           // the light's source subtends, radians, 0 a point
        float4 wear;       // lit: in x how worn it is where it stands proud and how much grime its hollows hold, 0 to 1;
                           // in y 1 where `wearColor` is the worn tone, 0 where it is its own color lifted
        float4 wearColor;  // lit: the tone a worn place eases toward, sRGB-encoded
    };

    // A fill light beside the main one, as the lit finish reads it: the unit way toward it in the world and in w how
    // strong it is, and its color, sRGB-encoded.
    struct FillLight {
        float4 toward;
        float4 color;
    };

    struct SurfaceRaster {
        float4 position [[position, invariant]];
        float3 normal;     // in the world
        float3 world;      // where the sample stands in the world; read by the lit finish alone
        float3 rest;       // where the sample stands in the surface's own space before its bones, its shapes and its
                           // press, so what is read there sticks to the surface; read by the lit finish alone
        float2 address;
        float2 lay;        // where the sample lies on the surface at rest, in px; read by the lit finish alone
        float bend;        // the surface's signed mean curvature there at rest, 1 over px; read by the lit finish alone
        float sunk;        // how far under its ringed surface the sample stands, in hollows; 0 where the row tones none
        float open;        // its share of the hemisphere left open, blended between its vertices; 1 where none was cast
        float past;        // how far past the row's cut the sample stands; above 0 it is not drawn
        float turned [[flat]]; // above 0 where the row's place keeps the surface's hand, below where it mirrors it
    };

    // A vertex's place in the picture, its normal in the world and its address, from where it stands in the
    // surface's own space, and where it stood there at rest, before its bones, its shapes and its press.
    SurfaceRaster surface_raster(float3 rest, float3 position, float3 normal, float2 address, float sunk, float open, float2 lay, float bend, constant SurfaceRow &row, constant Frame &frame);

    vertex SurfaceRaster surface_vertex(uint id [[vertex_id]],
                                        const device SurfaceVertex *vertices [[buffer(0)]],
                                        constant SurfaceRow &row [[buffer(1)]],
                                        constant Frame &frame [[buffer(2)]]) {
        SurfaceVertex v = vertices[id];
        return surface_raster(float3(v.position), float3(v.position), float3(v.normal), float2(v.address), v.sunk, v.open, float2(v.lay), v.bend, row, frame);
    }

    // One joint of a bent surface (`SurfaceBones`): 96 bytes.
    struct SurfaceBone {
        float4 baseTurn;   // the place of the stretch before the joint, a quaternion, xyz then w
        float4 baseMove;
        float4 bend;       // the joint's whole turn relative to that stretch, a quaternion
        float4 bendMove;   // what the stretch after moves past turning about the joint, relative to it
        float4 pivot;      // the joint at rest
        float4 span;       // where its blend starts, where the joint stands and where the blend ends, as shares
    };

    float3 bone_turned(float4 q, float3 v) {
        float3 t = 2.0 * cross(q.xyz, v);
        return v + q.w * t + cross(q.xyz, t);
    }

    float4 bone_times(float4 a, float4 b) {
        return float4(a.w * b.xyz + b.w * a.xyz + cross(a.xyz, b.xyz), a.w * b.w - dot(a.xyz, b.xyz));
    }

    // The place of the axis at a share `u` of it, as `SurfaceBones.place(at:)` works it: a turn `q` and a move `m`,
    // rest where there is no joint.
    void bone_place(float u, constant SurfaceBone *bones, uint count, thread float4 &q, thread float3 &m) {
        if (count == 0) {
            q = float4(0.0, 0.0, 0.0, 1.0);
            m = float3(0.0);
            return;
        }
        int k = -1;
        for (uint i = 0; i < count; i++) { if (u >= bones[i].span.x) { k = int(i); } }
        if (k < 0) {
            q = bones[0].baseTurn;
            m = bones[0].baseMove.xyz;
        } else {
            SurfaceBone b = bones[k];
            float lo = b.span.x, at = b.span.y, hi = b.span.z;
            float c = u < at ? (at > lo ? 0.5 * (u - lo) / (at - lo) : 0.0) : (hi > at ? 0.5 + 0.5 * (u - at) / (hi - at) : 1.0);
            c = clamp(c, 0.0, 1.0);
            float s = c * c * (3.0 - 2.0 * c);
            // The share of the joint's turn, by the shortest way.
            float l = length(b.bend.xyz);
            float4 part = float4(0.0, 0.0, 0.0, 1.0);
            if (l > 1e-7) {
                float a = atan2(l, b.bend.w) * s;
                part = float4(b.bend.xyz / l * sin(a), cos(a));
            }
            float3 local = b.pivot.xyz - bone_turned(part, b.pivot.xyz) + s * b.bendMove.xyz;
            q = bone_times(b.baseTurn, part);
            m = bone_turned(b.baseTurn, local) + b.baseMove.xyz;
        }
    }

    // A surface bent by its bones: each vertex carried by its `along` as `SurfaceBones.place(at:)` carries it, its
    // normal turned with it, before its row places it.
    vertex SurfaceRaster surface_bent_vertex(uint id [[vertex_id]],
                                             const device SurfaceVertex *vertices [[buffer(0)]],
                                             constant SurfaceRow &row [[buffer(1)]],
                                             constant Frame &frame [[buffer(2)]],
                                             constant SurfaceBone *bones [[buffer(3)]],
                                             constant uint &count [[buffer(4)]]) {
        SurfaceVertex v = vertices[id];
        float4 q;
        float3 m;
        bone_place(v.address[0], bones, count, q, m);
        float3 p = bone_turned(q, float3(v.position)) + m;
        return surface_raster(float3(v.position), p, bone_turned(q, float3(v.normal)), float2(v.address), v.sunk, v.open, float2(v.lay), v.bend, row, frame);
    }

    // One carrier of a surface's regions (`SurfaceBones.carriers`): its place from rest, a quaternion and a move.
    struct SurfaceCarrier {
        float4 turn;
        float4 move;
    };

    // A vertex's shares of up to four carriers (`CarriedShare`): 20 bytes.
    struct CarriedShare {
        packed_float4 share;
        uchar4 index;
    };

    // A surface whose regions ride carriers: each vertex the blend of its axis place and its carriers' places by
    // its shares, as `SurfaceBones.carried` works it, its normal blended alike, before its row places it.
    vertex SurfaceRaster surface_carried_vertex(uint id [[vertex_id]],
                                                const device SurfaceVertex *vertices [[buffer(0)]],
                                                constant SurfaceRow &row [[buffer(1)]],
                                                constant Frame &frame [[buffer(2)]],
                                                constant SurfaceBone *bones [[buffer(3)]],
                                                constant uint &count [[buffer(4)]],
                                                const device CarriedShare *shares [[buffer(5)]],
                                                constant SurfaceCarrier *carriers [[buffer(6)]]) {
        SurfaceVertex v = vertices[id];
        float4 q;
        float3 m;
        bone_place(v.address[0], bones, count, q, m);
        float3 p0 = float3(v.position);
        float3 n0 = float3(v.normal);
        float3 pa = bone_turned(q, p0) + m;
        float3 na = bone_turned(q, n0);
        CarriedShare c = shares[id];
        float4 w = float4(c.share);
        float total = 0.0;
        float3 pc = float3(0.0);
        float3 nc = float3(0.0);
        for (uint k = 0; k < 4; k++) {
            if (w[k] > 0.0) {
                SurfaceCarrier r = carriers[c.index[k]];
                total += w[k];
                pc += w[k] * (bone_turned(r.turn, p0) + r.move.xyz);
                nc += w[k] * bone_turned(r.turn, n0);
            }
        }
        float3 p = (1.0 - total) * pa + pc;
        float3 n = (1.0 - total) * na + nc;
        float l = length(n);
        if (l > 1e-12) { n = n / l; }
        return surface_raster(float3(v.position), p, n, float2(v.address), v.sunk, v.open, float2(v.lay), v.bend, row, frame);
    }

    // A vertex's rest frame in a surface's baked shapes (`SurfaceMorph`): its two tangents, or for a fan vertex its
    // unnormalized fan sum and zero, and whether its normal is that sum. 28 bytes.
    struct MorphRest {
        packed_float3 a;
        packed_float3 b;
        uint fan;
    };

    // A vertex's change for one unit of one shape: its place and the two vectors its normal is made from. 36 bytes.
    struct MorphDelta {
        packed_float3 dp;
        packed_float3 da;
        packed_float3 db;
    };

    // A vertex of a surface with its shapes added by their amounts, in the surface's own space: its place, and its
    // normal crossed from the blended tangents or, for a fan vertex, the blended fan sum, a zero normal kept zero, and
    // where `counts.z` says it has them pulled toward the surfaces its cage is joined to by its pull, worked at rest
    // (`SurfaceMorph.pulled`).
    void morph_vertex(uint id, float3 position, const device MorphRest *rest, const device MorphDelta *deltas,
                      constant float *amounts, uint4 counts, const device packed_float3 *pulls,
                      thread float3 &p, thread float3 &n) {
        MorphRest r = rest[id];
        p = position;
        float3 a = float3(r.a);
        float3 b = float3(r.b);
        for (uint s = 0; s < counts.x; s++) {
            float k = amounts[s];
            if (k != 0.0) {
                MorphDelta d = deltas[s * counts.y + id];
                p += k * float3(d.dp);
                a += k * float3(d.da);
                b += k * float3(d.db);
            }
        }
        n = r.fan != 0 ? a : cross(a, b);
        float l = length(n);
        if (l > 1e-12) { n = n / l; }
        if (counts.z != 0) {
            float3 pull = float3(pulls[id]);
            float w = length(pull);
            if (w > 0.0) {
                float3 blended = (1.0 - w) * n + pull;
                float lb = length(blended);
                n = lb > 1e-12 ? blended / lb : pull / w;
            }
        }
    }

    // A surface with baked shapes: each vertex's shapes added by their amounts before its row places it.
    vertex SurfaceRaster surface_morph_vertex(uint id [[vertex_id]],
                                              const device SurfaceVertex *vertices [[buffer(0)]],
                                              constant SurfaceRow &row [[buffer(1)]],
                                              constant Frame &frame [[buffer(2)]],
                                              const device MorphRest *rest [[buffer(7)]],
                                              const device MorphDelta *deltas [[buffer(8)]],
                                              constant float *amounts [[buffer(9)]],
                                              constant uint4 &counts [[buffer(10)]],
                                              const device packed_float3 *pulls [[buffer(11)]]) {
        SurfaceVertex v = vertices[id];
        float3 p, n;
        morph_vertex(id, float3(v.position), rest, deltas, amounts, counts, pulls, p, n);
        return surface_raster(float3(v.position), p, n, float2(v.address), v.sunk, v.open, float2(v.lay), v.bend, row, frame);
    }

    // A surface with baked shapes whose regions ride carriers: the shapes added first, then the carried blend of
    // `surface_carried_vertex` from the shaped place and normal.
    vertex SurfaceRaster surface_morph_carried_vertex(uint id [[vertex_id]],
                                                      const device SurfaceVertex *vertices [[buffer(0)]],
                                                      constant SurfaceRow &row [[buffer(1)]],
                                                      constant Frame &frame [[buffer(2)]],
                                                      constant SurfaceBone *bones [[buffer(3)]],
                                                      constant uint &count [[buffer(4)]],
                                                      const device CarriedShare *shares [[buffer(5)]],
                                                      constant SurfaceCarrier *carriers [[buffer(6)]],
                                                      const device MorphRest *rest [[buffer(7)]],
                                                      const device MorphDelta *deltas [[buffer(8)]],
                                                      constant float *amounts [[buffer(9)]],
                                                      constant uint4 &counts [[buffer(10)]],
                                                      const device packed_float3 *pulls [[buffer(11)]]) {
        SurfaceVertex v = vertices[id];
        float3 p0, n0;
        morph_vertex(id, float3(v.position), rest, deltas, amounts, counts, pulls, p0, n0);
        float4 q;
        float3 m;
        bone_place(v.address[0], bones, count, q, m);
        float3 pa = bone_turned(q, p0) + m;
        float3 na = bone_turned(q, n0);
        CarriedShare c = shares[id];
        float4 w = float4(c.share);
        float total = 0.0;
        float3 pc = float3(0.0);
        float3 nc = float3(0.0);
        for (uint k = 0; k < 4; k++) {
            if (w[k] > 0.0) {
                SurfaceCarrier r = carriers[c.index[k]];
                total += w[k];
                pc += w[k] * (bone_turned(r.turn, p0) + r.move.xyz);
                nc += w[k] * bone_turned(r.turn, n0);
            }
        }
        float3 p = (1.0 - total) * pa + pc;
        float3 n = (1.0 - total) * na + nc;
        float l = length(n);
        if (l > 1e-12) { n = n / l; }
        return surface_raster(float3(v.position), p, n, float2(v.address), v.sunk, v.open, float2(v.lay), v.bend, row, frame);
    }

    SurfaceRaster surface_raster(float3 rest, float3 position, float3 normal, float2 address, float sunk, float open, float2 lay, float bend, constant SurfaceRow &row, constant Frame &frame) {
        // Pressed on its floor (`SurfacePress.pressed`), the last thing done before its row places it: lowered by the
        // press, laid on the floor where that puts it below, and within the band over the floor moved out along the
        // level part of its normal, by a share of the press that falls to nothing at the band's top.
        if (row.press > 0.0) {
            float3 f = row.floor.xyz;
            float s2 = dot(f, f);
            if (s2 > 0.0) {
                float was = dot(f, position) + row.floor.w;
                float laid = max(was - row.press, 0.0);
                position += f / s2 * (laid - was);
                float c = row.pressBand > 0.0 ? 1.0 - clamp(laid / row.pressBand, 0.0, 1.0) : 0.0;
                float3 level = normal - f * (dot(normal, f) / s2);
                position += level * (row.pressShare * row.press * c * c * (3.0 - 2.0 * c) / sqrt(s2));
            }
        }
        float4 h = row.place * float4(position, 1.0);
        SurfaceRaster out;
        if (row.flags & 2u) {
            float2 px = h.xy;
            out.position = float4(px.x / frame.size.x * 2.0 - 1.0, 1.0 - px.y / frame.size.y * 2.0, row.depthOffset + row.depthScale * h.z, 1.0);
        } else {
            float2 px = h.xy / h.w;
            out.position = float4((px.x / frame.size.x * 2.0 - 1.0) * h.w, (1.0 - px.y / frame.size.y * 2.0) * h.w, h.z, h.w);
        }
        out.normal = (row.normals * float4(normal, 0.0)).xyz;
        out.world = (row.world * float4(position, 1.0)).xyz;
        out.rest = rest;
        out.address = address;
        out.lay = lay;
        out.bend = bend;
        out.sunk = row.hollow != 0u ? sunk : 0.0;
        out.open = open;
        out.past = dot(row.cut.xyz, position) + row.cut.w;
        out.turned = row.inside != 0u ? determinant(row.place) : 1.0;
        return out;
    }

    // Tone `i` of the surface's own ramp or of its pattern's.
    float4 surface_tone(constant SurfaceRow &row, bool patterned, uint i) {
        if (patterned) { return row.pattern[i]; }
        return i == 0u ? row.color : (i == 1u ? row.shade : row.deeper[i - 2u]);
    }

    // sRGB's transfer, each way, a channel at a time.
    float3 surface_decoded(float3 c) {
        c = clamp(c, 0.0, 1.0);
        return select(pow((c + 0.055) / 1.055, 2.4), c / 12.92, c <= 0.04045);
    }

    float3 surface_encoded(float3 c) {
        c = clamp(c, 0.0, 1.0);
        return select(1.055 * pow(c, 1.0 / 2.4) - 0.055, c * 12.92, c <= 0.0031308);
    }

    // The tone curve, a filmic shoulder: at strength `tone` light up to its knee, `litToneReach` times the strength
    // below 1, is kept exactly, and brighter light rolls toward white and never reaches it, its hue kept and the share
    // of it the roll takes given back as white, so a bright highlight fades into white with no clipped disc. 0 leaves
    // the light as it was, clipped where it passes 1.
    constant float litToneReach = 0.25;

    float3 lit_toned(float3 c, float tone) {
        if (tone <= 0.0) { return c; }
        float knee = 1.0 - litToneReach * clamp(tone, 0.0, 1.0);
        float m = max(c.r, max(c.g, c.b));
        if (m <= knee) { return c; }
        float room = 1.0 - knee;
        float rolled = knee + room * (1.0 - exp(-(m - knee) / room));
        float kept = rolled / m;
        return mix(c * kept, float3(rolled), 1.0 - kept);
    }

    // How far past the terminator the diffuse term wraps, in the dot of the normal with the light; how much further
    // a skin's scatter carries it at full amount; and the highlight's exponents at size 0 and at size 1. Settled by eye
    // on the Lit reel (`reels/lit.liven`) as first set.
    constant float litWrap = 0.25;
    constant float litScatterReach = 0.6;
    constant float litSharpest = 512.0;
    constant float litBroadest = 4.0;
    // How far a full `mottle` and a full `grain` move the color's lightness either way, as a share of it in OKLab,
    // and how much narrower a grain's streak is than it is long. Settled by eye on the Lit reel.
    constant float litMottleDepth = 0.25;
    constant float litGrainDepth = 0.3;
    constant float litGrainNarrow = 8.0;
    // How far a worn place's own color is lifted in OKLab lightness where no `wear_color` is given, how much a hollow
    // full of grime is darkened, and how much of the highlight a worn or grimed place loses. First settings, judged on
    // the Patterns reel.
    constant float litWornLift = 1.3;
    constant float litGrimeDark = 0.6;
    constant float litWearDull = 0.6;
    // The wet lobe's exponent, fixed narrower than the sharpest highlight a size gives, and the power the sheen rises
    // by toward the silhouette. Settled by eye on the Lit reel.
    constant float litWet = 2048.0;
    constant float litSheenPower = 3.0;
    // The terms the real end needs: the share a surface reflects facing it, by which a highlight's and a coat's
    // Fresnel rise is measured, and the most that rise multiplies them by; the share a polished surface reflects
    // facing it, so marble and varnish read by what they reflect; the ground it reflects below the horizon, the sky
    // in linear light at this share, its hue kept, so a floor under any sky is that sky's own shade; and how far
    // the horizon is blurred, in the reflected way's rise, from the sharpest highlight to the broadest.
    constant float litFresnelFacing = 0.04;
    constant float litFresnelMost = 5.0;
    constant float litMirrorFacing = 0.2;
    constant float litGround = 0.3;
    constant float litHorizonSharpest = 0.02;
    constant float litHorizonBroadest = 0.6;

    \(patternMath)

    // Where a pattern is read at a sample, and how much of it one pixel of the picture spans there (`PatternPaint`):
    // in space, the sample's place at rest carried into its member's; on the surface, its `lay` turned and scaled.
    // The footprint is taken from the place at rest in both, which runs on across a ring's seam where `lay` jumps,
    // so the seam blurs no column. `by` is the fragments a side painted for a pixel of the picture.
    struct PatternFrame {
        float3 p;   // where the sample stands, in the pattern's units
        float fp;   // one pixel of the picture, in those units
        float3 dpx; // how far the place moves across one fragment to the right, and one down, in those units: a
        float3 dpy; // fragment that straddles a ring's seam takes no step across it, so the seam is drawn level
    };

    PatternFrame pattern_frame(SurfaceRaster in, constant SurfaceRow &row, uint by) {
        PatternFrame f;
        float3 rest = in.rest;
        if (row.patternPlace == 1u && row.patternLay.z > 0.0) {
            // Fitted round a closed surface (`PatternPaint.fitted`): round each ring by its degrees over the fitted
            // length, which jumps by that length at the seam where the degrees jump by 360, taken as no step; the
            // footprint from the place itself, which runs closer toward a pole than the surface does.
            float2 r = row.patternLay.xy;
            float2 lay = float2(in.address.y / 360.0 * row.patternLay.z, in.lay.y);
            f.p = float3(r.x * lay.x - r.y * lay.y, r.y * lay.x + r.x * lay.y, 0.0);
            float ax = dfdx(in.address.y), ay = dfdy(in.address.y);
            float2 lx = float2(abs(ax) > 180.0 ? 0.0 : ax / 360.0 * row.patternLay.z, dfdx(in.lay.y));
            float2 ly = float2(abs(ay) > 180.0 ? 0.0 : ay / 360.0 * row.patternLay.z, dfdy(in.lay.y));
            f.dpx = float3(r.x * lx.x - r.y * lx.y, r.y * lx.x + r.x * lx.y, 0.0);
            f.dpy = float3(r.x * ly.x - r.y * ly.y, r.y * ly.x + r.x * ly.y, 0.0);
            float rx = length(dfdx(rest)), ry = length(dfdy(rest));
            f.fp = max(max(length(f.dpx), length(f.dpy)), max(rx, ry) * length(r)) * float(by);
        } else if (row.patternPlace == 1u) {
            float2 r = row.patternLay.xy;
            f.p = float3(r.x * in.lay.x - r.y * in.lay.y, r.y * in.lay.x + r.x * in.lay.y, 0.0);
            float rx = length(dfdx(rest)), ry = length(dfdy(rest));
            f.fp = max(rx, ry) * length(r) * float(by);
            // `lay` jumps by a ring's girth at its seam, where the place at rest runs on; a step far longer than
            // the surface's own across the fragment is that jump, and is taken as none.
            float2 lx = dfdx(in.lay), ly = dfdy(in.lay);
            if (length(lx) > 2.0 * rx + 1e-6) { lx = float2(0.0); }
            if (length(ly) > 2.0 * ry + 1e-6) { ly = float2(0.0); }
            f.dpx = float3(r.x * lx.x - r.y * lx.y, r.y * lx.x + r.x * lx.y, 0.0);
            f.dpy = float3(r.x * ly.x - r.y * ly.y, r.y * ly.x + r.x * ly.y, 0.0);
        } else {
            f.p = (row.restToMember * float4(rest, 1.0)).xyz;
            f.dpx = dfdx(f.p);
            f.dpy = dfdy(f.p);
            f.fp = max(length(f.dpx), length(f.dpy)) * float(by);
        }
        return f;
    }

    // What a pattern gives a sample: its color in linear light and how much of it is laid on the surface's, how far it
    // moves the highlight, the variance of its slope that has faded under the pixel, which widens the highlight, the
    // shading normal its slope tilts, its way along the surface in the world, zero where it has none, and the grazing
    // sheen its fuzz adds; and where the surface's mottle, grain and wear are read in the pattern's own frame, one
    // pixel of the picture there, whether a streak runs along that frame's z, and whether a kind was read at all.
    struct PatternSample {
        float3 color;
        float share;
        float gloss;
        float variance;
        float3 normal;
        float3 way;
        float sheen;
        float3 place;
        float fp;
        float along;
        bool read;
    };

    // The row's pattern at a sample, its numbers `words`, laid after the draw's fill lights; nothing where it has none,
    // the normal `n` kept. Each kind is worked out by a function of its own, giving its color, its slope and its way
    // in its own units, weighted by the row's color share, bump and gloss; the slope tilts `n` and the way is carried
    // into the world through the screen's derivatives of the place and of the world point. `base` is the surface's
    // own color in linear light, which a kind that writes no color of its own takes.
    PatternSample pattern_sample(SurfaceRaster in, constant SurfaceRow &row, uint by, constant float4 *words, float3 n, float3 base) {
        PatternSample s;
        s.color = float3(0.0);
        s.share = 0.0;
        s.gloss = 0.0;
        s.variance = 0.0;
        s.normal = n;
        s.way = float3(0.0);
        s.sheen = 0.0;
        s.place = float3(0.0);
        s.fp = 0.0;
        s.along = 0.0;
        s.read = false;
        if (row.patternLit == 0u) { return s; }
        PatternFrame f = pattern_frame(in, row, by);
        float3 slope = float3(0.0);
        float3 way = float3(0.0);
        if (row.patternLit == 1u && row.patternWords >= \(ringsWords)u) {
            KindSample k = pattern_rings(f.p, f.fp, row.patternSeed, words, row.patternWords, base);
            s.color = k.color;
            s.share = 1.0;
            s.gloss = k.gloss;
            s.variance = k.variance;
            slope = k.slope;
            way = k.way;
            s.place = k.place;
            s.along = k.along;
            s.read = true;
        }
        if (row.patternLit == 2u && row.patternWords >= \(veinsWords)u) {
            KindSample k = pattern_veins(f.p, f.fp, row.patternSeed, words, row.patternWords, base);
            s.color = k.color;
            s.share = 1.0;
            s.gloss = k.gloss;
            s.variance = k.variance;
            slope = k.slope;
            way = k.way;
            s.place = k.place;
            s.along = k.along;
            s.read = true;
        }
        if (row.patternLit == 3u && row.patternWords >= \(weaveWords)u) {
            KindSample k = pattern_weave(f.p, f.fp, row.patternSeed, words, row.patternWords, base);
            s.color = k.color;
            s.share = 1.0;
            s.gloss = k.gloss;
            s.variance = k.variance;
            s.sheen = k.sheen;
            slope = k.slope;
            way = k.way;
            s.place = k.place;
            s.along = k.along;
            s.read = true;
        }
        if (row.patternLit == 4u && row.patternWords >= \(cellsWords)u) {
            KindSample k = pattern_cells(f.p, f.fp, row.patternSeed, words, row.patternWords, base);
            s.color = k.color;
            s.share = 1.0;
            s.gloss = k.gloss;
            s.variance = k.variance;
            slope = k.slope;
            way = k.way;
            s.place = k.place;
            s.along = k.along;
            s.read = true;
        }
        s.fp = f.fp;
        s.share *= row.patternWeights.x;
        s.variance *= row.patternWeights.y * row.patternWeights.y;
        s.gloss *= row.patternWeights.z;
        s.sheen *= row.patternWeights.x;
        float3 dwx = dfdx(in.world), dwy = dfdy(in.world);
        s.normal = pattern_bumped(n, slope * row.patternWeights.y, f.dpx, f.dpy, dwx, dwy);
        s.way = pattern_way(way, f.dpx, f.dpy, dwx, dwy);
        return s;
    }

    // A tone from 0 to 1 stepped into the row's bands, evenly from 0 to 1 inclusive: each step's edge blended over a
    // pixel, so it is not ragged, or over as much of the step as the row's softness asks, which at 1 is the tone
    // unstepped. Read in a fragment alone, for its derivative.
    float lit_banded(float tone, constant SurfaceRow &row) {
        float steps = float(max(row.tones, 2u) - 1u);
        float x = clamp(tone, 0.0, 1.0) * steps;
        float soft = clamp(row.threshold, 0.0, 1.0);
        float edge = max(0.5 * fwidth(x), 0.001);
        float f = fract(x);
        float stepped = floor(x) + smoothstep(0.5 - edge, 0.5 + edge, f);
        return mix(stepped, x, soft) / steps;
    }

    // Linear sRGB to OKLab and back, for the variation's lightness.
    float3 lit_oklab(float3 c) {
        float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
        float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
        float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
        l = pow(max(l, 0.0), 1.0 / 3.0); m = pow(max(m, 0.0), 1.0 / 3.0); s = pow(max(s, 0.0), 1.0 / 3.0);
        return float3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s);
    }

    float3 lit_linear(float3 lab) {
        float l = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
        float m = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
        float s = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z;
        l = l * l * l; m = m * m * m; s = s * s * s;
        return float3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                      -0.0041960771 * l - 0.7034186147 * m + 1.7076147010 * s);
    }

    // The color varied where the surface stands at rest: its lightness in OKLab moved either way by blotches of the
    // mottle's size and by streaks of the grain's length, narrow across, its hue kept. A grain runs the row's one
    // way, fixed for the surface: a way that turned from place to place would move the noise by its turn times the
    // distance from the space's origin, in steps at every triangle. Where a pattern is read, the noise is read at its
    // place in the pattern's own frame, so wood's blotches keep to its rings, and a streak runs along that frame's
    // fixed z, the fibers, a vein's sheet or the warp, or for a kind with no way of its own along the row's grain
    // carried into the member's space. Read on a row that is not art, which keeps its color whole.
    float3 lit_varied(float3 albedo, SurfaceRaster in, constant SurfaceRow &row, uint by, PatternSample pattern) {
        float4 v = row.variation;
        float3 p = in.rest;
        // One pixel of the picture, in the length of the space at rest, by which each octave fades past the pixel.
        float fp = max(length(dfdx(p)), length(dfdy(p))) * float(by);
        if ((row.flags & 4u) || (v.x <= 0.0 && v.z <= 0.0)) { return albedo; }
        float3 way = row.grainWay.w != 0.0 ? row.grainWay.xyz : float3(0.0);
        if (pattern.read) {
            p = pattern.place;
            fp = pattern.fp;
            way = pattern.along > 0.0 ? float3(0.0, 0.0, 1.0)
                : (row.patternPlace == 0u ? (row.restToMember * float4(way, 0.0)).xyz : float3(0.0));
        }
        float lift = 0.0;
        if (v.x > 0.0) { lift += v.x * litMottleDepth * lit_fractal(p * v.y, row.seed, 3u, fp * v.y); }
        if (v.z > 0.0) {
            float lw = length(way);
            float3 q = p * (v.w * litGrainNarrow);
            if (lw > 1e-12) {
                way /= lw;
                q -= way * (dot(p, way) * v.w * (litGrainNarrow - 1.0));
            }
            lift += v.z * litGrainDepth * lit_fractal(q, row.seed + 7u, 2u, fp * v.w * litGrainNarrow);
        }
        float3 lab = lit_oklab(albedo);
        lab.x *= max(1.0 + lift, 0.0);
        return max(lit_linear(lab), float3(0.0));
    }

    // How worn a sample is where it stands proud, and how much grime it holds where it is hollow (`pattern_wear`),
    // broken up by noise read where the variation is, at rest or at the pattern's place. None on art, which keeps
    // its color whole, or where the row has no wear.
    float2 lit_wear(SurfaceRaster in, constant SurfaceRow &row, uint by, PatternSample pattern) {
        float3 p = in.rest;
        float fp = max(length(dfdx(p)), length(dfdy(p))) * float(by);
        if ((row.flags & 4u) || row.wear.x <= 0.0) { return float2(0.0); }
        if (pattern.read) {
            p = pattern.place;
            fp = pattern.fp;
        }
        float n = lit_fractal(p / \(wearSize), row.seed + 23u, 3u, fp / \(wearSize));
        return pattern_wear(in.bend, in.open, n, row.wear.x);
    }

    // The color eased toward its worn tone where it is worn, the row's `wear_color` or else its own lifted, and
    // darkened where grime fills it.
    float3 lit_worn(float3 albedo, float2 worn, constant SurfaceRow &row) {
        if (worn.x <= 0.0 && worn.y <= 0.0) { return albedo; }
        float3 tone;
        if (row.wear.y > 0.0) {
            tone = surface_decoded(row.wearColor.rgb);
        } else {
            float3 lab = lit_oklab(albedo);
            lab.x = min(lab.x * litWornLift, 1.0);
            tone = max(lit_linear(lab), float3(0.0));
        }
        return mix(albedo, tone, clamp(worn.x, 0.0, 1.0)) * (1.0 - litGrimeDark * clamp(worn.y, 0.0, 1.0));
    }

    // What a polished surface sees along `r` in linear light: the sky above and the ground below (`lit_reflected`),
    // and over them each panel of the surround, two fill lights' places each in `panels`, laid on at the share of it
    // seen there in its color at its brightness, so a panel hides the sky behind it; all blurred by `width`.
    float3 lit_surround(float3 r, float3 sky, constant FillLight *panels, uint count, float width) {
        float3 seen = lit_reflected(r, sky, sky * litGround, width);
        for (uint k = 0u; k < count; k++) {
            float cover = lit_panel(r, panels[2u * k].toward.xyz, panels[2u * k + 1u].toward.x, panels[2u * k + 1u].toward.y, width);
            seen = mix(seen, surface_decoded(panels[2u * k].color.rgb) * panels[2u * k].toward.w, cover);
        }
        return seen;
    }

    // The lit finish: the color, premultiplied and sRGB-encoded as the row holds it, varied where the surface stands
    // at rest, then lit in linear light by four terms, a diffuse that wraps a little past the terminator, the sky's
    // fill, a skin's scatter that widens and tints the terminator, and a highlight from the way to the eye; then
    // encoded and premultiplied again.
    float4 surface_lit(SurfaceRaster in, constant SurfaceRow &row, constant Frame &frame, constant FillLight *fills, float4 color, float reached) {
        if (color.a <= 0.0) { return color; }
        float3 albedo = surface_decoded(color.rgb / color.a);
        // The pattern's color laid on the material's before it is lit, and its slope tilting the normal it is lit by;
        // then the color varied, worn and grimed, each read along the pattern where there is one.
        PatternSample pattern = pattern_sample(in, row, frame.by, (constant float4 *)(fills + row.fills), normalize(in.normal), albedo);
        albedo = mix(albedo, pattern.color, clamp(pattern.share, 0.0, 1.0));
        albedo = lit_varied(albedo, in, row, frame.by, pattern);
        float2 worn = lit_wear(in, row, frame.by, pattern);
        albedo = lit_worn(albedo, worn, row);
        float3 n = pattern.normal;
        float3 l = row.light.xyz;
        float d = dot(n, l);
        float diffuse = max((d + litWrap) / (1.0 + litWrap), 0.0);
        // The scatter: a wider wrap whose extra light, in the band past the plain one, takes the tint.
        float reach = litWrap + litScatterReach * row.scatter.w;
        float wide = max((d + reach) / (1.0 + reach), 0.0);
        float3 tint = surface_decoded(row.scatter.rgb);
        float3 direct = (float3(diffuse) + (wide - diffuse) * tint) * reached;
        // The sky's fill, its share of the light the direct term gives up.
        float a = row.sky.w;
        float3 light = (1.0 - a) * direct + a * surface_decoded(row.sky.rgb);
        // The fill lights, each its own wrapped diffuse in its color at its strength, added to the main light and the
        // sky; they cast no shade. Their highlights are summed beside the main one's below.
        float3 v = frame.eye.w > 0.0 ? normalize(frame.eye.xyz - in.world) : normalize(frame.eye.xyz);
        // The highlight's exponent, made sharper where the pattern is glossier, and widened where its bump has faded
        // under the pixel, so a fine bump reads as a broader sheen; and its strength moved by the same gloss.
        float e = pattern_toksvig(exp2(mix(log2(litSharpest), log2(litBroadest), clamp(row.highlight.x, 0.0, 1.0))) * exp2(2.0 * pattern.gloss), pattern.variance);
        float strength = row.highlight.y * clamp(1.0 + pattern.gloss, 0.0, 2.0) * max(1.0 - litWearDull * (worn.x + worn.y), 0.0);
        // The way an anisotropic highlight runs across: the pattern's, else its grain's carried from the surface at
        // rest into the world; none where neither is given, which leaves the highlight round.
        float3 grain = pattern_way(row.grainWay.w != 0.0 ? row.grainWay.xyz : float3(0.0), dfdx(in.rest), dfdy(in.rest), dfdx(in.world), dfdy(in.world));
        float3 way = dot(pattern.way, pattern.way) > 0.0 ? pattern.way : grain;
        float aniso = row.polish.x;
        float fillSpot = 0.0;
        for (uint k = 0u; k < row.fills; k++) {
            float3 fl = fills[k].toward.xyz;
            float fd = dot(n, fl);
            float fdiffuse = max((fd + litWrap) / (1.0 + litWrap), 0.0);
            float3 fcolor = surface_decoded(fills[k].color.rgb);
            light += fills[k].toward.w * fdiffuse * fcolor;
            float3 fh = normalize(fl + v);
            float bright = dot(fcolor, float3(0.2126, 0.7152, 0.0722));
            float frise = mix(1.0, lit_fresnel_rise(litFresnelFacing, dot(fh, v), litFresnelMost), row.polish.w);
            // A fill's source widens its own highlight by its size, in its color's w.
            float2 fe = lit_sized(e, fills[k].color.w);
            fillSpot += fills[k].toward.w * bright * strength * fe.y * frise * lit_lobe(n, fh, way, fe.x, aniso) * clamp(fd * 4.0, 0.0, 1.0);
        }
        // Where its use's surfaces close the hemisphere over it, the diffuse and the sky are darkened by what is
        // closed, at the row's strength; the highlight, light off the eye's side, is left.
        light *= mix(1.0, clamp(in.open, 0.0, 1.0), clamp(row.highlight.z, 0.0, 1.0));
        // The highlight: Blinn's half way between the light and the eye, its exponent by the size on a log scale,
        // widened and lowered by the light's own size (`row.mirror.y`, radians), drawn out across its way by its
        // anisotropy, grown toward grazing by its Fresnel, and faded out as the surface turns from the light.
        float3 h = normalize(l + v);
        float facing = clamp(d * 4.0, 0.0, 1.0) * reached;
        float rise = mix(1.0, lit_fresnel_rise(litFresnelFacing, dot(h, v), litFresnelMost), row.polish.w);
        float2 se = lit_sized(e, row.mirror.y);
        float spot = strength * se.y * rise * lit_lobe(n, h, way, se.x, aniso) * facing + fillSpot;
        // The wet lobe: a second, tight Blinn highlight over the broad one, at the row's strength.
        float2 we = lit_sized(litWet, row.mirror.y);
        spot += row.wet * we.y * pow(max(dot(n, h), 0.0), we.x) * facing;
        // The clear coat: a smooth lobe lit by the normal the pattern did not tilt, so a varnish stays glassy over
        // open pores and figure, its strength at facing grown toward grazing by Fresnel.
        if (row.polish.y > 0.0) {
            float3 n0 = normalize(in.normal);
            float2 ec = lit_sized(exp2(mix(log2(litSharpest), log2(litBroadest), clamp(row.polish.z, 0.0, 1.0))), row.mirror.y);
            float facing0 = clamp(dot(n0, l) * 4.0, 0.0, 1.0) * reached;
            spot += row.polish.y * lit_fresnel_rise(litFresnelFacing, dot(h, v), litFresnelMost) * ec.y * pow(max(dot(n0, h), 0.0), ec.x) * facing0;
        }
        // The sheen: light where the surface turns edge-on to the eye, on the side the light reaches, in its tint.
        float graze = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), litSheenPower) * diffuse * reached;
        float sheen = row.sheen.w * graze;
        // A cloth's fuzz: loose fiber catching the light edge-on, in the thread's own color lifted halfway to white.
        float fuzz = pattern.sheen * graze;
        // Banded: the light's brightness, and the highlight's, stepped evenly in the encoded tone, the hue the light
        // gives kept, so the surface reads in flat steps with no change of color. The branch is the row's, whole
        // across a draw, so the steps' derivatives are read in step.
        if (row.tones > 0u) {
            float y = max(dot(light, float3(0.2126, 0.7152, 0.0722)), 1e-6);
            light *= surface_decoded(float3(lit_banded(surface_encoded(float3(y)).x, row))).x / y;
            spot = surface_decoded(float3(lit_banded(surface_encoded(float3(spot)).x, row))).x;
            sheen = surface_decoded(float3(lit_banded(surface_encoded(float3(sheen)).x, row))).x;
            fuzz = surface_decoded(float3(lit_banded(surface_encoded(float3(fuzz)).x, row))).x;
        }
        // The reflection, at the real end alone: the sky above and the ground below seen along the way the eye's ray
        // leaves the surface, its share grown toward grazing by Fresnel, its horizon blurred by the highlight's size
        // and the faded bump's spread, and closed in where the use's surfaces close the surface in.
        // Under a surround its panels are seen along the same ray, over the sky and the ground.
        float3 body = albedo * light;
        constant FillLight *panels = fills + row.fills + (row.patternWords + 1u) / 2u;
        float closed = mix(1.0, clamp(in.open, 0.0, 1.0), clamp(row.highlight.z, 0.0, 1.0));
        if (row.mirror.x > 0.0) {
            float3 r = reflect(-v, n);
            float share = row.mirror.x * lit_schlick(litMirrorFacing, dot(n, v));
            float3 sky = surface_decoded(row.sky.rgb);
            float width = mix(litHorizonSharpest, litHorizonBroadest, clamp(row.highlight.x, 0.0, 1.0)) + 0.5 * sqrt(max(pattern.variance, 0.0));
            float3 seen = lit_surround(r, sky, panels, row.panels, width) * closed;
            body = mix(body, seen, share);
        }
        // The coat, under a surround alone, reflects the same sky, ground and panels along the way its unbumped normal
        // sends the eye's ray, at its strength by Schlick's Fresnel and blurred by its own size; with no surround it
        // is the highlight above and nothing more, as it always was.
        if (row.panels > 0u && row.polish.y > 0.0) {
            float3 n0 = normalize(in.normal);
            float3 rc = reflect(-v, n0);
            float width = mix(litHorizonSharpest, litHorizonBroadest, clamp(row.polish.z, 0.0, 1.0));
            float3 seen = lit_surround(rc, surface_decoded(row.sky.rgb), panels, row.panels, width) * closed;
            body = mix(body, seen, row.polish.y * lit_schlick(litFresnelFacing, dot(n0, v)));
        }
        float3 lit = body + float3(spot) + sheen * surface_decoded(row.sheen.rgb) + fuzz * mix(albedo, float3(1.0), 0.5);
        return float4(surface_encoded(lit_toned(lit, row.tone)) * color.a, color.a);
    }

    // The light's read: texels out along the normal it is read from, texels toward the light it is moved besides
    // its lean, the tent's least spacing in texels and its most taps either side of the middle.
    constant float lightNormalOffset = 1.5;
    constant float lightBias = 1.0;
    constant float lightTapSpacing = 1.0;
    constant int lightTapsMost = 6;
    // The steepest lean a tap's compare follows the surface's tangent plane at; past it the plane is held to it.
    constant float lightLeanMost = 20.0;
    // How far, in radians, the surface under a tap may turn from the tangent plane at the middle, its facets against
    // its smooth normal: each tap is given that much more room, which grows with its distance and as the plane leans.
    constant float lightTurn = 0.15;
    // The dot of the normal with the light past which the read is whole; below it it fades to nothing at the terminator.
    constant float lightFade = 0.2;
    // A toned row's read is a tent this many texels wide, thresholded at half by the toned fragment: still a hard
    // step, but one that follows a line between the texels rather than their stairs.
    constant float lightTonedTent = 2.0;
    // A toned row is read this many texels out along its normal: far enough that relief shading itself thinner than
    // a texel or two, under a ridge, is not read at all, where at the lit finish's offset it read as a row of dashes.
    constant float lightTonedNormalOffset = 4.0;

    // What the lit fragment reads of the light's picture (`LightShade`): the world to the picture's texels and its
    // depth, and the world's length a texel spans; `on` 0 where the picture has none and nothing is shaded.
    struct LightRead {
        float4x4 toPicture;
        float side;       // texels a side
        float texel;      // the world's length a texel spans
        uint on;
        uint veiled;      // 1 where a translucent surface casts: its veil and its nearest depth are read beside the depth
    };

    // The compare a lit fragment's read takes: 1 where its depth is at or nearer the light than the picture's.
    constexpr sampler lightCompare(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);
    // The veil's read: the share of the light the translucent casters let through, and their nearest depth.
    constexpr sampler lightVeil(coord::normalized, filter::linear, address::clamp_to_edge);

    // The share of the light the translucent casters let through to a tap at `at` whose depth is `ref`: all of it
    // where the tap is at or nearer the light than every translucent caster there, else what they let through, read
    // by a filtered compare against their nearest depth so its edge is as soft as the depth's.
    float surface_veil(constant LightRead &light, texture2d<float> veil, depth2d<float> near, float2 at, float ref) {
        if (light.veiled == 0u) { return 1.0; }
        float past = 1.0 - near.sample_compare(lightCompare, at, ref);
        return 1.0 - past * (1.0 - veil.sample(lightVeil, at).r);
    }

    // How much of the light reaches a lit sample, 0 to 1: its place in the world carried into the light's picture and
    // compared against it over a square the light's softness wide (`row.highlight.w`, the world's length), a tent of
    // filtered compares. It is read from a little off the surface, out along its normal and toward the light, by a
    // texel and more where the surface leans from the light; and each tap of the tent is compared at the depth the
    // surface's own tangent plane stands at under that tap, not the middle's, so a surface leaning from the light
    // does not reach its own depth across the tent and shade itself in stripes. It fades to nothing as the surface
    // turns from the light, where its own turning is the dark and the wrap and the scatter past the terminator are
    // left whole. A toned `shaded` row reads it too, through a narrow tent, further out along its normal and whole
    // up to its terminator, for the hard step the toned fragment makes of it. 1 for a row that reads neither, or where
    // there is no picture.
    float surface_reached(SurfaceRaster in, constant SurfaceRow &row, constant LightRead &light, depth2d<float> picture,
                          texture2d<float> veil, depth2d<float> near) {
        if ((!(row.flags & 32u) && row.shaded == 0u) || light.on == 0u) { return 1.0; }
        float3 n = normalize(in.normal);
        float3 l = row.light.xyz;
        float d = dot(n, l);
        // A toned row's read is whole where the surface faces the light at all and nothing where it turns from it, its
        // own back the occluder there: its edge is a hard step anyway, and a fade as wide as the lit finish's would
        // leave a lit band inside every cast shade beside the terminator.
        float fade = (row.flags & 32u) ? smoothstep(0.0, lightFade, d) : (d > 0.0 ? 1.0 : 0.0);
        if (fade <= 0.0) { return 1.0; }
        float c = clamp(d, 0.05, 1.0);
        float lean = min(sqrt(max(1.0 - c * c, 0.0)) / max(c, 0.05), 4.0);
        // A toned row's cast shade is the manner's hard shape: a narrow tent, its edge settled by the step below.
        float soft = (row.flags & 32u) ? max(row.highlight.w, 0.0) : lightTonedTent * light.texel;
        float out = (row.flags & 32u) ? lightNormalOffset : lightTonedNormalOffset;
        float3 p = in.world + n * (out * light.texel) + l * ((lightBias + lean) * light.texel);
        float4 h = light.toPicture * float4(p, 1.0);
        float2 at = h.xy / light.side;
        float ref = h.z;
        float r = soft / light.texel;
        if (r < 0.5) { return mix(1.0, picture.sample_compare(lightCompare, at, ref) * surface_veil(light, veil, near, at, ref), fade); }
        // The tangent plane's depth in the picture per texel across it: the normal carried into the picture's space,
        // each of the picture's rows an axis of the light's frame scaled, so that space's normal is each row's dot
        // with the normal over the row's length squared. Held to the slope of a lean of `lightLeanMost`.
        float3 r0 = float3(light.toPicture[0][0], light.toPicture[1][0], light.toPicture[2][0]);
        float3 r1 = float3(light.toPicture[0][1], light.toPicture[1][1], light.toPicture[2][1]);
        float3 r2 = float3(light.toPicture[0][2], light.toPicture[1][2], light.toPicture[2][2]);
        float3 np = float3(dot(r0, n) / dot(r0, r0), dot(r1, n) / dot(r1, r1), dot(r2, n) / dot(r2, r2));
        float2 slope = -np.xy / (abs(np.z) > 1e-12 ? np.z : 1e-12);
        float most = lightLeanMost * light.texel * length(r2);
        float steep = length(slope);
        if (steep > most) { slope *= most / steep; }
        // The room per texel of a tap's distance, toward the light: a turn of `lightTurn` tilts the slope by that times one and its
        // lean squared.
        float unit = light.texel * length(r2);
        float lean2 = dot(slope, slope) / max(unit * unit, 1e-20);
        float room = lightTurn * (1.0 + lean2) * unit;
        int k = clamp(int(ceil(r / lightTapSpacing)), 1, lightTapsMost);
        float step = r / float(k);
        float sum = 0.0, weight = 0.0;
        for (int j = -k; j <= k; j++) {
            for (int i = -k; i <= k; i++) {
                float w = float(k + 1 - abs(i)) * float(k + 1 - abs(j));
                float2 off = float2(i, j) * step;
                // Held at the far plane, so a tap carried past it still reads an empty texel as lit.
                float tap = min(ref + dot(slope, off) - room * length(off), 1.0);
                float2 there = at + off / light.side;
                sum += w * picture.sample_compare(lightCompare, there, tap) * surface_veil(light, veil, near, there, tap);
                weight += w;
            }
        }
        return mix(1.0, sum / weight, fade);
    }

    float4 surface_color(SurfaceRaster in, constant SurfaceRow &row, constant Frame &frame, constant FillLight *fills, bool front, float reached) {
        // A back face, seen through a hole in the surface: a loft's triangles wind one way seen from outside, and
        // the row's place keeps that way or mirrors it.
        if (row.inside != 0u && front != (in.turned > 0.0)) {
            return float4(float(row.inside & 255u), float((row.inside >> 8u) & 255u), float((row.inside >> 16u) & 255u), float(row.inside >> 24u)) / 255.0;
        }
        // Which of the two the surface is here: its own color or its pattern's, by its address, a stripe or a band
        // of the pattern every other cell of twice its count.
        bool patterned = false;
        if (row.patternKind != 0u) {
            float cells = 2.0 * row.patternCount;
            float a = floor((in.address.y + row.patternTurn) / 360.0 * cells);
            float b = floor(in.address.x * cells);
            float k = row.patternKind == 1u ? a : (row.patternKind == 2u ? b : a + b);
            patterned = k - 2.0 * floor(k * 0.5) >= 1.0;
        }
        // The lit finish: its one color, or the pattern's first where the pattern lies; no tones and no hollow.
        if (row.flags & 32u) { return surface_lit(in, row, frame, fills, patterned ? row.pattern[0] : row.color, reached); }
        if (!(row.flags & 1u)) { return patterned ? row.pattern[0] : row.color; }
        float3 n = normalize(in.normal);
        float d = dot(n, row.light.xyz);
        // A sample sunk under its surface is toned a step deeper for each hollow it is sunk, into the tones the
        // row holds past those the light steps through; a row that tones no hollow has no such tones and no sunk.
        float sunk = max(in.sunk, 0.0);
        // Where another surface stands between it and the light, every sample of a `shaded` row is that many steps
        // deeper, the edge hard where the read, faded toward the terminator, falls past half.
        uint drop = (row.shaded != 0u && reached < 0.5) ? row.shaded : 0u;
        if (d > row.shineEdge && sunk < 1.0 && drop == 0u) { return row.shine; }
        // The first edge at the threshold, the rest spread evenly from it to the side turned fully from the light.
        uint last = max(row.tones, 2u) - 1u;
        uint most = row.hollow != 0u ? max(row.hollow - 1u, last) : last;
        float span = (row.threshold + 1.0) / float(last);
        if (row.flags & 8u) {
            // Smooth: each edge the middle of a blend a span wide between the tones on either side of it.
            float q = span > 0.0 ? clamp((row.threshold - d) / span + 0.5, 0.0, float(last)) : (d > row.threshold ? 0.0 : float(last));
            q = min(min(q + float(row.toneStart + drop), float(last)) + sunk, float(most));
            uint i = uint(floor(q));
            return mix(surface_tone(row, patterned, i), surface_tone(row, patterned, min(i + 1u, most)), q - floor(q));
        }
        uint i = 0u;
        if (d > row.threshold) {
            i = 0u;
        } else if (last == 1u) {
            i = 1u;
        } else {
            i = span > 0.0 ? min(1u + uint(floor((row.threshold - d) / span)), last) : last;
        }
        return surface_tone(row, patterned, min(min(i + row.toneStart + drop, last) + uint(floor(sunk)), most));
    }

    // How much of the pixel a surface inside masks is inside them, read from its cell as a mark's is (`shade`); 1 for
    // one inside none. A sample inside none of them is not drawn, so it writes no depth either.
    float surface_inside(SurfaceRaster in, constant SurfaceRow &row, constant Frame &frame, texture2d<float> clips) {
        if (in.past > 0.0) { discard_fragment(); }
        if (!(row.flags & 16u)) { return 1.0; }
        float by = float(frame.by);
        float2 pixel = floor(in.position.xy / by) - row.clip.xy;
        if (pixel.x < 0.0 || pixel.y < 0.0 || pixel.x >= row.clip.z || pixel.y >= row.clip.w) { discard_fragment(); }
        uint2 corner = uint2(pixel * by + row.clipAt);
        float inside = 0.0;
        for (uint j = 0; j < frame.by; j++) {
            for (uint i = 0; i < frame.by; i++) { inside += clips.read(corner + uint2(i, j)).r; }
        }
        if (inside <= 0.0) { discard_fragment(); }
        return inside / (by * by);
    }

    fragment float4 surface_fragment(SurfaceRaster in [[stage_in]],
                                     bool front [[front_facing]],
                                     constant SurfaceRow &row [[buffer(1)]],
                                     constant Frame &frame [[buffer(2)]],
                                     constant LightRead &light [[buffer(3)]],
                                     constant FillLight *fills [[buffer(4)]],
                                     texture2d<float> clips [[texture(2)]],
                                     depth2d<float> picture [[texture(5)]],
                                     texture2d<float> veil [[texture(6)]],
                                     depth2d<float> near [[texture(7)]]) {
        float reached = surface_reached(in, row, light, picture, veil, near);
        return surface_color(in, row, frame, fills, front, reached) * surface_inside(in, row, frame, clips);
    }

    // A surface drawn into the light's picture (`LightShade`): its depth alone, where its row's cut leaves it.
    fragment void surface_light_fragment(SurfaceRaster in [[stage_in]]) {
        if (in.past > 0.0) { discard_fragment(); }
    }

    // A translucent surface drawn into the light's veil: the share of the light it lets through, by its row's
    // opacity in the color's alpha, multiplied by the pipeline's blend into what the others let through.
    fragment float4 surface_light_veil_fragment(SurfaceRaster in [[stage_in]], constant SurfaceRow &row [[buffer(1)]]) {
        if (in.past > 0.0) { discard_fragment(); }
        return float4(1.0 - clamp(row.color.a, 0.0, 1.0));
    }

    fragment Shaded surface_shaded_fragment(SurfaceRaster in [[stage_in]],
                                            bool front [[front_facing]],
                                            constant SurfaceRow &row [[buffer(1)]],
                                            constant Frame &frame [[buffer(2)]],
                                            constant LightRead &light [[buffer(3)]],
                                            constant FillLight *fills [[buffer(4)]],
                                            texture2d<float> clips [[texture(2)]],
                                            depth2d<float> picture [[texture(5)]],
                                            texture2d<float> veil [[texture(6)]],
                                            depth2d<float> near [[texture(7)]]) {
        Shaded out;
        float reached = surface_reached(in, row, light, picture, veil, near);
        out.color = surface_color(in, row, frame, fills, front, reached) * surface_inside(in, row, frame, clips);
        out.amount = float4(0.0, 0.0, 0.0, out.color.a);
        return out;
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

    // The same with the shadows' amount laid on each texel first, as a premultiplied color over it: what the
    // shadows leave of the texel, and their color.
    fragment float4 reduce_shaded_fragment(Whole in [[stage_in]],
                                           texture2d<float> picture [[texture(0)]],
                                           texture2d<float> amount [[texture(1)]],
                                           constant Reduce &reduce [[buffer(0)]]) {
        uint2 corner = uint2(in.position.xy) * reduce.by;
        float4 sum = float4(0.0);
        for (uint y = 0; y < reduce.by; y++) {
            for (uint x = 0; x < reduce.by; x++) {
                float4 shadow = amount.read(corner + uint2(x, y));
                sum += picture.read(corner + uint2(x, y)) * (1.0 - shadow.a) + shadow;
            }
        }
        return sum / float(reduce.by * reduce.by);
    }

    struct Focus {
        float distance;  // what stands sharp, from the camera along its line of sight
        float aperture;  // the blur in this picture's px of what stands far behind the focus
        float most;      // the most px a pixel is blurred
        float near;      // the camera's near and far limits, which the depth runs between
        float far;
        uint orthographic;
        uint by;         // the depth's texels a side to a pixel
        uint count;      // the samples a pixel gathers
    };

    // How far from the camera a depth stands: the depth reversed, 1 at the near limit and 0 at the far one.
    float focus_distance(float d, constant Focus &f) {
        if (f.orthographic != 0u) { return f.near + (1.0 - d) * (f.far - f.near); }
        return f.near * f.far / (f.near + d * (f.far - f.near));
    }

    // The px a thing that far from the camera is blurred by.
    float focus_blur(float s, constant Focus &f) {
        return min(f.most, f.aperture * abs(s - f.distance) / max(s, 1e-6));
    }

    // A pixel's depth: the nearest of its block's samples, the depth reversed, so a pixel an edge crosses is the
    // nearer thing's and keeps that thing's focus.
    float focus_nearest(depth2d_ms<float, access::read> depth, uint2 p, uint by) {
        float d = 0.0;
        uint n = depth.get_num_samples();
        for (uint y = 0; y < by; y++) {
            for (uint x = 0; x < by; x++) {
                for (uint s = 0; s < n; s++) { d = max(d, depth.read(p * by + uint2(x, y), s)); }
            }
        }
        return d;
    }
    float focus_nearest(depth2d<float, access::read> depth, uint2 p, uint by) {
        float d = 0.0;
        for (uint y = 0; y < by; y++) { for (uint x = 0; x < by; x++) { d = max(d, depth.read(p * by + uint2(x, y))); } }
        return d;
    }

    // Each pixel's distance from the camera, read once before the blur gathers it many times.
    fragment float focus_distance_fragment(Whole in [[stage_in]],
                                           depth2d_ms<float, access::read> depth [[texture(0)]],
                                           constant Focus &f [[buffer(0)]]) {
        return focus_distance(focus_nearest(depth, uint2(in.position.xy), f.by), f);
    }
    fragment float focus_distance_single_fragment(Whole in [[stage_in]],
                                                  depth2d<float, access::read> depth [[texture(0)]],
                                                  constant Focus &f [[buffer(0)]]) {
        return focus_distance(focus_nearest(depth, uint2(in.position.xy), f.by), f);
    }

    // The number of the surface a sample is, in a picture that draws an edge line: its row's, where its cut leaves
    // it, drawn after the main pass where it stands no nearer than the depth that pass kept (`PaintPicture.number`).
    // It writes no depth, so its depth test is made before it runs, though it may discard: only the samples a
    // surface is nearest at run it.
    [[early_fragment_tests]]
    fragment uint surface_number_fragment(SurfaceRaster in [[stage_in]], constant SurfaceRow &row [[buffer(1)]]) {
        if (in.past > 0.0) { discard_fragment(); }
        return row.number;
    }

    // The surface numbers' first sample of each texel, read back whole for a test.
    fragment uint numbers_read_fragment(Whole in [[stage_in]], texture2d_ms<uint, access::read> numbers [[texture(0)]]) {
        return numbers.read(uint2(in.position.xy), 0).r;
    }
    fragment uint numbers_read_single_fragment(Whole in [[stage_in]], texture2d<uint, access::read> numbers [[texture(0)]]) {
        return numbers.read(uint2(in.position.xy)).r;
    }

    // The edge line's own pass, in a picture that draws one (`EdgeLine.swift`). One entry a numbered surface, by its
    // number less one: 32 bytes.
    struct EdgeEntry {
        float4 color;    // premultiplied, sRGB-encoded
        float width;     // in units of the plan's space; 0 for a surface that asks for no line
        uint flags;      // 1: drawn at every boundary, not only between one tone; 2: drawn against anything
        uint group;      // the use it belongs to, whose other surfaces it draws a line against by default
        uint pad;
    };

    struct EdgeFrame {
        float near;      // the camera's near and far limits, which the depth runs between
        float far;
        uint orthographic;
        float perUnit;   // texels a unit of the plan's space spans at a distance of 1, or at any under the flat lens
        float tolerance; // the most a channel may differ either side of a boundary that is one tone
        float step;      // texels of depth past which neighbors are a step rather than a crossing
        uint count;      // the entries
        uint most;       // the farthest a seed reaches, in texels, that the spread looks
    };

    uint edge_number(texture2d_ms<uint, access::read> t, int2 p) { return t.read(uint2(p), 0).r; }
    uint edge_number(texture2d<uint, access::read> t, int2 p) { return t.read(uint2(p)).r; }
    float edge_depth(depth2d_ms<float, access::read> t, int2 p) { return t.read(uint2(p), 0); }
    float edge_depth(depth2d<float, access::read> t, int2 p) { return t.read(uint2(p)); }

    // How far from the camera a depth stands, as the focus reads it.
    float edge_distance(float d, constant EdgeFrame &f) {
        if (f.orthographic != 0u) { return f.near + (1.0 - d) * (f.far - f.near); }
        return f.near * f.far / (f.near + d * (f.far - f.near));
    }

    // Texels a unit of the plan's space spans that far from the camera.
    float edge_texels(float distance, constant EdgeFrame &f) {
        return f.orthographic != 0u ? f.perUnit : f.perUnit / max(distance, 1e-6);
    }

    // Whether the picture is one tone across a boundary: read a texel past each of the two that meet there, so
    // neither is a sample the boundary blends.
    bool edge_one_tone(texture2d<float, access::read> picture, int2 p, int2 o, constant EdgeFrame &f) {
        int2 size = int2(picture.get_width(), picture.get_height());
        int2 a = clamp(p - o, int2(0), size - 1), b = clamp(p + 2 * o, int2(0), size - 1);
        float4 d = abs(picture.read(uint2(a)) - picture.read(uint2(b)));
        return max(max(d.r, d.g), max(d.b, d.a)) <= f.tolerance;
    }

    // The texels a side of a tile the seed pass marks where it seeds (`EdgeLines.tile`), so the spread looks only
    // where a seed may reach it.
    constant int edge_tile = 16;

    // A seed: the number of the surface whose line it is in the low 16 bits; whether it is a crossing,
    // centered, in bit 16; and the texels it reaches, by 32ths, in the 15 above. 0 is no seed.
    template <typename Numbers, typename Depth>
    uint edge_seed(Numbers numbers, Depth depth, texture2d<float, access::read> picture, constant EdgeEntry *entries,
                   constant EdgeFrame &f, device atomic_uint *most, device uint *tiles, int2 p) {
        int2 size = int2(picture.get_width(), picture.get_height());
        uint np = edge_number(numbers, p);
        float dp = edge_distance(edge_depth(depth, p), f);
        float reach = 0.0;
        uint seed = 0u;
        int2 ways[4] = { int2(1, 0), int2(-1, 0), int2(0, 1), int2(0, -1) };
        for (int i = 0; i < 4; i++) {
            int2 o = ways[i], q = p + o;
            if (any(q < int2(0)) || any(q >= size)) { continue; }
            uint nq = edge_number(numbers, q);
            if (nq == np) { continue; }
            float dq = edge_distance(edge_depth(depth, q), f);
            bool step = abs(dp - dq) * edge_texels(min(dp, dq), f) > f.step;
            if (step) {
                // One surface ends in front of another: the line is the nearer's, outside it, so it is seeded on the
                // nearer's side and reaches over the farther one.
                if (dp >= dq || np == 0u || np > f.count) { continue; }
                EdgeEntry e = entries[np - 1u];
                if (e.width <= 0.0) { continue; }
                // Against another surface of its use, or by `outline` against anything; the tone is compared only
                // between two surfaces of one use, since what lies beyond the use is another tone as a rule.
                bool kin = nq != 0u && nq <= f.count && entries[nq - 1u].group == e.group;
                if ((e.flags & 2u) == 0u && !kin) { continue; }
                if ((e.flags & 1u) == 0u && kin && !edge_one_tone(picture, p, o, f)) { continue; }
                float r = e.width * edge_texels(dp, f) + 1.0;
                if (r > reach) { reach = r; seed = np; }
            } else {
                // Two surfaces cross: the line is centered, each side seeded with half of it, by whichever asks,
                // the wider where both do.
                float wp = (np != 0u && np <= f.count) ? entries[np - 1u].width * edge_texels(dp, f) : 0.0;
                float wq = (nq != 0u && nq <= f.count) ? entries[nq - 1u].width * edge_texels(dq, f) : 0.0;
                uint m = wp >= wq ? np : nq;
                float w = max(wp, wq);
                if (w <= 0.0) { continue; }
                EdgeEntry e = entries[m - 1u];
                bool kin = np != 0u && nq != 0u && np <= f.count && nq <= f.count && entries[np - 1u].group == entries[nq - 1u].group;
                if ((e.flags & 2u) == 0u && !kin) { continue; }
                if ((e.flags & 1u) == 0u && kin && !edge_one_tone(picture, p, o, f)) { continue; }
                float r = 0.5 * w;
                if (r > reach) { reach = r; seed = m | 0x10000u; }
            }
        }
        if (reach <= 0.0) { return 0u; }
        uint quantized = min(uint(ceil(reach * 32.0)), 0x7FFFu);
        atomic_fetch_max_explicit(most, uint(ceil(reach)), memory_order_relaxed);
        int across = (size.x + edge_tile - 1) / edge_tile;
        tiles[(p.y / edge_tile) * across + p.x / edge_tile] = 1u;
        return seed | (quantized << 17);
    }

    // The seeds, a threadgroup a tile: each texel's seed found, and the tile's seeds written only where the tile
    // holds one, since the spread reads the seeds of marked tiles alone. Most of a picture is no boundary, so most
    // of it is read once and written nowhere.
    template <typename Numbers, typename Depth>
    void edge_seed_tile(Numbers numbers, Depth depth, texture2d<float, access::read> picture, texture2d<uint, access::write> seeds,
                        constant EdgeEntry *entries, constant EdgeFrame &f, device atomic_uint *most, device uint *tiles,
                        threadgroup uint &seeded, uint2 group, uint2 local) {
        if (local.x == 0u && local.y == 0u) { seeded = 0u; }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        int2 p = int2(group * uint(edge_tile) + local);
        bool inside = p.x < int(picture.get_width()) && p.y < int(picture.get_height());
        uint seed = inside ? edge_seed(numbers, depth, picture, entries, f, most, tiles, p) : 0u;
        if (seed != 0u) { seeded = 1u; }
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if (seeded != 0u && inside) { seeds.write(seed, uint2(p)); }
    }

    kernel void edge_seed_kernel(texture2d_ms<uint, access::read> numbers [[texture(0)]], depth2d_ms<float, access::read> depth [[texture(1)]],
                                 texture2d<float, access::read> picture [[texture(2)]], texture2d<uint, access::write> seeds [[texture(3)]],
                                 constant EdgeEntry *entries [[buffer(0)]], constant EdgeFrame &f [[buffer(1)]], device atomic_uint *most [[buffer(2)]],
                                 device uint *tiles [[buffer(3)]], uint2 group [[threadgroup_position_in_grid]], uint2 local [[thread_position_in_threadgroup]]) {
        threadgroup uint seeded;
        edge_seed_tile(numbers, depth, picture, seeds, entries, f, most, tiles, seeded, group, local);
    }
    kernel void edge_seed_single_kernel(texture2d<uint, access::read> numbers [[texture(0)]], depth2d<float, access::read> depth [[texture(1)]],
                                        texture2d<float, access::read> picture [[texture(2)]], texture2d<uint, access::write> seeds [[texture(3)]],
                                        constant EdgeEntry *entries [[buffer(0)]], constant EdgeFrame &f [[buffer(1)]], device atomic_uint *most [[buffer(2)]],
                                        device uint *tiles [[buffer(3)]], uint2 group [[threadgroup_position_in_grid]], uint2 local [[thread_position_in_threadgroup]]) {
        threadgroup uint seeded;
        edge_seed_tile(numbers, depth, picture, seeds, entries, f, most, tiles, seeded, group, local);
    }

    // The tiles the line's pass is drawn over, as `PaintEdgeGrid`: 32 bytes.
    struct EdgeGrid {
        uint across;     // tiles a row
        uint down;       // rows of tiles
        uint width;      // the supersampled picture's texels
        uint height;
        uint most;       // the farthest a seed reaches, in texels, that the spread looks
        uint pad0;
        uint pad1;
        uint pad2;
    };

    // Lists each tile within the widest reach of a marked one, counting them into the line pass's draw (the
    // instances of `args`, an indirect draw's arguments), so the pass runs only where a seed may reach.
    kernel void edge_tiles_kernel(const device uint *marked [[buffer(0)]], const device uint *reach [[buffer(1)]],
                                  device atomic_uint *args [[buffer(2)]], device uint *list [[buffer(3)]],
                                  constant EdgeGrid &g [[buffer(4)]], uint id [[thread_position_in_grid]]) {
        if (id >= g.across * g.down) { return; }
        int k = int((min(reach[0], g.most) + uint(edge_tile) - 1u) / uint(edge_tile));
        int tx = int(id % g.across), ty = int(id / g.across);
        int x0 = max(tx - k, 0), x1 = min(tx + k, int(g.across) - 1), y0 = max(ty - k, 0), y1 = min(ty + k, int(g.down) - 1);
        for (int y = y0; y <= y1; y++) {
            for (int x = x0; x <= x1; x++) {
                if (marked[y * int(g.across) + x] != 0u) {
                    list[atomic_fetch_add_explicit(&args[1], 1u, memory_order_relaxed)] = id;
                    return;
                }
            }
        }
    }

    // One listed tile's square, two triangles, over the supersampled picture.
    vertex Whole edge_tile_vertex(uint vid [[vertex_id]], uint iid [[instance_id]], const device uint *list [[buffer(0)]],
                                  constant EdgeGrid &g [[buffer(1)]]) {
        uint id = list[iid];
        float2 corner = float2((vid == 1u || vid == 2u || vid == 4u) ? 1.0 : 0.0, (vid == 2u || vid == 4u || vid == 5u) ? 1.0 : 0.0);
        float2 size = float2(g.width, g.height);
        float2 t = min((float2(id % g.across, id / g.across) + corner) * float(edge_tile), size);
        Whole out;
        out.position = float4(t.x / size.x * 2.0 - 1.0, 1.0 - t.y / size.y * 2.0, 0.0, 1.0);
        return out;
    }

    // A texel's line: of the seeds within their reach of it, the one that covers it most, unless it is the surface
    // whose outline that line stands outside, a texel of no surface of the seed's use where the line is no `outline`, or
    // another surface standing nearer than the seed's by a step. A texel
    // of the seed's own surface is never refused for its depth, since a surface that turns steeply toward the camera
    // beside a crossing stands a step nearer within a texel or two and is still the surface the line lies on.
    // Painted over the picture before it is reduced, so the reduce smooths it.
    template <typename Numbers, typename Depth>
    float4 edge_line(Numbers numbers, Depth depth, texture2d<uint, access::read> seeds, constant EdgeEntry *entries,
                     constant EdgeFrame &f, constant uint &most, const device uint *tiles, int2 p) {
        int2 size = int2(seeds.get_width(), seeds.get_height());
        int r = int(min(most, f.most));
        // Most texels lie farther than any seed reaches, and most of the square a seed may reach from holds none:
        // only the marked tiles within it are read, so a texel no tile near it marks reads one tile and no seed.
        int across = (size.x + edge_tile - 1) / edge_tile;
        int2 lo = max(p - r, int2(0)), hi = min(p + r, size - 1);
        uint np = 0u;
        float dp = 0.0;
        bool read = false;
        float best = 0.0;
        uint entry = 0u;
        for (int ty = lo.y / edge_tile; ty <= hi.y / edge_tile; ty++) {
            for (int tx = lo.x / edge_tile; tx <= hi.x / edge_tile; tx++) {
                if (tiles[ty * across + tx] == 0u) { continue; }
                if (!read) { np = edge_number(numbers, p); dp = edge_distance(edge_depth(depth, p), f); read = true; }
                int2 a = max(lo, int2(tx, ty) * edge_tile), b = min(hi, int2(tx, ty) * edge_tile + edge_tile - 1);
                for (int sy = a.y; sy <= b.y; sy++) {
                    for (int sx = a.x; sx <= b.x; sx++) {
                        int2 s = int2(sx, sy);
                        uint seed = seeds.read(uint2(s)).r;
                        if (seed == 0u) { continue; }
                        float cover = clamp(float(seed >> 17) / 32.0 - length(float2(s - p)), 0.0, 1.0);
                        if (cover <= best) { continue; }
                        uint m = seed & 0xFFFFu;
                        bool crossing = (seed & 0x10000u) != 0u;
                        if (!crossing && np == m) { continue; }
                        // A line lies on another surface of its use, unless `outline` draws it against anything: so
                        // where a boundary runs off the use's edge, its line stops there and spreads onto no ground.
                        if ((entries[m - 1u].flags & 2u) == 0u && (np == 0u || np > f.count || entries[np - 1u].group != entries[m - 1u].group)) { continue; }
                        float ds = edge_distance(edge_depth(depth, s), f);
                        if (edge_number(numbers, s) != np && (ds - dp) * edge_texels(ds, f) > f.step) { continue; }
                        best = cover;
                        entry = m;
                    }
                }
            }
        }
        if (best <= 0.0) { discard_fragment(); }
        return entries[entry - 1u].color * best;
    }

    fragment float4 edge_line_fragment(Whole in [[stage_in]], texture2d_ms<uint, access::read> numbers [[texture(0)]],
                                       depth2d_ms<float, access::read> depth [[texture(1)]], texture2d<uint, access::read> seeds [[texture(2)]],
                                       constant EdgeEntry *entries [[buffer(0)]], constant EdgeFrame &f [[buffer(1)]], constant uint &most [[buffer(2)]],
                                       const device uint *tiles [[buffer(3)]]) {
        return edge_line(numbers, depth, seeds, entries, f, most, tiles, int2(in.position.xy));
    }
    fragment float4 edge_line_single_fragment(Whole in [[stage_in]], texture2d<uint, access::read> numbers [[texture(0)]],
                                              depth2d<float, access::read> depth [[texture(1)]], texture2d<uint, access::read> seeds [[texture(2)]],
                                              constant EdgeEntry *entries [[buffer(0)]], constant EdgeFrame &f [[buffer(1)]], constant uint &most [[buffer(2)]],
                                              const device uint *tiles [[buffer(3)]]) {
        return edge_line(numbers, depth, seeds, entries, f, most, tiles, int2(in.position.xy));
    }

    // A pixel gathered from what its neighbors' own blurs reach it with. Each neighbor spreads over its own blur,
    // so one counts where it reaches; one behind the pixel spreads no farther than the pixel's own blur, so a
    // blurred ground does not run over a sharp thing in front of it, and a sharp thing, which spreads nowhere,
    // does not smear into the ground. A first look at a few neighbors finds how far the nearer ones reach, and
    // the gathering spreads its samples over that.
    fragment float4 focus_fragment(Whole in [[stage_in]],
                                   texture2d<float> picture [[texture(0)]],
                                   texture2d<float> distances [[texture(1)]],
                                   constant Focus &f [[buffer(0)]]) {
        float2 at = in.position.xy;
        int2 size = int2(picture.get_width(), picture.get_height());
        uint2 p = uint2(at);
        float sp = distances.read(p).r;
        float cp = focus_blur(sp, f);
        // A turn of its own for each pixel, so the samples' pattern is noise and not rings.
        float turn = 6.2831853 * fract(52.9829189 * fract(0.06711056 * at.x + 0.00583715 * at.y));
        float reach = cp;
        for (uint i = 0; i < 16u; i++) {
            float r = f.most * sqrt((float(i) + 0.5) / 16.0);
            float a = float(i) * 2.3999632 + turn;
            int2 q = int2(at + r * float2(cos(a), sin(a)));
            if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) { continue; }
            float sq = distances.read(uint2(q)).r;
            if (sq <= sp) {
                float cq = focus_blur(sq, f);
                if (cq >= r) { reach = max(reach, cq); }
            }
        }
        float4 sum = picture.read(p);
        if (reach < 0.5) { return sum; }
        float weight = 1.0;
        for (uint i = 0; i < f.count; i++) {
            float r = reach * sqrt((float(i) + 0.5) / float(f.count));
            float a = float(i) * 2.3999632 + turn;
            int2 q = int2(at + r * float2(cos(a), sin(a)));
            if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) { continue; }
            float sq = distances.read(uint2(q)).r;
            float cq = focus_blur(sq, f);
            float spread = sq > sp ? min(cq, cp) : cq;
            float w = saturate(spread - r + 0.5);
            sum += w * picture.read(uint2(q));
            weight += w;
        }
        return sum / weight;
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

/// A row of a frame's slot table as the shaders read it: 160 bytes.
package struct PaintSlot {
    package var place = matrix_identity_float4x4
    package var color = SIMD4<Float>(1, 1, 1, 1)
    package var clip = SIMD4<Float>(0, 0, 0, 0)
    package var offset = SIMD2<Float>(0, 0)
    package var g0 = SIMD2<Float>(0, 0), g1 = SIMD2<Float>(1, 1)
    package var clipAt = SIMD2<Float>(0, 0)
    package var spare = SIMD2<Float>(0, 0)
    package var kind: UInt32 = 0
    package var ramp: UInt32 = 0
    package var flags: UInt32 = 0
    package var lineDelta: Int32 = 0
    package var lineScale: Float = 1
    package var pad: UInt32 = 0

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
    package static let line: UInt32 = 8
    package static let screen: UInt32 = 16
    package static let cast: UInt32 = 32

    /// A row's place from a flat affine: the shape's space to the picture's pixels, in the first, second and
    /// fourth columns, as the shader reads them.
    package static func place(_ m: CGAffineTransform) -> simd_float4x4 {
        simd_float4x4(columns: (
            SIMD4(Float(m.a), Float(m.b), 0, 0),
            SIMD4(Float(m.c), Float(m.d), 0, 0),
            SIMD4(0, 0, 1, 0),
            SIMD4(Float(m.tx), Float(m.ty), 0, 1)
        ))
    }

    /// The place of a row already in the picture's pixels, at a depth of 0.5.
    package static let screenPlace = simd_float4x4(columns: (SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 1, 0), SIMD4(0, 0, 0.5, 1)))
}

/// How one surface is painted in one picture, as the shaders read it: 1024 bytes. Made as it is, it paints a surface
/// in its color and its shade alone: two tones, no smooth, no shine and no pattern.
package struct PaintSurfaceRow {
    package var place = matrix_identity_float4x4
    package var normals = matrix_identity_float4x4
    package var light = SIMD4<Float>(0, 0, 1, 0)
    package var color = SIMD4<Float>(1, 1, 1, 1)
    package var shade = SIMD4<Float>(1, 1, 1, 1)
    package var threshold: Float = 0
    package var depthScale: Float = 0
    package var depthOffset: Float = 0.5
    package var flags: UInt32 = 0
    package var deeper0 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper1 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper2 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper3 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper4 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper5 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper6 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper7 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper8 = SIMD4<Float>(0, 0, 0, 0)
    package var deeper9 = SIMD4<Float>(0, 0, 0, 0)
    package var shine = SIMD4<Float>(0, 0, 0, 0)
    package var pattern0 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern1 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern2 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern3 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern4 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern5 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern6 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern7 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern8 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern9 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern10 = SIMD4<Float>(0, 0, 0, 0)
    package var pattern11 = SIMD4<Float>(0, 0, 0, 0)
    package var tones: UInt32 = 2
    /// Past 1, so no normal reaches it: no shine.
    package var shineEdge: Float = 2
    package var patternKind: UInt32 = 0
    package var patternCount: Float = 0
    package var patternTurn: Float = 0
    /// How far the surface gives against its floor, how high over the floor it bulges and the share of the press it
    /// bulges by there (`SurfacePress`). Zeros press nothing.
    package var press: Float = 0, pressBand: Float = 0, pressShare: Float = 0
    /// Inside masks: their rect in the picture's pixels, its origin and then its size, and where its corner is in the
    /// clip texture, in texels.
    package var clip = SIMD4<Float>(0, 0, 0, 0)
    package var clipAt = SIMD2<Float>(0, 0)
    /// The color the surface's back faces are painted, seen through a hole in it: premultiplied, sRGB-encoded, a byte
    /// a channel with red lowest. 0 paints them as its front is.
    package var inside: UInt32 = 0
    /// 0 where no hollow is toned; else every tone the row holds, `tones` of them stepped through by the light and
    /// the rest stepped on into by how far a sample is sunk under its surface.
    package var hollow: UInt32 = 0
    /// A plane in the surface's own space, after its bones: a sample where `xyz · position + w` is above 0 is not
    /// drawn. Zeros cut nothing.
    package var cut = SIMD4<Float>(0, 0, 0, 0)
    /// The floor the surface is pressed on, in its own space, after its bones: `xyz · position + w` is a point's
    /// height over it.
    package var floor = SIMD4<Float>(0, 0, 0, 0)
    /// Under the lit finish: the sky that fills its side from the light, sRGB-encoded, and in w how much of it does;
    /// the tint its terminator is widened toward, sRGB-encoded, and in w how much; and its highlight's size, 0 to 1,
    /// and strength. Read only where `lit` is set, where `tones` is the bands its light is stepped into, 0 for none,
    /// and `threshold` how soft their edges are, 0 to 1.
    package var sky = SIMD4<Float>(0, 0, 0, 0)
    package var scatter = SIMD4<Float>(0, 0, 0, 0)
    package var highlight = SIMD4<Float>(0, 0, 0, 0)
    /// Under the lit finish: the surface's space to the world for a point, after its bones, where the view is read
    /// from. Identity elsewhere.
    package var world = matrix_identity_float4x4
    /// Under the lit finish: how many fill lights the draw's fill buffer holds for it (`PaintFillLight`); 0 for none.
    package var fills: UInt32 = 0
    /// Under the lit finish: how many panels of the surround ride the fill buffer after the pattern's numbers.
    package var panels: UInt32 = 0
    /// Under the lit finish: its tone curve's shoulder, 0 to 1, laid on once as its color is encoded; 0 lays none.
    package var tone: Float = 0
    /// Toned: how many steps down its ramp every sample starts, held to the last tone the light steps it through.
    package var toneStart: UInt32 = 0
    /// Under the lit finish: its mottle's amount and one over its size, its grain's amount and one over its length,
    /// in the surface's own space at rest; the way its grain runs there, w 0 along its loft; and the noise's seed.
    package var variation = SIMD4<Float>(0, 0, 0, 0)
    package var grainWay = SIMD4<Float>(0, 0, 0, 0)
    package var seed: UInt32 = 0
    /// Under the lit finish: the strength of its tight second highlight, 0 to 1.
    package var wet: Float = 0
    /// In a picture that draws an edge line, the surface's number among its surfaces, from 1 (`SurfacePaint.numbered`);
    /// 0 for every other, so two surfaces' rows join as they always did where no line is drawn.
    package var number: UInt32 = 0
    /// Toned: how many steps deeper a sample is painted where another surface shades it from the light; 0 reads none.
    package var shaded: UInt32 = 0
    /// Under the lit finish: its grazing sheen's tint, sRGB-encoded, and in w how much of it.
    package var sheen = SIMD4<Float>(0, 0, 0, 0)
    /// Under the lit finish: the surface's own space at rest to its member's, by the rest skeleton's place of its part
    /// with every turn none and, for a slab, its place in that part, where a pattern placed in space is read.
    /// Identity elsewhere.
    package var restToMember = matrix_identity_float4x4
    /// Under the lit finish: its pattern's kind (`PatternPaint.Kind`), 0 for none; 0 where it is read in its member's
    /// space, 1 on the surface by its `lay`; its seed; and how many float4s of its numbers the draw's buffer holds after
    /// its fill lights. Then how much of its color is laid on, how far its slope tilts the light and how far it moves
    /// the highlight; and on the surface, its turn's cosine and sine over its scale, which take `lay` to its units.
    package var patternLit: UInt32 = 0
    package var patternPlace: UInt32 = 0
    package var patternSeed: UInt32 = 0
    package var patternWords: UInt32 = 0
    package var patternWeights = SIMD4<Float>(0, 0, 0, 0)
    package var patternLay = SIMD4<Float>(1, 0, 0, 0)
    /// Under the lit finish, the terms the real end needs, each 0 to 1 and 0 for none: how far its highlight is
    /// drawn out across its way (`anisotropy`), how strong its clear coat's highlight is and how broad, and how much its
    /// highlight grows toward grazing by Schlick's Fresnel; then how much of the sky above and the ground below it
    /// reflects, and the angle the light's source subtends, radians, 0 a point.
    package var polish = SIMD4<Float>(0, 0, 0, 0)
    package var mirror = SIMD4<Float>(0, 0, 0, 0)
    /// Under the lit finish: how worn it is where it stands proud and how much grime its hollows hold, 0 to 1, and in y
    /// 1 where `wearColor` is the tone a worn place eases toward, 0 for its own color lifted; and that tone,
    /// sRGB-encoded.
    package var wear = SIMD4<Float>(0, 0, 0, 0)
    package var wearColor = SIMD4<Float>(0, 0, 0, 0)

    package init() {}

    package static let toned: UInt32 = 1
    package static let flat: UInt32 = 2
    package static let art: UInt32 = 4
    package static let smooth: UInt32 = 8
    package static let clipped: UInt32 = 16
    /// Painted in the lit finish: smooth, in linear light, from its one color.
    package static let lit: UInt32 = 32

    /// Sets the deeper tones past the shade, the third onward of a ramp.
    package mutating func setDeeper(_ tones: [SIMD4<Float>]) {
        let t = tones + Array(repeating: SIMD4<Float>(0, 0, 0, 0), count: max(0, 10 - tones.count))
        (deeper0, deeper1, deeper2, deeper3, deeper4) = (t[0], t[1], t[2], t[3], t[4])
        (deeper5, deeper6, deeper7, deeper8, deeper9) = (t[5], t[6], t[7], t[8], t[9])
    }

    /// Sets the pattern's ramp, its color first.
    package mutating func setPattern(_ tones: [SIMD4<Float>]) {
        let t = tones + Array(repeating: SIMD4<Float>(0, 0, 0, 0), count: max(0, 12 - tones.count))
        (pattern0, pattern1, pattern2, pattern3, pattern4, pattern5) = (t[0], t[1], t[2], t[3], t[4], t[5])
        (pattern6, pattern7, pattern8, pattern9, pattern10, pattern11) = (t[6], t[7], t[8], t[9], t[10], t[11])
    }
}

/// A fill light as the lit finish reads it: 32 bytes. `toward` is the unit way toward it in the world and in w how
/// strong it is; `color` its color, sRGB-encoded, and in w the angle its source subtends, radians, 0 a point.
package struct PaintFillLight: Equatable {
    package var toward = SIMD4<Float>(0, 0, 1, 0)
    package var color = SIMD4<Float>(1, 1, 1, 0)

    package init(toward: SIMD4<Float> = SIMD4(0, 0, 1, 0), color: SIMD4<Float> = SIMD4(1, 1, 1, 0)) {
        self.toward = toward
        self.color = color
    }
}

/// What the shaders are told of the picture and the target they paint into: 112 bytes.
package struct PaintFrame {
    package var world: simd_float4x4
    package var size: SIMD2<Float>
    package var by: UInt32
    package var focal: Float = 1
    package var deep: UInt32 = 0
    package var pad0: UInt32 = 0, pad1: UInt32 = 0, pad2: UInt32 = 0
    /// The eye in the world: its point with w 1 under a perspective lens, else the way toward the viewer with w 0,
    /// which is the flat lens's, straight out of the frame.
    package var eye = SIMD4<Float>(0, 0, 1, 0)

    /// A flat picture's world: x, y and w kept, z set to half of w.
    package static let flatWorld = simd_float4x4(columns: (SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 0, 0), SIMD4(0, 0, 0.5, 1)))

    package init(world: simd_float4x4 = PaintFrame.flatWorld, size: SIMD2<Float>, by: UInt32, focal: Float = 1, deep: UInt32 = 0) {
        self.world = world
        self.size = size
        self.by = by
        self.focal = focal
        self.deep = deep
    }
}

/// A vertex of a line widened on screen as the shaders read it: 24 bytes.
package struct PaintLine {
    package var middle: SIMD2<Float>
    package var along: SIMD2<Float>
    package var offset: SIMD2<Float>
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
