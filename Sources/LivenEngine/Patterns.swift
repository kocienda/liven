import simd

/// A pattern as the lit finish paints it (`SurfacePaint.Lit.pattern`): its kind, where it is laid, its seed, how much
/// of its color, slope and gloss is laid on the surface, and its numbers as its kind lays them out, worked out in the
/// fragment at every point painted by the shaders' `Patterns` part (`Shaders.patternMath`). Below about 2 px of the
/// picture each feature is its own mean over the footprint, kept where it lies, so nothing shimmers and a fine row of
/// pores still reads as a band; a feature with no mean of its own fades.
package struct PatternPaint: Equatable {
    /// What is worked out: a log's rings, a stone's veins, a cloth's weave or cells.
    package enum Kind: UInt32 {
        case rings = 1, veins, weave, cells
    }

    package var kind: Kind
    /// True where it is laid on the surface by the mesh's `lay`, turned by `turn` degrees and with its lengths times
    /// `scale`; false where it is a field in the member's space, read where the surface stood at rest.
    package var onSurface: Bool
    package var turn: Double = 0
    package var scale: Double = 1
    package var seed: UInt32
    /// How much of the pattern's color is laid on the surface's, how far its slope tilts the light and how far it
    /// moves the highlight, each from 0, none, to 1.
    package var color: Double = 1
    package var bump: Double = 0
    package var gloss: Double = 0
    /// Its numbers, as its kind lays them out; read by the fragment after the draw's fill lights.
    package var words: [SIMD4<Float>] = []
    /// Whether a weave drawn as threads may be fitted round a closed surface it lies on (`fitted(round:)`); false
    /// where its surface's lay is another's, a shell's.
    package var fits = true
    /// On a fitted surface, the length in px of the surface's own lay that its round is drawn over, a whole count of
    /// the weave's repeats; 0 where it is laid by its lay as it stands.
    package var round: Double = 0

    package init(kind: Kind, onSurface: Bool, seed: UInt32) {
        self.kind = kind
        self.onSurface = onSurface
        self.seed = seed
    }
}

extension PatternPaint {
    /// The pattern fitted round a closed surface whose widest ring is `girth` px of its lay round (`[B11]`): a weave
    /// drawn as threads, laid on the surface unturned or turned half round, is drawn round each ring by the ring's
    /// degrees over a whole count of its repeats, the count that comes nearest the widest ring, so its seam meets on a
    /// whole thread and its warp runs down the surface as the lines of its degrees do. Anything else is as it was.
    package func fitted(round girth: Float?) -> PatternPaint {
        guard fits, kind == .weave, onSurface, words.count >= Shaders.weaveThreadWords, let girth, girth > 0 else { return self }
        let half = (turn / 180).rounded()
        guard abs(turn - half * 180) < 1e-6 else { return self }
        let scale = self.scale > 0 && self.scale.isFinite ? self.scale : 1
        let R = max(Int(words[0].x), 2), pitch = Double(max(words[0].w, 1e-3))
        let repeats = max(1, Int((Double(girth) / (scale * pitch * Double(R))).rounded()))
        var out = self
        out.words[4].z = Float(repeats * R)
        out.round = Double(repeats * R) * pitch * scale
        return out
    }
}

extension Shaders {
    /// The pixels of the picture below which a pattern's feature is gone, and at and above which it is whole; between
    /// them it fades toward its mean.
    package static let patternGone: Float = 2
    package static let patternWhole: Float = 4

    /// The pattern's math in the Metal Shading Language: noise, the footprint's fade, a ramp and a pulse train
    /// integrated over the footprint, and Toksvig's widening of a highlight by a faded bump. It needs nothing but
    /// `metal_stdlib`, so a test compiles it alone beside a kernel and holds `PatternField`, its Swift twin, to it.
    package static let patternMath = """
    // Gradient noise in three dimensions, from about -1 to 1, smooth everywhere and 0 at every lattice point: each
    // corner's gradient picked by a hash of the corner and the seed, blended by the quintic fade. Read in the lit
    // finish alone, in the surface's own space at rest, so it sticks to the surface.
    float3 lit_gradient(int3 c, uint seed) {
        uint h = uint(c.x) * 0x8da6b343u ^ uint(c.y) * 0xd8163841u ^ uint(c.z) * 0xcb1ab31fu ^ seed * 0x165667b1u;
        h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 12; h *= 0x297a2d39u; h ^= h >> 15;
        float a = float(h & 0xffffu) / 65535.0 * 6.2831853;
        float z = float(h >> 16) / 65535.0 * 2.0 - 1.0;
        float r = sqrt(max(1.0 - z * z, 0.0));
        return float3(r * cos(a), r * sin(a), z);
    }

    float lit_noise(float3 p, uint seed) {
        float3 f = floor(p);
        float3 t = p - f;
        int3 c = int3(f);
        float3 u = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
        float n000 = dot(lit_gradient(c, seed), t);
        float n100 = dot(lit_gradient(c + int3(1, 0, 0), seed), t - float3(1, 0, 0));
        float n010 = dot(lit_gradient(c + int3(0, 1, 0), seed), t - float3(0, 1, 0));
        float n110 = dot(lit_gradient(c + int3(1, 1, 0), seed), t - float3(1, 1, 0));
        float n001 = dot(lit_gradient(c + int3(0, 0, 1), seed), t - float3(0, 0, 1));
        float n101 = dot(lit_gradient(c + int3(1, 0, 1), seed), t - float3(1, 0, 1));
        float n011 = dot(lit_gradient(c + int3(0, 1, 1), seed), t - float3(0, 1, 1));
        float n111 = dot(lit_gradient(c + int3(1, 1, 1), seed), t - float3(1, 1, 1));
        float x00 = mix(n000, n100, u.x), x10 = mix(n010, n110, u.x);
        float x01 = mix(n001, n101, u.x), x11 = mix(n011, n111, u.x);
        return 1.7 * mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
    }

    // The share of a feature `size` long that is kept where one pixel of the picture spans `fp` of the same units:
    // whole at \(patternWhole) px and more, none at \(patternGone) px and less, so it fades to its mean below about 2 px.
    float pattern_keep(float size, float fp) {
        return smoothstep(\(patternGone), \(patternWhole), size / max(fp, 1e-20));
    }

    // The noise summed over `octaves`, 1 to 3, each twice as fine and half as strong as the one before, held to about
    // -1 to 1, and each octave kept by how many pixels its lattice cell spans, `fp` the pixel in `p`'s units: an
    // octave past the pixel is dropped for its mean, which is 0.
    float lit_fractal(float3 p, uint seed, uint octaves, float fp) {
        float sum = 0.0, weight = 1.0, total = 0.0;
        for (uint o = 0; o < clamp(octaves, 1u, 3u); o++) {
            float k = pattern_keep(1.0, fp);
            if (k > 0.0) { sum += weight * k * lit_noise(p, seed + o); }
            total += weight;
            weight *= 0.5;
            p *= 2.0;
            fp *= 2.0;
        }
        return sum / total;
    }

    // The integral from below `a` to `x` of a ramp that is 0 below `a`, rises straight to 1 at `b` and holds; a step
    // at `a` where `b` is `a`.
    float pattern_ramp_integral(float x, float a, float b) {
        if (x <= a) { return 0.0; }
        float w = b - a;
        if (x >= b) { return 0.5 * w + (x - b); }
        return 0.5 * (x - a) * (x - a) / max(w, 1e-20);
    }

    // That ramp's mean over a box `fx` wide about `x`: its exact average over the footprint, so an edge is as soft as
    // the pixel and no softer.
    float pattern_ramp(float x, float a, float b, float fx) {
        if (fx <= 1e-6) {
            return b > a ? clamp((x - a) / (b - a), 0.0, 1.0) : (x >= a ? 1.0 : 0.0);
        }
        return (pattern_ramp_integral(x + 0.5 * fx, a, b) - pattern_ramp_integral(x - 0.5 * fx, a, b)) / fx;
    }

    // The integral from 0 to `x` of a train of pulses a period of 1 apart, each `duty` of it wide from its start.
    float pattern_pulses_integral(float x, float duty) {
        float f = floor(x);
        return f * duty + min(x - f, duty);
    }

    // That train's mean over a box `fx` periods wide about `x`: 1 inside a pulse and 0 between, its edges as soft as
    // the pixel, and `duty` once the box spans a period.
    float pattern_pulses(float x, float duty, float fx) {
        if (fx <= 1e-6) { return x - floor(x) < duty ? 1.0 : 0.0; }
        if (fx >= 1.0) { return duty; }
        return (pattern_pulses_integral(x + 0.5 * fx, duty) - pattern_pulses_integral(x - 0.5 * fx, duty)) / fx;
    }

    // A highlight's exponent `e` widened by a faded bump's slope variance, after Toksvig: the mean normal of a bump
    // whose slopes vary by `variance` is 1 over the root of 1 and it long, and the exponent is scaled by it over it and
    // `e` times what it falls short of 1.
    float pattern_toksvig(float e, float variance) {
        float n = rsqrt(1.0 + max(variance, 0.0));
        return e * n / (n + e * (1.0 - n));
    }

    // The shading normal `n` tilted by a height field's slope, in Mikkelsen's surface-gradient form. `slope` is the
    // field's gradient in the pattern's units, height over place; `dpx` and `dpy` are the place's change across one
    // fragment each way, `dwx` and `dwy` the world point's. The height is carried into the world's length by the ratio
    // of the two footprints' areas, so a bump keeps its depth as the thing is scaled. No tangent is stored and no
    // vertex moves, so it holds under bones, morphs and every mesh kind; a place that does not change across the
    // fragment, or a world point that does not, leaves `n` as it was.
    float3 pattern_bumped(float3 n, float3 slope, float3 dpx, float3 dpy, float3 dwx, float3 dwy) {
        float pa = length(cross(dpx, dpy));
        float wa = length(cross(dwx, dwy));
        if (pa <= 1e-24 || wa <= 1e-24) { return n; }
        float3 r1 = cross(dwy, n);
        float3 r2 = cross(n, dwx);
        float det = dot(dwx, r1);
        if (abs(det) <= 1e-24) { return n; }
        float s = sqrt(wa / pa);
        float3 g = s * (dot(slope, dpx) * r1 + dot(slope, dpy) * r2) / det;
        return normalize(n - g);
    }

    // A way along the surface, written in the pattern's units, carried into the world: the fragment's step whose
    // place moves most nearly along `way`, by least squares over the two derivatives, taken as the world point
    // moves by it. A unit vector in the tangent plane; zero where the place does not change or no way is given.
    float3 pattern_way(float3 way, float3 dpx, float3 dpy, float3 dwx, float3 dwy) {
        float a11 = dot(dpx, dpx), a12 = dot(dpx, dpy), a22 = dot(dpy, dpy);
        float det = a11 * a22 - a12 * a12;
        if (det <= 1e-12 * a11 * a22 || det <= 0.0) { return float3(0.0); }
        float b1 = dot(dpx, way), b2 = dot(dpy, way);
        float3 w = ((a22 * b1 - a12 * b2) * dwx + (a11 * b2 - a12 * b1) * dwy) / det;
        float l = length(w);
        return l > 1e-20 ? w / l : float3(0.0);
    }

    // Schlick's Fresnel: the share of light a surface reflects at `c`, the cosine of the angle it is seen at, from
    // `f0` facing it to all of it at grazing.
    float lit_schlick(float f0, float c) {
        float k = 1.0 - clamp(c, 0.0, 1.0);
        float k2 = k * k;
        return f0 + (1.0 - f0) * k2 * k2 * k;
    }

    // Schlick's rise toward grazing over its value facing, `f0` facing and held to `most`: what a highlight is
    // multiplied by as it is seen more edge-on.
    float lit_fresnel_rise(float f0, float c, float most) {
        return min(lit_schlick(f0, c) / f0, most);
    }

    // A highlight's lobe about the half way `h` for the normal `n` at exponent `e`, drawn out across the way `t` by
    // `a`, after Ashikhmin and Shirley: the exponent along `t` kept and the one across it lowered toward a twentieth,
    // so a brushed or fibrous surface's highlight runs across its grain. At `a` 0, or with no way that leaves the
    // normal, it is Blinn's round lobe exactly.
    float lit_lobe(float3 n, float3 h, float3 t, float e, float a) {
        float nh = max(dot(n, h), 0.0);
        if (a <= 0.0) { return pow(nh, e); }
        float3 u = t - n * dot(n, t);
        float lu = length(u);
        if (lu <= 1e-6) { return pow(nh, e); }
        u /= lu;
        float3 b = cross(n, u);
        float hu = dot(h, u), hb = dot(h, b);
        float across = e * (1.0 - 0.95 * clamp(a, 0.0, 1.0));
        float x = (e * hu * hu + across * hb * hb) / max(1.0 - nh * nh, 1e-6);
        return pow(nh, x);
    }

    // A highlight's exponent under a source that subtends `size` radians, and what its peak is multiplied by: a
    // lobe of exponent `e` spreads its half ways by a variance of about 1 / e, and a disc of sources `size` across
    // sends half ways over a disc a quarter of it in radius, whose variance a side is that radius squared over 4,
    // so the two are summed and the exponent read back; the peak falls by the same ratio, so the widened lobe
    // carries the light the point's did. At size 0 the exponent and the peak are what they were exactly.
    float2 lit_sized(float e, float size) {
        if (size <= 0.0) { return float2(e, 1.0); }
        float r = 0.25 * size;
        float wide = 1.0 / (1.0 / max(e, 1e-6) + 0.25 * r * r);
        return float2(wide, wide / max(e, 1e-6));
    }

    // What a polished surface reflects along `r`, a unit way in the world with y up: the sky above the horizon and
    // the ground below it, the horizon blurred over `width` of the way's rise either side.
    float3 lit_reflected(float3 r, float3 sky, float3 ground, float width) {
        return mix(ground, sky, smoothstep(-width, width, r.y));
    }

    // How much of a panel of the surround a polished surface sees along `r`, from 0 to 1: the panel a rectangle about
    // the unit way `f`, `tw` across and `th` up as tangents of its half angles, read on the plane square to `f` with
    // its edges level and plumb (squared to x where `f` is plumb), its edge softened by a share of its lesser side
    // and blurred by `width`, the reflection's own blur; none behind the panel's plane.
    float lit_panel(float3 r, float3 f, float tw, float th, float width) {
        float c = dot(r, f);
        if (c <= 0.0) { return 0.0; }
        float3 right = cross(float3(0.0, 1.0, 0.0), f);
        float lr = length(right);
        right = lr > 1e-4 ? right / lr : float3(1.0, 0.0, 0.0);
        float3 up = cross(f, right);
        float x = abs(dot(r, right)) / c, y = abs(dot(r, up)) / c;
        float s = 0.15 * min(tw, th) + width;
        return (1.0 - smoothstep(tw - s, tw + s, x)) * (1.0 - smoothstep(th - s, th + s, y)) * smoothstep(0.0, 0.05, c);
    }

    // A number from 0 to 1 fixed by a lattice cell, a draw `k` of it and the seed.
    float pattern_hash(int3 c, uint k, uint seed) {
        uint h = uint(c.x) * 0x8da6b343u ^ uint(c.y) * 0xd8163841u ^ uint(c.z) * 0xcb1ab31fu ^ (seed + k * 0x9e3779b9u) * 0x165667b1u;
        h ^= h >> 15; h *= 0x2c1b3c6du; h ^= h >> 12; h *= 0x297a2d39u; h ^= h >> 15;
        return float(h & 0xffffffu) / 16777216.0;
    }

    // The integral from 0 to `x` of a ramp repeated a period of 1 apart, 0 from each period's start to `a`, rising
    // straight to 1 at `b` and holding to the period's end, where it drops at once.
    float pattern_ramps_integral(float x, float a, float b) {
        float f = floor(x);
        return f * (0.5 * (b - a) + (1.0 - b)) + pattern_ramp_integral(x - f, a, b);
    }

    // That repeated ramp's mean over a box `fx` periods wide about `x`: a ring's latewood, darkening slowly or at
    // once from `a` and ending hard at the ring's end, as soft as the pixel and its mean once the box spans a ring.
    // Taken about `x`'s place in its period, so a box far out does not lose its width to the float's rounding.
    float pattern_ramps(float x, float a, float b, float fx) {
        if (fx <= 1e-6) {
            float t = x - floor(x);
            return b > a ? clamp((t - a) / (b - a), 0.0, 1.0) : (t >= a ? 1.0 : 0.0);
        }
        float t = x - floor(x);
        return (pattern_ramps_integral(t + 0.5 * fx, a, b) - pattern_ramps_integral(t - 0.5 * fx, a, b)) / fx;
    }

    // The smooth least of `a` and `b` within `k` of each other, and `h`, the share `a` has in it.
    float pattern_smin(float a, float b, float k, thread float &h) {
        if (k <= 0.0) { h = a < b ? 1.0 : 0.0; return min(a, b); }
        h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
        return mix(b, a, h) - k * h * (1.0 - h);
    }

    // What a kind gives a sample in its own units: its color in linear light, its height's slope, its way along the
    // surface, how far it moves the highlight, the variance of the slope that has faded under the pixel, and how much
    // grazing sheen it adds, a cloth's fuzz.
    struct KindSample {
        float3 color;
        float3 slope;
        float3 way;
        float gloss;
        float variance;
        float sheen;
        // Where the surface's mottle, grain and wear are read, in the kind's own frame, so they follow the pattern:
        // a streak runs along its z where `along` is 1, and along the surface's own grain where it is 0.
        float3 place;
        float along;
    };

    // A log's rings at `p`, a place in its member's space, `fp` px of it a pixel, its numbers `w` laid out as
    // `PatternPaint.Rings` lays them, `count` of them, and `base` the surface's own color in linear light.
    // The trunk's time at a place is its distance from the pith in rings; each knot is a branch from the pith whose
    // own time grows from its `start` by the distance from its axis over its `size`, so it is a cone, and the two are
    // joined by their smooth least, so the trunk's rings flow round the knot, after Larsson et al. A dead knot keeps
    // the radius it had where it died, its rings frozen and a dark ring of bark round it, the trunk's rings abutting
    // it. The fiber runs along the pith, turned square to the time's gradient, so it swirls round a knot.
    KindSample pattern_rings(float3 p, float fp, uint seed, constant float4 *w, uint count, float3 base) {
        KindSample r;
        r.sheen = 0.0;
        float width = max(w[0].w, 1e-3);
        float3 pith = w[0].xyz;
        float3 W = w[1].xyz;
        float spread = w[1].w;
        float3 U = w[2].xyz;
        float lean = w[2].w;
        float bend = w[3].x, late = clamp(w[3].y, 0.0, 1.0), edge = clamp(w[3].z, 0.0, 1.0), sap = w[3].w;
        float3 V = cross(W, U);
        float3 d = p - pith;
        float s = dot(d, W);
        float3 q = d - W * s - U * (lean * s + bend * s * s / \(ringsBow));
        float qx = dot(q, U), qy = dot(q, V);
        float rr = length(q);
        // A taper grows every ring's radius by `taper` px a px along the pith, so a ring is a cone and a face along
        // the pith meets the rings as nested arches, one cathedral. `knotReach`, a knot's `knot_flow`, written,
        // gives the knots their reach in their own sizes and measures each along its own way.
        float taper = w[10].z, knotReach = w[10].w;
        // The rings' waver, an octave a strength, each faded as its lattice nears the pixel.
        float cell = \(ringsWaverCell) * width;
        float3 lp = float3(qx, qy, s * \(ringsWaverAlong)) / cell;
        float wav = 0.0;
        for (uint o = 0; o < 6u; o++) {
            float st = o < 4u ? w[9][o] : w[10][o - 4u];
            if (st > 0.0) { wav += st * pattern_keep(cell, fp) * lit_noise(lp, seed + 31u + o); }
            lp *= 2.0;
            cell *= 0.5;
        }
        float T = (max(rr - taper * s, 0.0) + width * \(ringsWaverDepth) * wav) / width;
        float3 g = (rr > 1e-6 ? q / rr - taper * W : -taper * W) / width;
        float knot = 0.0, heart = 0.0, bark = 0.0, deadShare = 0.0, crack = 0.0;
        float3 fiber = W;
        uint knots = min(uint(w[8].z), 8u);
        for (uint k = 0; k < knots; k++) {
            uint i = \(ringsWords)u + 3u * k;
            if (i + 2u >= count) { break; }
            float size = max(w[i].w, 1e-3);
            float3 D = w[i + 1].xyz;
            float start = w[i + 1].w;
            float dead = w[i + 2].x;
            float check = w[i + 2].y;
            float3 e = p - w[i].xyz;
            float t = dot(e, D);
            if (t <= 0.0) { continue; }
            float3 b3 = e - D * t;
            float rb = length(b3);
            // Measured along its own way, a knot's time is its trunk's at the radius where it stands, so its cone
            // keeps its angle whatever its rise and a face meets it stretched by 1 over the sine between the two.
            // Past its edge, its radius `R` here, its time grows as the trunk's does, a ring a ring's width, so the
            // blend bends the trunk's own rings round it over `knotReach` of its radii into an eye, and the knot's
            // tight rings stay inside its edge.
            float cr = knotReach > 0.0 ? max(sqrt(max(1.0 - dot(D, W) * dot(D, W), 0.0)), \(knotLeastCos)) : 1.0;
            float R = size * max(t - start, 0.0);
            float flow = knotReach > 0.0 ? knotReach * max(R, width) / width : \(knotFlow);
            bool died = dead > 0.0 && rr > dead;
            if (died) {
                float rd = size * max(dead / cr - start, 0.0);
                if (rb >= rd) {
                    bark = max(bark, pattern_ramp(rb, rd, rd, fp) - pattern_ramp(rb, rd + \(knotBark) * width, rd + \(knotBark) * width, fp));
                    continue;
                }
                flow = \(knotDeadFlow);
            }
            float h;
            bool past = knotReach > 0.0 && !died && rb > R;
            float kt = past ? (cr * (start + R / size) + rb - R) / width : cr * (start + rb / size) / width;
            T = pattern_smin(T, kt, flow, h);
            float3 gb = rb > 1e-6 ? (past ? 1.0 : cr / size) * b3 / (rb * width) : float3(0.0);
            g = mix(gb, g, h);
            fiber = mix(D, fiber, h);
            float share = knotReach > 0.0 && !died ? (1.0 - h) * (1.0 - pattern_ramp(rb, R, R, fp)) : 1.0 - h;
            // A check: a split along the trunk's grain through the knot's heart, as wide as a share of a ring.
            float3 nc = cross(D, W);
            float lc = length(nc);
            if (check > 0.0 && lc > 1e-3) {
                float x = dot(b3, nc / lc), hw = \(knotCheckWidth) * width;
                crack = max(crack, check * share * (pattern_ramp(x, -hw, -hw, fp) - pattern_ramp(x, hw, hw, fp)));
            }
            if (share > knot) {
                knot = share;
                heart = share * (1.0 - pattern_ramp(rb, \(knotHeart) * width, 2.0 * \(knotHeart) * width, fp));
                deadShare = died ? share : 0.0;
            }
        }
        float y = T + spread * \(ringsSpread) * lit_noise(float3(T / 3.0, 0.5, 0.5), seed + 17u);
        float fy = fp * length(g);
        // Latewood: from `a` it darkens to its full at `b`, slowly or at once as its edge asks, and ends hard where
        // the next ring's earlywood starts.
        float b = 1.0 - late;
        float a = b - (1.0 - edge) * b;
        float lw = pattern_ramps(y, a, b, fy);
        float mean = 0.5 * (b - a) + (1.0 - b);
        // Its height: latewood stands a little proud of the earlywood planed down beside it.
        float frac = y - floor(y);
        float keepRing = pattern_keep(width, fp);
        float rise = \(ringsRise) * width;
        float steep = max(b - a, max(fy, \(ringsSteepest)));
        r.slope = (frac >= a && frac < b) ? (rise * keepRing / steep) * g : float3(0.0);
        float gl = rise * length(g) / max(b - a, \(ringsSteepest));
        r.variance = gl * gl * (b - a) * (1.0 - keepRing);
        float3 early = w[4].w > 0.0 ? w[4].xyz : base;
        float3 lateColor = w[5].w > 0.0 ? w[5].xyz : base * \(ringsLateShade);
        float3 c = mix(early, lateColor, lw);
        if (sap > 0.0) {
            float3 sapColor = w[6].w > 0.0 ? w[6].xyz : min(early * \(ringsSapLift), float3(1.0));
            c = mix(c, sapColor, pattern_ramp(rr, sap - width, sap + width, fp));
        }
        float theta = atan2(qy, qx) / 6.2831853 + 0.5;
        float pore = 0.0;
        float pc = w[7].x, pl = max(w[7].y, 1e-3), pd = w[7].z;
        if (pc >= 1.0 && pd > 0.0) {
            float ang = theta * floor(pc);
            int3 at = int3(int(floor(y)), int(floor(ang)), int(floor(s / (2.0 * pl))));
            float pr = w[8].w > 0.0 ? 0.5 * w[8].w : max(\(poreWidth) * width, 0.25);
            float f0 = pr / width + pattern_hash(at, 1u, seed) * max(\(poreReach) * b - pr / width, 0.0);
            float dr = (frac - f0) * width;
            float dt = (ang - floor(ang) - 0.2 - 0.6 * pattern_hash(at, 2u, seed)) * 6.2831853 * rr / floor(pc);
            float ds = s - (float(at.z) + 0.25 + 0.5 * pattern_hash(at, 3u, seed)) * 2.0 * pl;
            float dist = sqrt((dr / pr) * (dr / pr) + (dt / pr) * (dt / pr) + (ds / (0.5 * pl)) * (ds / (0.5 * pl)));
            float soft = max(fp / pr, 1e-3);
            float mask = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, dist);
            // Under the pixel a pore is its row's mean kept where the row lies: a darker band in the earlywood where
            // the pores' middles fall, widened by a pore's reach either side, as dark as their share of the wood
            // there, filtered across the ring and the ring's mean once a ring is under the pixel.
            float h = pr / width;
            float span = clamp(\(poreReach) * b - h, 0.01, max(1.0 - 2.0 * h, 0.01));
            float share = clamp(pr * pr * floor(pc) / (6.0 * span * width * max(rr, width)), 0.0, 1.0);
            float row = share * (pattern_ramps(y, 0.0, 2.0 * h, fy) - pattern_ramps(y, span, span + 2.0 * h, fy));
            pore = pd * mix(row, mask, pattern_keep(2.0 * pr, fp));
        }
        float ray = 0.0;
        float rc = w[7].w, rl = max(w[8].x, 1e-3), rd = w[8].y;
        if (rc >= 1.0 && rd > 0.0) {
            float ang = theta * floor(rc);
            int3 at = int3(int(floor(ang)), int(floor(rr / rl)), int(floor(s / rl)));
            float rt = max(\(rayWidth) * width, 0.25);
            float dt = (ang - floor(ang) - 0.2 - 0.6 * pattern_hash(at, 4u, seed)) * 6.2831853 * rr / floor(rc);
            float reach = \(rayReach) * rl * (0.6 + 0.4 * pattern_hash(at, 5u, seed));
            float dr = rr - (float(at.y) + 0.5) * rl;
            float ds = s - (float(at.z) + 0.5) * rl;
            float soft = max(fp, 1e-3);
            float across = 1.0 - smoothstep(rt - soft, rt + soft, abs(dt));
            float outward = 1.0 - smoothstep(reach - soft, reach + soft, abs(dr));
            float tall = 1.0 - smoothstep(\(rayTall) * rl - soft, \(rayTall) * rl + soft, abs(ds));
            // Under the pixel a ray thinner than it is its flake's mean kept where the flake lies, its share round the
            // pith; and once the flake itself is under the pixel, the rays' mean over the whole face.
            float roundShare = clamp(2.0 * rt * floor(rc) / (6.2831853 * max(rr, width)), 0.0, 1.0);
            float covered = roundShare * 2.0 * \(rayReach) * 0.8 * 2.0 * \(rayTall);
            float flake = mix(covered, roundShare * outward * tall, pattern_keep(2.0 * \(rayTall) * rl, fp));
            ray = rd * mix(flake, across * outward * tall, pattern_keep(2.0 * rt, fp));
        }
        // A knot is the branch's own wood, which the trunk's pores and rays do not cross.
        pore *= 1.0 - knot;
        ray *= 1.0 - knot;
        c *= (1.0 - pore) * (1.0 - ray);
        c *= 1.0 - \(knotDark) * knot - \(knotHeartDark) * heart - \(knotDeadDark) * deadShare;
        c *= 1.0 - \(barkDark) * bark;
        c *= 1.0 - \(knotCheckDark) * crack;
        r.color = max(c, float3(0.0));
        r.gloss = 0.5 * (lw - mean) - 0.6 * pore + 0.3 * ray - 0.6 * crack;
        float gg = dot(g, g);
        float3 way = gg > 1e-20 ? fiber - g * (dot(fiber, g) / gg) : fiber;
        float lway = length(way);
        r.way = lway > 1e-6 ? way / lway : W;
        // The noise is read in the log straightened: round the pith at the radius of its ring's time and along it,
        // so a blotch keeps to its ring, flowing with the waver and round a knot, and a streak runs along the fibers.
        float3 radial = rr > 1e-6 ? float3(qx, qy, 0.0) / rr : float3(1.0, 0.0, 0.0);
        r.place = float3(radial.xy * (T * width), s);
        r.along = 1.0;
        return r;
    }

    // A soft line, `c` each side of its middle at full and falling straight to nothing over `s` more, its mean over
    // a box `fx` wide about `x`: a vein's profile, as soft as the pixel and no softer.
    float pattern_band(float x, float c, float s, float fx) {
        return pattern_ramp(x, -c - s, -c, fx) - pattern_ramp(x, c, c + s, fx);
    }

    // A bell `sigma` wide about 0, at 1 in its middle, taken over a box `fx` wide by widening it by the box's own
    // spread and lowering it to keep its area: a vein's cloud, which falls off wide and soft.
    float pattern_bell(float x, float sigma, float fx) {
        float s2 = sigma * sigma + fx * fx / 12.0;
        return sqrt(sigma * sigma / s2) * exp(-0.5 * x * x / s2);
    }

    // A stone's veins at `p`, a place in its member's space, `fp` px of it a pixel, its numbers `w` laid out as
    // `PatternPaint.Veins` lays them, and `base` the surface's own color in linear light. The main veins are sheets
    // square to the way, `veins` of them in every stretch of `spacing` along it, the first in its middle and the rest
    // where the seed puts them, all bent alike by the warp so they braid. A vein's darkness is its distance to its
    // sheet, its width swelling and thinning along it by noise; one lying deeper is softer and lighter. Its cloud is
    // a bell either side, uneven along it. Its veinlets each leave the nearest main vein within an angle of it and
    // reach out to one side, thinning to nothing. Each count's extra features pass a threshold of their own, so
    // fewer veins are always some of more. With `breaks` a vein's strength falls along it by noise, down to gaps;
    // with `bands` the veins and their clouds gather into bands across the warped way, clear stone between, a band
    // clouded toward the vein's color by `band_cloud`.
    KindSample pattern_veins(float3 p, float fp, uint seed, constant float4 *w, uint count, float3 base) {
        KindSample r;
        r.sheen = 0.0;
        float3 N = w[0].xyz;
        float spacing = max(w[0].w, 1e-3);
        float3 U = w[1].xyz;
        float3 V = cross(N, U);
        float width = max(w[1].w, 1e-3);
        float veins = clamp(w[2].x, 0.0, 16.0), swell = max(w[2].y, 0.0), dark = clamp(w[2].z, 0.0, 1.0);
        float veinlets = clamp(w[2].w, 0.0, 64.0);
        float angle = w[3].x, reach = max(w[3].y, 1e-3), cloud = clamp(w[3].z, 0.0, 1.0), cloudSize = max(w[3].w, 1e-3);
        float depth = clamp(w[6].x, 0.0, 1.0);
        float3 ground = w[5].w > 0.0 ? w[5].xyz : base;
        float3 veinColor = w[4].w > 0.0 ? w[4].xyz : ground * \(veinsShade);
        // The warp, an octave a strength, each faded as its lattice nears the pixel.
        float cell = \(veinsWarpCell) * spacing;
        float3 lp = p / cell;
        float warp = 0.0;
        for (uint o = 0; o < 6u; o++) {
            float st = o < 4u ? w[7][o] : w[8][o - 4u];
            if (st > 0.0) { warp += st * pattern_keep(cell, fp) * lit_noise(lp, seed + 41u + o); }
            lp *= 2.0;
            cell *= 0.5;
        }
        float x = dot(p, N) + \(veinsWarpDepth) * spacing * warp;
        // The ground's own soft variation.
        cell = spacing;
        lp = p / cell;
        float gv = 0.0;
        for (uint o = 0; o < 6u; o++) {
            float st = o < 4u ? w[9][o] : w[10][o - 4u];
            if (st > 0.0) { gv += st * pattern_keep(cell, fp) * lit_noise(lp, seed + 61u + o); }
            lp *= 2.0;
            cell *= 0.5;
        }
        float3 stone = ground * max(1.0 + \(veinsGroundDepth) * gv, 0.0);
        // The bands the veins gather into, a share at each place: 1 everywhere with none.
        float breaks = clamp(w[6].y, 0.0, 1.0), bands = max(w[6].z, 0.0), bandCloud = clamp(w[8].z, 0.0, 1.0);
        float inBand = 1.0, bw = 0.0;
        if (bands > 0.0) {
            bw = min(w[6].w > 0.0 ? w[6].w : \(veinsBandShare) * bands, bands);
            float bc = 0.5 * bw * (1.0 - \(veinsBandSoft)), bs = bw * \(veinsBandSoft);
            int b0 = int(floor(x / bands));
            float best = 0.0;
            for (int k = -1; k <= 1; k++) {
                int b = b0 + k;
                float off = 0.5 + \(veinsBandJitter) * (pattern_hash(int3(b, 0, 0), 16u, seed) - 0.5);
                best = max(best, pattern_band(x - (float(b) + off) * bands, bc, bs, fp));
            }
            inBand = mix(bw / bands, best, pattern_keep(bands, fp));
        }
        uint n = uint(ceil(veins));
        float sigma = 0.5 * cloudSize;
        float lineReach = width * (1.0 + \(veinsSwellDepth) * swell) + fp;
        float far = max(lineReach, cloud > 0.0 ? 3.0 * sigma : 0.0);
        int span = clamp(int(ceil(far / spacing)), 1, 2);
        int m0 = int(floor(x / spacing));
        float line = 1.0, clear = 1.0, slopeN = 0.0, variance = 0.0, lineMean = 0.0, cloudMean = 0.0;
        float near = 1e30, x0 = 0.0, npres = 0.0;
        int nm = 0;
        uint nj = 0u;
        for (uint j = 0; j < n; j++) {
            float pres = clamp(veins - float(j), 0.0, 1.0) * inBand;
            // How whole the vein is here: its noise along it past a threshold, its mean below the pixel.
            float brk = 1.0;
            if (breaks > 0.0) {
                float bcell = \(veinsBreakCell) * spacing;
                float h = 0.5 + 0.5 * lit_noise(p / bcell, seed + 111u + j);
                brk = mix(1.0, mix(\(veinsBreakMean), smoothstep(\(veinsBreakLow), \(veinsBreakHigh), h), pattern_keep(bcell, fp)), breaks);
            }
            lineMean += pres * brk * dark * (1.0 - 0.5 * \(veinsDeepLight) * depth) * (1.0 - 0.5 * \(veinsCloudLine) * cloud) * width / spacing;
            cloudMean += pres * cloud * sigma * 2.5066283 / spacing;
            for (int k = -span; k <= span; k++) {
                int m = m0 + k;
                int3 id = int3(m, int(j), 0);
                float off = j == 0u ? 0.5 : pattern_hash(id, 7u, seed);
                float dx = x - (float(m) + off) * spacing;
                float ad = abs(dx);
                float hd = depth * pattern_hash(id, 8u, seed);
                float hc = pattern_hash(id, 9u, seed);
                if (ad < near) { near = ad; x0 = dx; nm = m; nj = j; npres = pres; }
                if (ad < lineReach) {
                    float wv = width;
                    if (swell > 0.0) {
                        wv = width * max(1.0 + \(veinsSwellDepth) * swell * lit_noise(p / (\(veinsSwellCell) * width), seed + 71u + j), 0.1);
                    }
                    float soft = \(veinsSoft) + (1.0 - \(veinsSoft)) * hd;
                    float c = 0.5 * wv * (1.0 - soft), s = wv * soft;
                    float strength = pres * brk * dark * (1.0 - \(veinsDeepLight) * hd) * (1.0 - \(veinsCloudLine) * cloud * hc);
                    line *= 1.0 - strength * pattern_band(dx, c, s, fp);
                    // A vein lies a little below the polish beside it, so its slope runs out of it on both sides.
                    float kv = pattern_keep(wv, fp);
                    float g = \(veinsRise) * width / max(s, 1e-3);
                    if (ad > c && ad < c + s) { slopeN += (dx > 0.0 ? g : -g) * kv * strength; }
                    variance += g * g * (2.0 * s / spacing) * (1.0 - kv) * strength;
                }
                if (cloud > 0.0 && ad < 3.0 * sigma) {
                    float along = max(1.0 + \(veinsCloudWaver) * lit_noise(p / (\(veinsCloudCell) * cloudSize), seed + 91u + j), 0.0);
                    clear *= 1.0 - min(cloud * (0.5 + hc) * along * pres * pattern_bell(dx, sigma, fp), 1.0);
                }
            }
        }
        // The veinlets of the nearest main vein: each a tilted sheet leaving it along a line through a point on it,
        // reaching out to one side as far as its reach and thinning to nothing there, laid in cells on the sheet
        // long enough to hold the longest. Under the pixel they are their mean kept where they lie: a cloud beside
        // the vein, as dark as their share of the stone at that distance from it, fading out at their reach.
        float lets = 1.0;
        float tilt = max(0.5 * angle, \(veinletLeast));
        if (veinlets > 0.0 && npres > 0.0 && angle > 0.0 && abs(x0) < reach) {
            float C = min(reach / tan(tilt), \(veinletLongest) * reach);
            float vw = \(veinletWidth) * width;
            float o = abs(x0) / reach;
            float m = max(0.5, o);
            float fall = 2.0 * ((1.0 - m) + o * log(m));
            float th0 = max(0.75 * angle, \(veinletLeast));
            float letsCloud = min(veinlets * npres * dark * 0.4 * vw * fall / (C * sin(th0)), 1.0);
            float keepLets = pattern_keep(2.0 * vw, fp);
            float detail = 1.0;
            float pu = dot(p, U), pv = dot(p, V);
            int2 c0 = int2(int(floor(pu / C)), int(floor(pv / C)));
            // Drawn one by one only where they are not wholly their mean.
            uint nk = keepLets > 0.0 ? uint(ceil(veinlets)) : 0u;
            for (int a = -1; a <= 1; a++) {
                for (int b = -1; b <= 1; b++) {
                    int2 cc = c0 + int2(a, b);
                    for (uint k = 0; k < nk; k++) {
                        float pres = clamp(veinlets - float(k), 0.0, 1.0) * npres;
                        int3 id = int3(cc.x + 4099 * nm, cc.y + 3001 * int(nj), int(k));
                        float th = max((0.5 + 0.5 * pattern_hash(id, 13u, seed)) * angle, \(veinletLeast));
                        float side = pattern_hash(id, 14u, seed) < 0.5 ? -1.0 : 1.0;
                        float out = side * x0;
                        float rk = reach * (0.5 + 0.5 * pattern_hash(id, 15u, seed));
                        if (out <= 0.0 || out >= rk) { continue; }
                        float phi = pattern_hash(id, 12u, seed) * 6.2831853;
                        float3 ax = cos(phi) * U + sin(phi) * V;
                        float3 B = cross(N, ax);
                        float3 cp = (float(cc.x) + 0.25 + 0.5 * pattern_hash(id, 10u, seed)) * C * U
                                  + (float(cc.y) + 0.25 + 0.5 * pattern_hash(id, 11u, seed)) * C * V;
                        float t = dot(p - cp, B);
                        float lk = min(rk / tan(th), C);
                        if (t < 0.0 || t > lk) { continue; }
                        float side2 = abs(dot(p - cp, ax));
                        if (side2 >= 0.5 * C) { continue; }
                        float xk = out * cos(th) - t * sin(th);
                        float wk = vw * (1.0 - out / rk);
                        float ends = 1.0 - smoothstep(0.3 * C, 0.5 * C, side2);
                        detail *= 1.0 - pres * dark * ends * pattern_band(xk, 0.25 * wk, 0.5 * wk, fp);
                    }
                }
            }
            lets = mix(1.0 - letsCloud, detail, keepLets);
        }
        // Below a pixel a stretch of `spacing`, the veins and their clouds are their mean.
        float keepAll = pattern_keep(spacing, fp);
        float vl = mix(min(lineMean, 1.0), 1.0 - line * lets, keepAll);
        float cl = mix(min(cloudMean, 1.0), 1.0 - clear, keepAll);
        if (bands > 0.0 && bandCloud > 0.0) {
            float bcell = \(veinsCloudCell) * bw;
            float along = max(1.0 + \(veinsCloudWaver) * pattern_keep(bcell, fp) * lit_noise(p / bcell, seed + 131u), 0.0);
            cl = 1.0 - (1.0 - cl) * (1.0 - min(bandCloud * inBand * along, 1.0));
        }
        float3 col = mix(stone, veinColor, \(veinsCloudShade) * cl);
        col = mix(col, veinColor, vl);
        r.color = max(col, float3(0.0));
        r.slope = slopeN * keepAll * N;
        r.variance = variance * keepAll;
        r.gloss = -\(veinsDull) * vl;
        r.way = float3(0.0);
        // The noise is read with the sheets bent by the warp, a streak running within a sheet.
        r.place = float3(x, dot(p, U), dot(p, V));
        r.along = 1.0;
        return r;
    }

    // Whether the warp is up at cell (`i`, `j`) of a weave whose repeat is `R` and whose rule is `a` and `b`: up where
    // a i - b j, taken round the repeat, is short of its last, so it floats over R - 1 picks and under one. Plain is
    // R 2; a twill is R its count and one, its line's angle by `a` and `b`; a satin's `b` scatters its one down cell.
    bool pattern_warp_up(int i, int j, int R, int a, int b) {
        int n = (a * i - b * j) % R;
        if (n < 0) { n += R; }
        return n < R - 1;
    }

    // The way a weave's rib runs on the cloth: along the line of cells where a i - b j holds, the diagonal a twill's
    // floats step along; none for a plain weave, which has no rib.
    float3 pattern_rib_way(int R, int a, int b) {
        if (R < 3) { return float3(0.0); }
        float3 v = float3(float(b), float(a), 0.0);
        float l = length(v);
        return l > 1e-6 ? v / l : float3(0.0);
    }

    // How far a thread's end dips under the one it crosses at `t`, 0 to 1 along its cell, where `low` and `high` say
    // whether the thread runs on past each end: its rise, and its change along the cell.
    float2 pattern_dip(float t, bool low, bool high) {
        float d = \(weaveDip);
        float x0 = clamp(t / d, 0.0, 1.0), x1 = clamp((1.0 - t) / d, 0.0, 1.0);
        float e0 = low ? 1.0 : x0 * x0 * (3.0 - 2.0 * x0), e1 = high ? 1.0 : x1 * x1 * (3.0 - 2.0 * x1);
        float d0 = low ? 0.0 : 6.0 * x0 * (1.0 - x0) / d, d1 = high ? 0.0 : -6.0 * x1 * (1.0 - x1) / d;
        return float2(e0 * e1, d0 * e1 + e0 * d1);
    }

    // `k` taken round `n`, from 0 to n - 1 whatever its sign.
    int pattern_wrap(int k, int n) {
        int m = k % n;
        return m < 0 ? m + n : m;
    }

    // How far a float's end dips under the thread it passes beneath at `t`, 0 to 1 along it, dipping over `d` of it at
    // each end: its rise, and its change along it.
    float2 pattern_float_dip(float t, float d) {
        float x0 = clamp(t / d, 0.0, 1.0), x1 = clamp((1.0 - t) / d, 0.0, 1.0);
        float e0 = x0 * x0 * (3.0 - 2.0 * x0), e1 = x1 * x1 * (3.0 - 2.0 * x1);
        float d0 = 6.0 * x0 * (1.0 - x0) / d, d1 = -6.0 * x1 * (1.0 - x1) / d;
        return float2(e0 * e1, d0 * e1 + e0 * d1);
    }

    // A twill or a satin drawn as threads (`[B11]`), its numbers `w` as `PatternPaint.Weave` lays them out with
    // `drawn = "threads"`. The warp runs along y, a thread every `pitch` across x, and the weft along x, a pick every
    // `L` down y, so a twill's line runs at its written angle by the pick's length and steps one pick a thread: each
    // warp floats over R - 1 picks, round across itself and dipping at both its ends, and under one, its dip `binv`
    // times its thread taken round R, where the weft shows as a fleck, hidden under the warp beside it by a share the
    // seed picks for each dip. A twill's rib is a feature of its own, a ridge across its line, lighter on its crest
    // and darker in its groove, kept at its own width once its threads are under the pixel. Round a fitted surface the
    // threads are counted round `Nx`, so its seam meets on a whole thread. Below the pixel the threads are their mean:
    // the warp's share in its color, the dips' in the weft's as much as shows of it and the rest in the warp's side.
    KindSample pattern_weave_threads(float3 p, float fp, uint seed, constant float4 *w, float3 base) {
        KindSample r;
        int R = max(int(w[0].x), 3);
        float pitch = max(w[0].w, 1e-3), L = max(w[4].x, 1e-3);
        int binv = int(w[4].y), Nx = int(w[4].z);
        float flecks = clamp(w[4].w, 0.0, 1.0), rib = clamp(w[5].x, 0.0, 1.0);
        float3 warpColor = w[1].w > 0.0 ? w[1].xyz : base;
        float3 weftColor = w[2].w > 0.0 ? w[2].xyz : base * \(weaveWeftShade);
        float profile = clamp(w[3].x, 0.0, 1.0), slubs = clamp(w[3].y, 0.0, 1.0);
        float streaks = clamp(w[3].z, 0.0, 1.0), fuzz = clamp(w[3].w, 0.0, 1.0);
        float edge = \(weaveEdge) * profile;
        float fR = float(R);
        float share = (fR - 1.0) / fR;
        float shown = 1.0 - 0.5 * flecks;
        float3 side = warpColor * (1.0 - edge);
        float3 mean = share * warpColor * (1.0 - edge / 3.0) + (1.0 - share) * mix(side, weftColor * (1.0 - edge / 3.0), shown * (1.0 - \(weaveDip)));
        float gx = p.x / pitch, fy = p.y / L;
        int i = int(floor(gx));
        int iw = Nx > 0 ? pattern_wrap(i, Nx) : i;
        int jd = pattern_wrap(binv * (iw - (R - 1)), R);
        float m = fy - float(jd) - 1.0;
        m -= fR * floor(m / fR);
        bool warp = m < fR - 1.0;
        float u = gx - float(i) - 0.5;
        float3 detail;
        float2 slope;
        if (warp) {
            float sl = slubs > 0.0 ? lit_noise(float3(float(iw) * 0.731 + 0.3, p.y / (\(weaveSlubCell) * pitch), 1.5), seed + 111u) : 0.0;
            float3 top = warpColor;
            if (streaks > 0.0) {
                top *= max(1.0 + \(weaveStreak) * streaks * lit_noise(float3(float(iw) * 0.618 + 0.5, p.y / (\(weaveStreakCell) * pitch), 0.5), seed + 101u), 0.0);
            }
            detail = top * (1.0 - edge * 4.0 * u * u) * max(1.0 + \(weaveSlubLift) * slubs * sl, 0.0);
            float A = \(weaveRise) * pitch * profile * max(1.0 + \(weaveSlubRise) * slubs * sl, 0.0);
            float run = (fR - 1.0) * L;
            float2 e = pattern_float_dip(m / (fR - 1.0), min(\(weaveDip) / (fR - 1.0), 0.5));
            slope = float2(-A * 3.14159265 * sin(3.14159265 * u) * e.x / pitch, A * cos(3.14159265 * u) * e.y / run);
        } else {
            float v = m - (fR - 1.0) - 0.5;
            int jp = int(floor(fy));
            float hidden = flecks * pattern_hash(int3(iw, jp, 7), 0u, seed + 151u);
            float3 weft = weftColor * (1.0 - edge * 4.0 * v * v);
            float2 e = pattern_dip(gx - float(i), false, false);
            detail = mix(side, weft, e.x * (1.0 - hidden));
            float A = \(weaveRise) * L * profile * (1.0 - hidden);
            slope = float2(A * cos(3.14159265 * v) * e.y / pitch, -A * 3.14159265 * sin(3.14159265 * v) * e.x / L);
        }
        float keep = pattern_keep(pitch, fp);
        float3 color = mix(mean, detail, keep * (1.0 - \(weaveFuzzSoft) * fuzz));
        float g = \(weaveRise) * profile * 3.14159265;
        r.variance = (1.0 - keep) * 0.5 * g * g;
        r.slope = keep * float3(slope, 0.0);
        // The rib, a twill's alone: its phase across the line the dips run along, its groove where they lie.
        float3 ribWay = float3(0.0);
        if (rib > 0.0 && (binv == 1 || binv == -1)) {
            float gxp = 1.0 / (fR * pitch), gyp = 1.0 / (fR * L);
            float across = sqrt(gxp * gxp + gyp * gyp);
            float keepRib = pattern_keep(1.0 / across, fp);
            float phase = (fy - float(binv) * gx) / fR - (binv > 0 ? 1.0 / fR : 0.0);
            float c = cos(6.28318531 * phase), s = sin(6.28318531 * phase);
            color *= max(1.0 - \(weaveRibShade) * rib * c * keepRib, 0.0);
            float Ar = \(weaveRibRise) * pitch * rib;
            r.slope += keepRib * Ar * 6.28318531 * s * float3(-float(binv) * gxp, gyp, 0.0);
            float gr = Ar * 6.28318531 * across;
            r.variance += (1.0 - keepRib) * 0.5 * gr * gr;
            ribWay = normalize(float3(pitch, float(binv) * L, 0.0));
        }
        r.color = max(color, float3(0.0));
        r.way = keep >= 1.0 ? (warp ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0)) : ribWay;
        r.gloss = 0.0;
        r.place = float3(p.x, 0.0, p.y);
        r.along = 1.0;
        r.sheen = \(weaveFuzzSheen) * fuzz;
        return r;
    }

    // A cloth's weave at `p`, a place on its surface in px (its `lay` turned and scaled, or in space its x and y),
    // `fp` px of it a pixel, its numbers `w` laid out as `PatternPaint.Weave` lays them, and `base` the surface's own
    // color in linear light. The warp runs along y, a thread every `pitch` across x, the weft along x; at each cell
    // the thread on top shows, standing round across itself and dipping at each end where it passes under, darker at
    // its sides. Slubs thicken and lighten a thread along its length and dye streaks run down the warp, each varying
    // about its mean. Below the pixel the weave is its exact mean: the warp's share of the cells in its color, the
    // rest in the weft's, darkened by the sides' mean; its fuzz softens it and adds a grazing sheen.
    KindSample pattern_weave(float3 p, float fp, uint seed, constant float4 *w, uint count, float3 base) {
        if (count >= \(weaveThreadWords)u && int(w[0].x) >= 3) { return pattern_weave_threads(p, fp, seed, w, base); }
        KindSample r;
        int R = max(int(w[0].x), 2), a = int(w[0].y), b = int(w[0].z);
        int Nx = count >= \(weaveThreadWords)u ? int(w[4].z) : 0;
        float pitch = max(w[0].w, 1e-3);
        float3 warpColor = w[1].w > 0.0 ? w[1].xyz : base;
        float3 weftColor = w[2].w > 0.0 ? w[2].xyz : base * \(weaveWeftShade);
        float profile = clamp(w[3].x, 0.0, 1.0), slubs = clamp(w[3].y, 0.0, 1.0);
        float streaks = clamp(w[3].z, 0.0, 1.0), fuzz = clamp(w[3].w, 0.0, 1.0);
        float edge = \(weaveEdge) * profile;
        float share = float(R - 1) / float(R);
        float3 mean = (share * warpColor + (1.0 - share) * weftColor) * (1.0 - edge / 3.0);
        float gx = p.x / pitch, gy = p.y / pitch;
        int i = int(floor(gx)), j = int(floor(gy));
        bool warp = pattern_warp_up(i, j, R, a, b);
        // Across the thread on top, from -0.5 to 0.5, and along its cell, 0 to 1; whether it runs on past each end.
        float u, t, along;
        int strand;
        bool low, high;
        if (warp) {
            u = gx - float(i) - 0.5;
            t = gy - float(j);
            along = p.y;
            strand = Nx > 0 ? pattern_wrap(i, Nx) : i;
            low = pattern_warp_up(i, j - 1, R, a, b);
            high = pattern_warp_up(i, j + 1, R, a, b);
        } else {
            u = gy - float(j) - 0.5;
            t = gx - float(i);
            along = p.x;
            strand = j;
            low = !pattern_warp_up(i - 1, j, R, a, b);
            high = !pattern_warp_up(i + 1, j, R, a, b);
        }
        float sl = slubs > 0.0 ? lit_noise(float3(float(strand) * 0.731 + 0.3, along / (\(weaveSlubCell) * pitch), warp ? 1.5 : 2.5), seed + 111u) : 0.0;
        float3 top = warp ? warpColor : weftColor;
        if (warp && streaks > 0.0) {
            top *= max(1.0 + \(weaveStreak) * streaks * lit_noise(float3(float(strand) * 0.618 + 0.5, p.y / (\(weaveStreakCell) * pitch), 0.5), seed + 101u), 0.0);
        }
        float3 detail = top * (1.0 - edge * 4.0 * u * u) * max(1.0 + \(weaveSlubLift) * slubs * sl, 0.0);
        float keep = pattern_keep(pitch, fp);
        r.color = max(mix(mean, detail, keep * (1.0 - \(weaveFuzzSoft) * fuzz)), float3(0.0));
        // The thread's height, round across it and dipping at its ends: its slope across and along, in px over px.
        float A = \(weaveRise) * pitch * profile * max(1.0 + \(weaveSlubRise) * slubs * sl, 0.0);
        float2 e = pattern_dip(t, low, high);
        float c = cos(3.14159265 * u), s = sin(3.14159265 * u);
        float across = -A * 3.14159265 * s * e.x / pitch, run = A * c * e.y / pitch;
        r.slope = keep * (warp ? float3(across, run, 0.0) : float3(run, across, 0.0));
        float g = \(weaveRise) * profile * 3.14159265;
        r.variance = (1.0 - keep) * 0.5 * g * g;
        // A whole thread's way is its own; under the pixel the weave keeps its rib's, so a twill's diagonal sheen
        // outlives its threads.
        r.way = keep >= 1.0 ? (warp ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0)) : pattern_rib_way(R, a, b);
        r.gloss = 0.0;
        // The noise is read on the cloth, a streak running down the warp.
        r.place = float3(p.x, 0.0, p.y);
        r.along = 1.0;
        r.sheen = \(weaveFuzzSheen) * fuzz;
        return r;
    }

    // A cell's seed in lattice cell `c`: its middle moved by up to half a cell each way by `jitter`.
    float3 pattern_cell_seed(int3 c, float jitter, uint seed) {
        float3 h = float3(pattern_hash(c, 0u, seed), pattern_hash(c, 1u, seed), pattern_hash(c, 2u, seed));
        return float3(c) + 0.5 + jitter * (h - 0.5);
    }

    // Worley's cells at `p`, a place in the member's space or on the surface in px, `fp` px of it a pixel, its numbers
    // `w` laid out as `PatternPaint.Cells` lays them, and `base` the surface's own color in linear light. Each cell is
    // the place nearer its seed than any other's, a seed a lattice cell of `size`, and takes one color of the palette
    // by its shares; it stands as a low dome, its height falling with the square of the distance from its seed, so
    // two cells meet at one height, and where cells meet a crease `crease_width` px wide is sunk and darkened, its
    // share integrated over the footprint across the border. Below the pixel the cells are their mean: the palette's
    // colors by their shares, darkened by the crease's share of the surface, which is the borders' area a volume
    // times the crease's width.
    KindSample pattern_cells(float3 p, float fp, uint seed, constant float4 *w, uint count, float3 base) {
        KindSample r;
        r.sheen = 0.0;
        r.way = float3(0.0);
        float size = max(w[0].x, 1e-3), jitter = clamp(w[0].y, 0.0, 1.0);
        float crease = clamp(w[0].z, 0.0, 1.0), cw = max(w[0].w, 1e-3);
        float3 c1 = w[1].w > 0.0 ? w[1].xyz : base;
        float3 c2 = w[2].w > 0.0 ? w[2].xyz : base * \(cellsShades[0]);
        float3 c3 = w[3].w > 0.0 ? w[3].xyz : base * \(cellsShades[1]);
        float3 c4 = w[4].w > 0.0 ? w[4].xyz : base * \(cellsShades[2]);
        float4 sh = max(w[5], float4(0.0));
        float total = sh.x + sh.y + sh.z + sh.w;
        if (total <= 0.0) { sh = float4(1.0, 0.0, 0.0, 0.0); total = 1.0; }
        float3 g = p / size;
        // The seeds of the four lattice cells each way nearest the place, two either side of it: the nearest seed
        // is among them, and so is every seed whose border with it lies nearest the place.
        float3 fl = floor(g);
        int3 lo = int3(fl) + int3(select(int3(-1), int3(-2), g - fl < 0.5));
        float3 seeds[64];
        float best = 1e20;
        int nearest = 0;
        for (int k = 0; k < 64; k++) {
            int3 c = lo + int3(k & 3, (k >> 2) & 3, k >> 4);
            seeds[k] = pattern_cell_seed(c, jitter, seed);
            float3 d = g - seeds[k];
            float dd = dot(d, d);
            if (dd < best) { best = dd; nearest = k; }
        }
        int3 bc = lo + int3(nearest & 3, (nearest >> 2) & 3, nearest >> 4);
        float3 bp = seeds[nearest];
        // The distance to the nearest border, in cells: the least over the other seeds of the distance to the plane
        // halfway between the two, and that plane's way out.
        float e = 1e20;
        float3 en = float3(0.0);
        for (int k = 0; k < 64; k++) {
            if (k == nearest) { continue; }
            float3 between = seeds[k] - bp;
            float l = length(between);
            if (l < 1e-6) { continue; }
            float3 n = between / l;
            float de = dot(0.5 * (bp + seeds[k]) - g, n);
            if (de < e) { e = de; en = n; }
        }
        float h = pattern_hash(bc, 3u, seed) * total;
        float3 cell = h < sh.x ? c1 : h < sh.x + sh.y ? c2 : h < sh.x + sh.y + sh.z ? c3 : c4;
        float3 palette = (sh.x * c1 + sh.y * c2 + sh.z * c3 + sh.w * c4) / total;
        float dark = \(cellsCreaseDark) * crease;
        float grooveMean = crease > 0.0 ? 1.0 - exp(-\(cellsBorder) * cw / size) : 0.0;
        float groove = crease > 0.0 ? 1.0 - pattern_ramp(e * size, 0.0, cw, fp) : 0.0;
        float keep = pattern_keep(size, fp);
        float keepCrease = keep * pattern_keep(cw, fp);
        float3 mean = palette * (1.0 - dark * grooveMean);
        float3 detail = cell * (1.0 - dark * groove);
        r.color = max(mix(mean, detail, keep), float3(0.0));
        float inGroove = crease > 0.0 && e * size < cw ? 1.0 : 0.0;
        r.slope = -keep * \(cellsRise) * 8.0 * (g - bp) - keepCrease * inGroove * \(cellsCreaseDepth) * crease * en;
        float cs = \(cellsCreaseDepth) * crease;
        r.variance = (1.0 - keep) * \(cellsDomeSpread) * \(cellsRise) * \(cellsRise) + (1.0 - keepCrease) * grooveMean * cs * cs;
        r.gloss = -\(cellsCreaseDull) * crease * mix(grooveMean, groove, keep);
        // Cells have no way of their own: the noise is read where they are, a streak along the surface's grain.
        r.place = p;
        r.along = 0.0;
        return r;
    }

    // Wear at a sample, as shares from 0 to 1 at `wear` 1: how worn it is, where it stands proud, its mean curvature
    // `bend` at rest, 1 over px, past what a rounded edge \(wearRadius) px across reaches; and how much grime it holds,
    // where its `open` share of the hemisphere is low. Each is broken up by `n`, the wear's noise from -1 to 1, the
    // grime the other way, so a worn edge is patchy and a hollow's grime pools in blots.
    float2 pattern_wear(float bend, float open, float n, float wear) {
        float w = clamp(wear, 0.0, 1.0);
        float proud = max(bend, 0.0) * \(wearRadius) * (1.0 + \(wearBreak) * n);
        float hollow = (1.0 - clamp(open, 0.0, 1.0)) * \(grimeGain) * (1.0 - \(wearBreak) * n);
        return w * float2(smoothstep(0.3, 0.7, proud), smoothstep(0.3, 0.7, hollow));
    }
    """

    /// A ring's pith bows by `bend` times its distance along it squared over this, px.
    package static let ringsBow: Float = 2000
    /// The waver's coarsest lattice cell across the pith, in rings, and how far it is drawn out along it.
    package static let ringsWaverCell: Float = 8
    package static let ringsWaverAlong: Float = 0.1
    /// How far, in rings, the waver at full strength moves a ring.
    package static let ringsWaverDepth: Float = 1
    /// How far, in rings, `spread` at 1 moves a ring's edge from where even widths would put it.
    package static let ringsSpread: Float = 0.35
    /// How far latewood stands proud of the earlywood, a share of a ring's width, and the steepest its edge is
    /// taken as for the slope, a share of a ring.
    package static let ringsRise: Float = 0.05
    package static let ringsSteepest: Float = 0.05
    /// Latewood's color where none is written, the surface's own times this; sapwood's, earlywood's times this.
    package static let ringsLateShade: Float = 0.45
    package static let ringsSapLift: Float = 1.25
    /// A pore's half width, a share of a ring, and how far into the earlywood they lie, a share of it.
    package static let poreWidth: Float = 0.12
    package static let poreReach: Float = 0.7
    /// A ray's half thickness, a share of a ring; how far it reaches either way, a share of `ray_length`, and how far
    /// along the pith.
    package static let rayWidth: Float = 0.1
    package static let rayReach: Float = 0.4
    package static let rayTall: Float = 0.3
    /// How far, in rings, a live knot's rings and a dead one's are blended with the trunk's.
    package static let knotFlow: Float = 2
    package static let knotDeadFlow: Float = 0.1
    /// A knot's heart, a share of a ring, and how much a knot, its heart, a dead knot and its bark darken.
    package static let knotHeart: Float = 0.4
    package static let knotBark: Float = 0.3
    package static let knotDark: Float = 0.25
    package static let knotHeartDark: Float = 0.3
    package static let knotDeadDark: Float = 0.2
    /// The least cosine a knot's rise is measured by, so one rising nearly along the pith keeps a cone; a check's half
    /// width, a share of a ring, and how much it darkens.
    package static let knotLeastCos: Float = 0.1
    package static let knotCheckWidth: Float = 0.1
    package static let knotCheckDark: Float = 0.6
    package static let barkDark: Float = 0.7
    /// The words a rings pattern holds before its knots, three a knot after them.
    package static let ringsWords = 11
    /// A vein's color where none is written, the ground's times this.
    package static let veinsShade: Float = 0.3
    /// The warp's coarsest lattice cell, a share of `spacing`, and how far, in spacings, it bends a sheet at full.
    package static let veinsWarpCell: Float = 1.5
    package static let veinsWarpDepth: Float = 0.5
    /// How far the ground's variation at full moves its color, a share of it.
    package static let veinsGroundDepth: Float = 0.12
    /// How far `swell` at 1 moves a vein's width, a share of it, and the lattice it swells along, in widths.
    package static let veinsSwellDepth: Float = 0.8
    package static let veinsSwellCell: Float = 12
    /// The share of a vein's width that is its soft side, and how much lighter one lying deepest is.
    package static let veinsSoft: Float = 0.4
    package static let veinsDeepLight: Float = 0.6
    /// How much of a vein's line its cloud takes at full, so some veins are nearly all cloud.
    package static let veinsCloudLine: Float = 0.7
    /// How far a cloud's strength wavers along its vein, the lattice it wavers on in cloud sizes, and how far it moves
    /// the stone toward the vein's color.
    package static let veinsCloudWaver: Float = 0.6
    package static let veinsCloudCell: Float = 3
    package static let veinsCloudShade: Float = 0.35
    /// How far a vein lies below the polish, a share of its width, and how much duller it is.
    package static let veinsRise: Float = 0.02
    package static let veinsDull: Float = 0.4
    /// A veinlet's width, a share of a main vein's; the least it turns from its vein, radians; and the longest its
    /// cell is, in reaches.
    package static let veinletWidth: Float = 0.35
    package static let veinletLeast: Float = 0.035
    package static let veinletLongest: Float = 20
    /// A vein's breaks: the lattice its strength wavers on, a share of `spacing`; the noise's span, from 0 to 1, over
    /// which it comes from a gap to whole; and its whole strength's mean, which it is below the pixel.
    package static let veinsBreakCell: Float = 0.4
    package static let veinsBreakLow: Float = 0.42
    package static let veinsBreakHigh: Float = 0.55
    package static let veinsBreakMean: Float = 0.6
    /// A band's width where none is written, a share of the stretch between bands; the share of its width that is
    /// its soft side; and how far its middle strays from the stretch's middle, a share of the stretch.
    package static let veinsBandShare: Float = 0.35
    package static let veinsBandSoft: Float = 0.4
    package static let veinsBandJitter: Float = 0.3
    /// The words a veins pattern holds.
    package static let veinsWords = 11
    /// The weft's color where none is written, the surface's own times this.
    package static let weaveWeftShade: Float = 0.85
    /// How much darker a thread is at its sides than its crown, a share at `profile` 1; its mean across is a third.
    package static let weaveEdge: Float = 0.35
    /// How high a thread stands, a share of the pitch at `profile` 1, and the share of its cell its end dips over.
    package static let weaveRise: Float = 0.12
    package static let weaveDip: Float = 0.35
    /// How far a slub at `slubs` 1 lightens a thread and raises it, shares of it, and the lattice it varies along, in
    /// pitches.
    package static let weaveSlubLift: Float = 0.15
    package static let weaveSlubRise: Float = 0.6
    package static let weaveSlubCell: Float = 5
    /// How far a dye streak at `streaks` 1 moves a warp thread's color, a share of it, and the lattice it runs along,
    /// in pitches.
    package static let weaveStreak: Float = 0.3
    package static let weaveStreakCell: Float = 30
    /// How much `fuzz` at 1 softens the weave toward its mean, and the grazing sheen it adds.
    package static let weaveFuzzSoft: Float = 0.3
    package static let weaveFuzzSheen: Float = 0.6
    /// The words a weave pattern holds.
    package static let weaveWords = 4
    /// The words a weave drawn as threads holds (`[B11]`): its pick's length, the inverse of its rule's step, the
    /// threads round a fitted surface and its flecks, then its rib.
    package static let weaveThreadWords = 6
    /// How far a twill's rib at `rib` 1 lightens its crest and darkens its groove, a share of the color, and how high
    /// it stands, a share of the pitch.
    package static let weaveRibShade: Float = 0.18
    package static let weaveRibRise: Float = 0.25
    /// The angles a twill drawn as threads is held between, degrees from the weft.
    package static let weaveThreadAngles: ClosedRange<Double> = 15 ... 80
    /// The palette's second, third and fourth colors where none is written, the surface's own times these.
    package static let cellsShades: [Float] = [0.8, 1.15, 0.65]
    /// How high a cell's dome stands, a share of its size, from its seed to where it is half a cell out.
    package static let cellsRise: Float = 0.05
    /// The mean of a dome's slope squared over the rise squared, which widens the highlight as cells fade.
    package static let cellsDomeSpread: Float = 16
    /// The borders' area a volume, times a cell's size: the share of the surface a crease darkens is about this times
    /// its width over the size, near 3 for cubes and for Poisson's cells alike.
    package static let cellsBorder: Float = 3
    /// How much a crease at `crease` 1 darkens, how steep its side is and how much duller it is.
    package static let cellsCreaseDark: Float = 0.5
    package static let cellsCreaseDepth: Float = 0.6
    package static let cellsCreaseDull: Float = 0.3
    /// The words a cells pattern holds.
    package static let cellsWords = 6
    /// How wear is read: the radius of the edge, px, past which a proud surface is worn half; how much its noise
    /// breaks it up, either way; how far a hollow's closed share is grown before half of it holds grime; and the
    /// lattice of the wear's noise, px.
    package static let wearRadius: Float = 6
    package static let wearBreak: Float = 0.8
    package static let grimeGain: Float = 2
    package static let wearSize: Float = 10
}

/// The shaders' pattern math worked out in Swift, held equal to `Shaders.patternMath` at sample points: the noise,
/// the footprint's fade, the ramp and the pulse train integrated over a footprint, and Toksvig's widening. Tests run
/// on it; nothing paints by it. Worked in `Float` and with the hash's wrapping arithmetic, as the GPU works them.
package enum PatternField {
    package static func gradient(_ c: SIMD3<Int32>, seed: UInt32) -> SIMD3<Float> {
        var h = UInt32(bitPattern: c.x) &* 0x8da6_b343 ^ UInt32(bitPattern: c.y) &* 0xd816_3841 ^ UInt32(bitPattern: c.z) &* 0xcb1a_b31f ^ seed &* 0x1656_67b1
        h ^= h >> 15; h = h &* 0x2c1b_3c6d; h ^= h >> 12; h = h &* 0x297a_2d39; h ^= h >> 15
        let a = Float(h & 0xffff) / 65535 * 6.2831853
        let z = Float(h >> 16) / 65535 * 2 - 1
        let r = (max(1 - z * z, 0)).squareRoot()
        return SIMD3(r * cos(a), r * sin(a), z)
    }

    package static func noise(_ p: SIMD3<Float>, seed: UInt32) -> Float {
        let f = p.rounded(.down)
        let t = p - f
        let c = SIMD3<Int32>(Int32(f.x), Int32(f.y), Int32(f.z))
        let u = t * t * t * (t * (t * 6 - 15) + 10)
        func corner(_ dx: Int32, _ dy: Int32, _ dz: Int32) -> Float {
            simd_dot(gradient(c &+ SIMD3(dx, dy, dz), seed: seed), t - SIMD3(Float(dx), Float(dy), Float(dz)))
        }
        func mix(_ a: Float, _ b: Float, _ s: Float) -> Float { a + (b - a) * s }
        let x00 = mix(corner(0, 0, 0), corner(1, 0, 0), u.x), x10 = mix(corner(0, 1, 0), corner(1, 1, 0), u.x)
        let x01 = mix(corner(0, 0, 1), corner(1, 0, 1), u.x), x11 = mix(corner(0, 1, 1), corner(1, 1, 1), u.x)
        return 1.7 * mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z)
    }

    package static func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// The share of a feature `size` long kept where a pixel spans `fp`: whole at `Shaders.patternWhole` px, none at
    /// `Shaders.patternGone`.
    package static func keep(_ size: Float, fp: Float) -> Float {
        smoothstep(Shaders.patternGone, Shaders.patternWhole, size / max(fp, 1e-20))
    }

    /// Wear at a sample, as `pattern_wear` works it: how worn it is and how much grime it holds.
    package static func wear(bend: Float, open: Float, noise n: Float, wear: Float) -> SIMD2<Float> {
        let w = min(max(wear, 0), 1)
        let proud = max(bend, 0) * Shaders.wearRadius * (1 + Shaders.wearBreak * n)
        let hollow = (1 - min(max(open, 0), 1)) * Shaders.grimeGain * (1 - Shaders.wearBreak * n)
        return w * SIMD2(smoothstep(0.3, 0.7, proud), smoothstep(0.3, 0.7, hollow))
    }

    package static func fractal(_ p: SIMD3<Float>, seed: UInt32, octaves: Int, fp: Float) -> Float {
        var p = p, fp = fp, sum: Float = 0, weight: Float = 1, total: Float = 0
        for o in 0 ..< min(max(octaves, 1), 3) {
            let k = keep(1, fp: fp)
            if k > 0 { sum += weight * k * noise(p, seed: seed &+ UInt32(o)) }
            total += weight
            weight *= 0.5
            p *= 2
            fp *= 2
        }
        return sum / total
    }

    static func rampIntegral(_ x: Float, _ a: Float, _ b: Float) -> Float {
        if x <= a { return 0 }
        let w = b - a
        if x >= b { return 0.5 * w + (x - b) }
        return 0.5 * (x - a) * (x - a) / max(w, 1e-20)
    }

    package static func ramp(_ x: Float, _ a: Float, _ b: Float, fx: Float) -> Float {
        if fx <= 1e-6 { return b > a ? min(max((x - a) / (b - a), 0), 1) : (x >= a ? 1 : 0) }
        return (rampIntegral(x + 0.5 * fx, a, b) - rampIntegral(x - 0.5 * fx, a, b)) / fx
    }

    static func pulsesIntegral(_ x: Float, _ duty: Float) -> Float {
        let f = x.rounded(.down)
        return f * duty + min(x - f, duty)
    }

    package static func pulses(_ x: Float, duty: Float, fx: Float) -> Float {
        if fx <= 1e-6 { return x - x.rounded(.down) < duty ? 1 : 0 }
        if fx >= 1 { return duty }
        return (pulsesIntegral(x + 0.5 * fx, duty) - pulsesIntegral(x - 0.5 * fx, duty)) / fx
    }

    package static func toksvig(_ e: Float, variance: Float) -> Float {
        let n = 1 / (1 + max(variance, 0)).squareRoot()
        return e * n / (n + e * (1 - n))
    }

    /// The shading normal tilted by a height field's slope in the surface-gradient form, as `pattern_bumped` works it.
    package static func bumped(_ n: SIMD3<Float>, slope: SIMD3<Float>, dpx: SIMD3<Float>, dpy: SIMD3<Float>, dwx: SIMD3<Float>, dwy: SIMD3<Float>) -> SIMD3<Float> {
        let pa = simd_length(simd_cross(dpx, dpy))
        let wa = simd_length(simd_cross(dwx, dwy))
        if pa <= 1e-24 || wa <= 1e-24 { return n }
        let r1 = simd_cross(dwy, n)
        let r2 = simd_cross(n, dwx)
        let det = simd_dot(dwx, r1)
        if abs(det) <= 1e-24 { return n }
        let s = (wa / pa).squareRoot()
        let g = s * (simd_dot(slope, dpx) * r1 + simd_dot(slope, dpy) * r2) / det
        return simd_normalize(n - g)
    }

    /// A way along the surface in the pattern's units carried into the world, as `pattern_way` works it.
    package static func way(_ way: SIMD3<Float>, dpx: SIMD3<Float>, dpy: SIMD3<Float>, dwx: SIMD3<Float>, dwy: SIMD3<Float>) -> SIMD3<Float> {
        let a11 = simd_dot(dpx, dpx), a12 = simd_dot(dpx, dpy), a22 = simd_dot(dpy, dpy)
        let det = a11 * a22 - a12 * a12
        if det <= 1e-12 * a11 * a22 || det <= 0 { return .zero }
        let b1 = simd_dot(dpx, way), b2 = simd_dot(dpy, way)
        let w = ((a22 * b1 - a12 * b2) * dwx + (a11 * b2 - a12 * b1) * dwy) / det
        let l = simd_length(w)
        return l > 1e-20 ? w / l : .zero
    }

    /// Schlick's Fresnel, as `lit_schlick` works it.
    package static func schlick(_ f0: Float, _ c: Float) -> Float {
        let k = 1 - min(max(c, 0), 1)
        let k2 = k * k
        return f0 + (1 - f0) * k2 * k2 * k
    }

    /// Schlick's rise toward grazing over its value facing, held to `most`, as `lit_fresnel_rise` works it.
    package static func fresnelRise(_ f0: Float, _ c: Float, most: Float) -> Float {
        min(schlick(f0, c) / f0, most)
    }

    /// A highlight's lobe drawn out across a way, as `lit_lobe` works it.
    package static func lobe(_ n: SIMD3<Float>, _ h: SIMD3<Float>, _ t: SIMD3<Float>, e: Float, a: Float) -> Float {
        let nh = max(simd_dot(n, h), 0)
        if a <= 0 { return pow(nh, e) }
        var u = t - n * simd_dot(n, t)
        let lu = simd_length(u)
        if lu <= 1e-6 { return pow(nh, e) }
        u /= lu
        let b = simd_cross(n, u)
        let hu = simd_dot(h, u), hb = simd_dot(h, b)
        let across = e * (1 - 0.95 * min(max(a, 0), 1))
        let x = (e * hu * hu + across * hb * hb) / max(1 - nh * nh, 1e-6)
        return pow(nh, x)
    }

    /// What a polished surface reflects along a way, as `lit_reflected` works it.
    package static func reflected(_ r: SIMD3<Float>, sky: SIMD3<Float>, ground: SIMD3<Float>, width: Float) -> SIMD3<Float> {
        let s = smoothstep(-width, width, r.y)
        return ground + (sky - ground) * s
    }

    /// How much of a panel of the surround a polished surface sees along a way, as `lit_panel` works it.
    package static func panel(_ r: SIMD3<Float>, toward f: SIMD3<Float>, tw: Float, th: Float, width: Float) -> Float {
        let c = simd_dot(r, f)
        if c <= 0 { return 0 }
        var right = simd_cross(SIMD3<Float>(0, 1, 0), f)
        let lr = simd_length(right)
        right = lr > 1e-4 ? right / lr : SIMD3(1, 0, 0)
        let up = simd_cross(f, right)
        let x = abs(simd_dot(r, right)) / c, y = abs(simd_dot(r, up)) / c
        let s = 0.15 * min(tw, th) + width
        return (1 - smoothstep(tw - s, tw + s, x)) * (1 - smoothstep(th - s, th + s, y)) * smoothstep(0, 0.05, c)
    }

    /// A number from 0 to 1 fixed by a lattice cell, a draw and the seed, as `pattern_hash` works it.
    package static func hash(_ c: SIMD3<Int32>, _ k: UInt32, seed: UInt32) -> Float {
        var h = UInt32(bitPattern: c.x) &* 0x8da6_b343 ^ UInt32(bitPattern: c.y) &* 0xd816_3841 ^ UInt32(bitPattern: c.z) &* 0xcb1a_b31f ^ (seed &+ k &* 0x9e37_79b9) &* 0x1656_67b1
        h ^= h >> 15; h = h &* 0x2c1b_3c6d; h ^= h >> 12; h = h &* 0x297a_2d39; h ^= h >> 15
        return Float(h & 0xff_ffff) / 16_777_216
    }

    static func rampsIntegral(_ x: Float, _ a: Float, _ b: Float) -> Float {
        let f = x.rounded(.down)
        return f * (0.5 * (b - a) + (1 - b)) + rampIntegral(x - f, a, b)
    }

    /// A repeated ramp's mean over a footprint, as `pattern_ramps` works it.
    package static func ramps(_ x: Float, _ a: Float, _ b: Float, fx: Float) -> Float {
        if fx <= 1e-6 {
            let t = x - x.rounded(.down)
            return b > a ? min(max((t - a) / (b - a), 0), 1) : (t >= a ? 1 : 0)
        }
        let t = x - x.rounded(.down)
        return (rampsIntegral(t + 0.5 * fx, a, b) - rampsIntegral(t - 0.5 * fx, a, b)) / fx
    }

    /// The smooth least of two and the share the first has in it, as `pattern_smin` works it.
    package static func smin(_ a: Float, _ b: Float, _ k: Float) -> (value: Float, share: Float) {
        if k <= 0 { return (min(a, b), a < b ? 1 : 0) }
        let h = min(max(0.5 + 0.5 * (b - a) / k, 0), 1)
        return (b + (a - b) * h - k * h * (1 - h), h)
    }

    /// What a kind gives a sample in its own units, as `KindSample` holds it.
    package struct KindSample: Equatable {
        package var color: SIMD3<Float>
        package var slope: SIMD3<Float>
        package var way: SIMD3<Float>
        package var gloss: Float
        package var variance: Float
        package var sheen: Float = 0
        /// Where the surface's mottle, grain and wear are read, in the kind's own frame, and whether a streak runs
        /// along its z (1) or along the surface's own grain (0).
        package var place: SIMD3<Float> = .zero
        package var along: Float = 0
    }

    /// A log's rings at a place, as `pattern_rings` works it: `words` laid out by `PatternPaint.Rings`, `base` the
    /// surface's own color in linear light.
    package static func rings(_ p: SIMD3<Float>, fp: Float, seed: UInt32, words w: [SIMD4<Float>], base: SIMD3<Float>) -> KindSample {
        func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
        func step(_ a: Float, _ b: Float, _ x: Float) -> Float { smoothstep(a, b, x) }
        let S = Shaders.self
        let width = max(w[0].w, 1e-3)
        let pith = xyz(w[0]), W = xyz(w[1]), spread = w[1].w, U = xyz(w[2]), lean = w[2].w
        let bend = w[3].x, late = min(max(w[3].y, 0), 1), edge = min(max(w[3].z, 0), 1), sap = w[3].w
        let V = simd_cross(W, U)
        let d = p - pith
        let s = simd_dot(d, W)
        let q = d - W * s - U * (lean * s + bend * s * s / S.ringsBow)
        let qx = simd_dot(q, U), qy = simd_dot(q, V)
        let rr = simd_length(q)
        let taper = w[10].z, knotReach = w[10].w
        var cell = S.ringsWaverCell * width
        var lp = SIMD3<Float>(qx, qy, s * S.ringsWaverAlong) / cell
        var wav: Float = 0
        for o in 0 ..< 6 {
            let st = o < 4 ? w[9][o] : w[10][o - 4]
            if st > 0 { wav += st * keep(cell, fp: fp) * noise(lp, seed: seed &+ 31 &+ UInt32(o)) }
            lp *= 2
            cell *= 0.5
        }
        var T = (max(rr - taper * s, 0) + width * S.ringsWaverDepth * wav) / width
        var g: SIMD3<Float> = (rr > 1e-6 ? q / rr - taper * W : -taper * W) / width
        var knot: Float = 0, heart: Float = 0, bark: Float = 0, deadShare: Float = 0, crack: Float = 0
        var fiber = W
        let knots = min(Int(max(w[8].z, 0)), 8)
        for k in 0 ..< knots {
            let i = S.ringsWords + 3 * k
            if i + 2 >= w.count { break }
            let size = max(w[i].w, 1e-3)
            let D = xyz(w[i + 1]), start = w[i + 1].w, dead = w[i + 2].x, check = w[i + 2].y
            let e = p - xyz(w[i])
            let t = simd_dot(e, D)
            if t <= 0 { continue }
            let b3 = e - D * t
            let rb = simd_length(b3)
            let dw = simd_dot(D, W)
            let cr: Float = knotReach > 0 ? max(max(1 - dw * dw, 0).squareRoot(), S.knotLeastCos) : 1
            let R = size * max(t - start, 0)
            var flow = knotReach > 0 ? knotReach * max(R, width) / width : S.knotFlow
            let died = dead > 0 && rr > dead
            if died {
                let rd = size * max(dead / cr - start, 0)
                if rb >= rd {
                    let outer = rd + S.knotBark * width
                    bark = max(bark, ramp(rb, rd, rd, fx: fp) - ramp(rb, outer, outer, fx: fp))
                    continue
                }
                flow = S.knotDeadFlow
            }
            let past = knotReach > 0 && !died && rb > R
            let kt = past ? (cr * (start + R / size) + rb - R) / width : cr * (start + rb / size) / width
            let (value, h) = smin(T, kt, flow)
            T = value
            let gb: SIMD3<Float> = rb > 1e-6 ? (past ? 1 : cr / size) * b3 / (rb * width) : .zero
            g = gb + (g - gb) * h
            fiber = D + (fiber - D) * h
            let share = knotReach > 0 && !died ? (1 - h) * (1 - ramp(rb, R, R, fx: fp)) : 1 - h
            let nc = simd_cross(D, W)
            let lc = simd_length(nc)
            if check > 0, lc > 1e-3 {
                let x = simd_dot(b3, nc / lc), hw = S.knotCheckWidth * width
                crack = max(crack, check * share * (ramp(x, -hw, -hw, fx: fp) - ramp(x, hw, hw, fx: fp)))
            }
            if share > knot {
                knot = share
                heart = share * (1 - ramp(rb, S.knotHeart * width, 2 * S.knotHeart * width, fx: fp))
                deadShare = died ? share : 0
            }
        }
        let y = T + spread * S.ringsSpread * noise(SIMD3(T / 3, 0.5, 0.5), seed: seed &+ 17)
        let fy = fp * simd_length(g)
        let b = 1 - late
        let a = b - (1 - edge) * b
        let lw = ramps(y, a, b, fx: fy)
        let mean = 0.5 * (b - a) + (1 - b)
        let frac = y - y.rounded(.down)
        let keepRing = keep(width, fp: fp)
        let rise = S.ringsRise * width
        let steep = max(b - a, max(fy, S.ringsSteepest))
        let slope: SIMD3<Float> = frac >= a && frac < b ? (rise * keepRing / steep) * g : .zero
        let gl = rise * simd_length(g) / max(b - a, S.ringsSteepest)
        let variance = gl * gl * (b - a) * (1 - keepRing)
        let early = w[4].w > 0 ? xyz(w[4]) : base
        let lateColor = w[5].w > 0 ? xyz(w[5]) : base * S.ringsLateShade
        var c = early + (lateColor - early) * lw
        if sap > 0 {
            let sapColor = w[6].w > 0 ? xyz(w[6]) : simd_min(early * S.ringsSapLift, SIMD3(repeating: 1))
            c += (sapColor - c) * ramp(rr, sap - width, sap + width, fx: fp)
        }
        let theta = atan2(qy, qx) / 6.2831853 + 0.5
        var pore: Float = 0
        let pc = w[7].x, pl = max(w[7].y, 1e-3), pd = w[7].z
        if pc >= 1, pd > 0 {
            let count = pc.rounded(.down)
            let ang = theta * count
            let at = SIMD3<Int32>(Int32(y.rounded(.down)), Int32(ang.rounded(.down)), Int32((s / (2 * pl)).rounded(.down)))
            let pr = w[8].w > 0 ? 0.5 * w[8].w : max(S.poreWidth * width, 0.25)
            let f0 = pr / width + hash(at, 1, seed: seed) * max(S.poreReach * b - pr / width, 0)
            let dr = (frac - f0) * width
            let dt = (ang - ang.rounded(.down) - 0.2 - 0.6 * hash(at, 2, seed: seed)) * 6.2831853 * rr / count
            let ds = s - (Float(at.z) + 0.25 + 0.5 * hash(at, 3, seed: seed)) * 2 * pl
            let dist = ((dr / pr) * (dr / pr) + (dt / pr) * (dt / pr) + (ds / (0.5 * pl)) * (ds / (0.5 * pl))).squareRoot()
            let soft = max(fp / pr, 1e-3)
            let mask = 1 - step(1 - soft, 1 + soft, dist)
            let h = pr / width
            let span = min(max(S.poreReach * b - h, 0.01), max(1 - 2 * h, 0.01))
            let share = min(max(pr * pr * count / (6 * span * width * max(rr, width)), 0), 1)
            let row = share * (ramps(y, 0, 2 * h, fx: fy) - ramps(y, span, span + 2 * h, fx: fy))
            pore = pd * (row + (mask - row) * keep(2 * pr, fp: fp))
        }
        var ray: Float = 0
        let rc = w[7].w, rl = max(w[8].x, 1e-3), rd = w[8].y
        if rc >= 1, rd > 0 {
            let count = rc.rounded(.down)
            let ang = theta * count
            let at = SIMD3<Int32>(Int32(ang.rounded(.down)), Int32((rr / rl).rounded(.down)), Int32((s / rl).rounded(.down)))
            let rt = max(S.rayWidth * width, 0.25)
            let dt = (ang - ang.rounded(.down) - 0.2 - 0.6 * hash(at, 4, seed: seed)) * 6.2831853 * rr / count
            let reach = S.rayReach * rl * (0.6 + 0.4 * hash(at, 5, seed: seed))
            let dr = rr - (Float(at.y) + 0.5) * rl
            let ds = s - (Float(at.z) + 0.5) * rl
            let soft = max(fp, 1e-3)
            let across = 1 - step(rt - soft, rt + soft, abs(dt))
            let outward = 1 - step(reach - soft, reach + soft, abs(dr))
            let tall = 1 - step(S.rayTall * rl - soft, S.rayTall * rl + soft, abs(ds))
            let roundShare = min(max(2 * rt * count / (6.2831853 * max(rr, width)), 0), 1)
            let covered = roundShare * 2 * S.rayReach * 0.8 * 2 * S.rayTall
            let flake = covered + (roundShare * outward * tall - covered) * keep(2 * S.rayTall * rl, fp: fp)
            ray = rd * (flake + (across * outward * tall - flake) * keep(2 * rt, fp: fp))
        }
        pore *= 1 - knot
        ray *= 1 - knot
        c *= (1 - pore) * (1 - ray)
        c *= 1 - S.knotDark * knot - S.knotHeartDark * heart - S.knotDeadDark * deadShare
        c *= 1 - S.barkDark * bark
        c *= 1 - S.knotCheckDark * crack
        let gg = simd_dot(g, g)
        let way = gg > 1e-20 ? fiber - g * (simd_dot(fiber, g) / gg) : fiber
        let lway = simd_length(way)
        return KindSample(color: simd_max(c, .zero), slope: slope, way: lway > 1e-6 ? way / lway : W,
                          gloss: 0.5 * (lw - mean) - 0.6 * pore + 0.3 * ray - 0.6 * crack, variance: variance,
                          place: SIMD3((rr > 1e-6 ? qx / rr : 1) * T * width, (rr > 1e-6 ? qy / rr : 0) * T * width, s), along: 1)
    }

    /// The trunk's own time at a place, in rings from the pith, with its taper and no waver, spread or knot: what a
    /// knot deflects.
    package static func trunkRings(_ p: SIMD3<Float>, words w: [SIMD4<Float>]) -> Float {
        let width = max(w[0].w, 1e-3)
        let W = SIMD3(w[1].x, w[1].y, w[1].z), U = SIMD3(w[2].x, w[2].y, w[2].z)
        let d = p - SIMD3(w[0].x, w[0].y, w[0].z)
        let s = simd_dot(d, W)
        return max(simd_length(d - W * s - U * (w[2].w * s + w[3].x * s * s / Shaders.ringsBow)) - w[10].z * s, 0) / width
    }

    /// A soft line's mean over a footprint, as `pattern_band` works it.
    package static func band(_ x: Float, _ c: Float, _ s: Float, fx: Float) -> Float {
        ramp(x, -c - s, -c, fx: fx) - ramp(x, c, c + s, fx: fx)
    }

    /// A bell taken over a footprint, as `pattern_bell` works it.
    package static func bell(_ x: Float, _ sigma: Float, fx: Float) -> Float {
        let s2 = sigma * sigma + fx * fx / 12
        return (sigma * sigma / s2).squareRoot() * exp(-0.5 * x * x / s2)
    }

    /// A stone's veins at a place, as `pattern_veins` works it: `words` laid out by `PatternPaint.Veins`, `base` the
    /// surface's own color in linear light.
    package static func veins(_ p: SIMD3<Float>, fp: Float, seed: UInt32, words w: [SIMD4<Float>], base: SIMD3<Float>) -> KindSample {
        func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
        func clamp(_ x: Float, _ a: Float, _ b: Float) -> Float { min(max(x, a), b) }
        func mix(_ a: Float, _ b: Float, _ u: Float) -> Float { a + (b - a) * u }
        let S = Shaders.self
        let N = xyz(w[0]), spacing = max(w[0].w, 1e-3)
        let U = xyz(w[1]), V = simd_cross(N, U), width = max(w[1].w, 1e-3)
        let veins = clamp(w[2].x, 0, 16), swell = max(w[2].y, 0), dark = clamp(w[2].z, 0, 1), veinlets = clamp(w[2].w, 0, 64)
        let angle = w[3].x, reach = max(w[3].y, 1e-3), cloud = clamp(w[3].z, 0, 1), cloudSize = max(w[3].w, 1e-3)
        let depth = clamp(w[6].x, 0, 1)
        let ground = w[5].w > 0 ? xyz(w[5]) : base
        let veinColor = w[4].w > 0 ? xyz(w[4]) : ground * S.veinsShade
        var cell = S.veinsWarpCell * spacing
        var lp = p / cell
        var warp: Float = 0
        for o in 0 ..< 6 {
            let st = o < 4 ? w[7][o] : w[8][o - 4]
            if st > 0 { warp += st * keep(cell, fp: fp) * noise(lp, seed: seed &+ 41 &+ UInt32(o)) }
            lp *= 2
            cell *= 0.5
        }
        let x = simd_dot(p, N) + S.veinsWarpDepth * spacing * warp
        cell = spacing
        lp = p / cell
        var gv: Float = 0
        for o in 0 ..< 6 {
            let st = o < 4 ? w[9][o] : w[10][o - 4]
            if st > 0 { gv += st * keep(cell, fp: fp) * noise(lp, seed: seed &+ 61 &+ UInt32(o)) }
            lp *= 2
            cell *= 0.5
        }
        let stone = ground * max(1 + S.veinsGroundDepth * gv, 0)
        let breaks = clamp(w[6].y, 0, 1), bands = max(w[6].z, 0), bandCloud = clamp(w[8].z, 0, 1)
        var inBand: Float = 1, bw: Float = 0
        if bands > 0 {
            bw = min(w[6].w > 0 ? w[6].w : S.veinsBandShare * bands, bands)
            let bc = 0.5 * bw * (1 - S.veinsBandSoft), bs = bw * S.veinsBandSoft
            let b0 = Int32((x / bands).rounded(.down))
            var best: Float = 0
            for k in Int32(-1) ... 1 {
                let b = b0 &+ k
                let off = 0.5 + S.veinsBandJitter * (hash(SIMD3(b, 0, 0), 16, seed: seed) - 0.5)
                best = max(best, band(x - (Float(b) + off) * bands, bc, bs, fx: fp))
            }
            inBand = mix(bw / bands, best, keep(bands, fp: fp))
        }
        let n = Int(veins.rounded(.up))
        let sigma = 0.5 * cloudSize
        let lineReach = width * (1 + S.veinsSwellDepth * swell) + fp
        let far = max(lineReach, cloud > 0 ? 3 * sigma : 0)
        let span = min(max(Int((far / spacing).rounded(.up)), 1), 2)
        let m0 = Int32((x / spacing).rounded(.down))
        var line: Float = 1, clear: Float = 1, slopeN: Float = 0, variance: Float = 0, lineMean: Float = 0, cloudMean: Float = 0
        var near: Float = 1e30, x0: Float = 0, npres: Float = 0
        var nm: Int32 = 0, nj: Int32 = 0
        for j in 0 ..< n {
            let pres = clamp(veins - Float(j), 0, 1) * inBand
            var brk: Float = 1
            if breaks > 0 {
                let bcell = S.veinsBreakCell * spacing
                let h = 0.5 + 0.5 * noise(p / bcell, seed: seed &+ 111 &+ UInt32(j))
                brk = mix(1, mix(S.veinsBreakMean, smoothstep(S.veinsBreakLow, S.veinsBreakHigh, h), keep(bcell, fp: fp)), breaks)
            }
            lineMean += pres * brk * dark * (1 - 0.5 * S.veinsDeepLight * depth) * (1 - 0.5 * S.veinsCloudLine * cloud) * width / spacing
            cloudMean += pres * cloud * sigma * 2.5066283 / spacing
            for k in -span ... span {
                let m = m0 &+ Int32(k)
                let id = SIMD3<Int32>(m, Int32(j), 0)
                let off: Float = j == 0 ? 0.5 : hash(id, 7, seed: seed)
                let dx = x - (Float(m) + off) * spacing
                let ad = abs(dx)
                let hd = depth * hash(id, 8, seed: seed)
                let hc = hash(id, 9, seed: seed)
                if ad < near { (near, x0, nm, nj, npres) = (ad, dx, m, Int32(j), pres) }
                if ad < lineReach {
                    var wv = width
                    if swell > 0 {
                        wv = width * max(1 + S.veinsSwellDepth * swell * noise(p / (S.veinsSwellCell * width), seed: seed &+ 71 &+ UInt32(j)), 0.1)
                    }
                    let soft = S.veinsSoft + (1 - S.veinsSoft) * hd
                    let c = 0.5 * wv * (1 - soft), s = wv * soft
                    let strength = pres * brk * dark * (1 - S.veinsDeepLight * hd) * (1 - S.veinsCloudLine * cloud * hc)
                    line *= 1 - strength * band(dx, c, s, fx: fp)
                    let kv = keep(wv, fp: fp)
                    let g = S.veinsRise * width / max(s, 1e-3)
                    if ad > c, ad < c + s { slopeN += (dx > 0 ? g : -g) * kv * strength }
                    variance += g * g * (2 * s / spacing) * (1 - kv) * strength
                }
                if cloud > 0, ad < 3 * sigma {
                    let along = max(1 + S.veinsCloudWaver * noise(p / (S.veinsCloudCell * cloudSize), seed: seed &+ 91 &+ UInt32(j)), 0)
                    clear *= 1 - min(cloud * (0.5 + hc) * along * pres * bell(dx, sigma, fx: fp), 1)
                }
            }
        }
        var lets: Float = 1
        let tilt = max(0.5 * angle, S.veinletLeast)
        if veinlets > 0, npres > 0, angle > 0, abs(x0) < reach {
            let C = min(reach / tan(tilt), S.veinletLongest * reach)
            let vw = S.veinletWidth * width
            let o = abs(x0) / reach
            let m = max(0.5, o)
            let fall = 2 * ((1 - m) + o * log(m))
            let th0 = max(0.75 * angle, S.veinletLeast)
            let letsCloud = min(veinlets * npres * dark * 0.4 * vw * fall / (C * sin(th0)), 1)
            let keepLets = keep(2 * vw, fp: fp)
            var detail: Float = 1
            let pu = simd_dot(p, U), pv = simd_dot(p, V)
            let c0 = SIMD2<Int32>(Int32((pu / C).rounded(.down)), Int32((pv / C).rounded(.down)))
            let nk = keepLets > 0 ? Int(veinlets.rounded(.up)) : 0
            for a in Int32(-1) ... 1 {
                for b in Int32(-1) ... 1 {
                    let cc = c0 &+ SIMD2(a, b)
                    for k in 0 ..< nk {
                        let pres = clamp(veinlets - Float(k), 0, 1) * npres
                        let id = SIMD3<Int32>(cc.x &+ 4099 &* nm, cc.y &+ 3001 &* nj, Int32(k))
                        let th = max((0.5 + 0.5 * hash(id, 13, seed: seed)) * angle, S.veinletLeast)
                        let side: Float = hash(id, 14, seed: seed) < 0.5 ? -1 : 1
                        let out = side * x0
                        let rk = reach * (0.5 + 0.5 * hash(id, 15, seed: seed))
                        if out <= 0 || out >= rk { continue }
                        let phi = hash(id, 12, seed: seed) * 6.2831853
                        let ax = cos(phi) * U + sin(phi) * V
                        let B = simd_cross(N, ax)
                        let cp = (Float(cc.x) + 0.25 + 0.5 * hash(id, 10, seed: seed)) * C * U
                            + (Float(cc.y) + 0.25 + 0.5 * hash(id, 11, seed: seed)) * C * V
                        let t = simd_dot(p - cp, B)
                        let lk = min(rk / tan(th), C)
                        if t < 0 || t > lk { continue }
                        let side2 = abs(simd_dot(p - cp, ax))
                        if side2 >= 0.5 * C { continue }
                        let xk = out * cos(th) - t * sin(th)
                        let wk = vw * (1 - out / rk)
                        let ends = 1 - smoothstep(0.3 * C, 0.5 * C, side2)
                        detail *= 1 - pres * dark * ends * band(xk, 0.25 * wk, 0.5 * wk, fx: fp)
                    }
                }
            }
            lets = mix(1 - letsCloud, detail, keepLets)
        }
        let keepAll = keep(spacing, fp: fp)
        let vl = mix(min(lineMean, 1), 1 - line * lets, keepAll)
        var cl = mix(min(cloudMean, 1), 1 - clear, keepAll)
        if bands > 0, bandCloud > 0 {
            let bcell = S.veinsCloudCell * bw
            let along = max(1 + S.veinsCloudWaver * keep(bcell, fp: fp) * noise(p / bcell, seed: seed &+ 131), 0)
            cl = 1 - (1 - cl) * (1 - min(bandCloud * inBand * along, 1))
        }
        var col = stone + (veinColor - stone) * (S.veinsCloudShade * cl)
        col += (veinColor - col) * vl
        return KindSample(color: simd_max(col, .zero), slope: slopeN * keepAll * N, way: .zero,
                          gloss: -S.veinsDull * vl, variance: variance * keepAll,
                          place: SIMD3(x, simd_dot(p, U), simd_dot(p, V)), along: 1)
    }

    /// Whether the warp is up at a weave's cell, as `pattern_warp_up` works it.
    package static func warpUp(_ i: Int32, _ j: Int32, _ R: Int32, _ a: Int32, _ b: Int32) -> Bool {
        var n = (a &* i &- b &* j) % R
        if n < 0 { n += R }
        return n < R - 1
    }

    /// A thread's end dipping under the one it crosses, as `pattern_dip` works it: its rise and its change.
    package static func dip(_ t: Float, low: Bool, high: Bool) -> SIMD2<Float> {
        let d = Shaders.weaveDip
        let x0 = min(max(t / d, 0), 1), x1 = min(max((1 - t) / d, 0), 1)
        let e0: Float = low ? 1 : x0 * x0 * (3 - 2 * x0), e1: Float = high ? 1 : x1 * x1 * (3 - 2 * x1)
        let d0: Float = low ? 0 : 6 * x0 * (1 - x0) / d, d1: Float = high ? 0 : -6 * x1 * (1 - x1) / d
        return SIMD2(e0 * e1, d0 * e1 + e0 * d1)
    }

    /// A cloth's weave at a place, as `pattern_weave` works it: `words` laid out by `PatternPaint.Weave`, `base` the
    /// surface's own color in linear light.
    package static func weave(_ p: SIMD3<Float>, fp: Float, seed: UInt32, words w: [SIMD4<Float>], base: SIMD3<Float>) -> KindSample {
        typealias S = Shaders
        if w.count >= S.weaveThreadWords && Int32(w[0].x) >= 3 { return weaveThreads(p, fp: fp, seed: seed, words: w, base: base) }
        func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
        func clamp(_ x: Float) -> Float { min(max(x, 0), 1) }
        let pi: Float = 3.14159265
        let R = max(Int32(w[0].x), 2), a = Int32(w[0].y), b = Int32(w[0].z)
        let Nx = w.count >= S.weaveThreadWords ? Int32(w[4].z) : 0
        let pitch = max(w[0].w, 1e-3)
        let warpColor = w[1].w > 0 ? xyz(w[1]) : base
        let weftColor = w[2].w > 0 ? xyz(w[2]) : base * S.weaveWeftShade
        let profile = clamp(w[3].x), slubs = clamp(w[3].y), streaks = clamp(w[3].z), fuzz = clamp(w[3].w)
        let edge = S.weaveEdge * profile
        let share = Float(R - 1) / Float(R)
        let mean = (share * warpColor + (1 - share) * weftColor) * (1 - edge / 3)
        let gx = p.x / pitch, gy = p.y / pitch
        let i = Int32(gx.rounded(.down)), j = Int32(gy.rounded(.down))
        let warp = warpUp(i, j, R, a, b)
        let u: Float, t: Float, along: Float, thread: Int32, low: Bool, high: Bool
        if warp {
            (u, t, along, thread) = (gx - Float(i) - 0.5, gy - Float(j), p.y, Nx > 0 ? wrap(i, Nx) : i)
            low = warpUp(i, j - 1, R, a, b)
            high = warpUp(i, j + 1, R, a, b)
        } else {
            (u, t, along, thread) = (gy - Float(j) - 0.5, gx - Float(i), p.x, j)
            low = !warpUp(i - 1, j, R, a, b)
            high = !warpUp(i + 1, j, R, a, b)
        }
        let sl: Float = slubs > 0 ? noise(SIMD3(Float(thread) * 0.731 + 0.3, along / (S.weaveSlubCell * pitch), warp ? 1.5 : 2.5), seed: seed &+ 111) : 0
        var top = warp ? warpColor : weftColor
        if warp && streaks > 0 {
            top *= max(1 + S.weaveStreak * streaks * noise(SIMD3(Float(thread) * 0.618 + 0.5, p.y / (S.weaveStreakCell * pitch), 0.5), seed: seed &+ 101), 0)
        }
        let detail = top * (1 - edge * 4 * u * u) * max(1 + S.weaveSlubLift * slubs * sl, 0)
        let kept = keep(pitch, fp: fp)
        let color = simd_max(mean + (detail - mean) * (kept * (1 - S.weaveFuzzSoft * fuzz)), .zero)
        let A = S.weaveRise * pitch * profile * max(1 + S.weaveSlubRise * slubs * sl, 0)
        let e = dip(t, low: low, high: high)
        let across = -A * pi * sin(pi * u) * e.x / pitch, run = A * cos(pi * u) * e.y / pitch
        let slope = kept * (warp ? SIMD3(across, run, 0) : SIMD3(run, across, 0))
        let g = S.weaveRise * profile * pi
        let way: SIMD3<Float> = kept >= 1 ? (warp ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)) : ribWay(R, a, b)
        return KindSample(color: color, slope: slope, way: way, gloss: 0, variance: (1 - kept) * 0.5 * g * g,
                          sheen: S.weaveFuzzSheen * fuzz, place: SIMD3(p.x, 0, p.y), along: 1)
    }

    /// `k` taken round `n`, as `pattern_wrap` takes it.
    package static func wrap(_ k: Int32, _ n: Int32) -> Int32 {
        let m = k % n
        return m < 0 ? m + n : m
    }

    /// A float's end dipping under the thread it passes beneath, as `pattern_float_dip` works it.
    package static func floatDip(_ t: Float, _ d: Float) -> SIMD2<Float> {
        let x0 = min(max(t / d, 0), 1), x1 = min(max((1 - t) / d, 0), 1)
        let e0 = x0 * x0 * (3 - 2 * x0), e1 = x1 * x1 * (3 - 2 * x1)
        let d0 = 6 * x0 * (1 - x0) / d, d1 = -6 * x1 * (1 - x1) / d
        return SIMD2(e0 * e1, d0 * e1 + e0 * d1)
    }

    /// A twill or a satin drawn as threads, as `pattern_weave_threads` works it (`[B11]`).
    package static func weaveThreads(_ p: SIMD3<Float>, fp: Float, seed: UInt32, words w: [SIMD4<Float>], base: SIMD3<Float>) -> KindSample {
        typealias S = Shaders
        func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
        func clamp(_ x: Float) -> Float { min(max(x, 0), 1) }
        let pi: Float = 3.14159265, tau: Float = 6.28318531
        let R = max(Int32(w[0].x), 3)
        let pitch = max(w[0].w, 1e-3), L = max(w[4].x, 1e-3)
        let binv = Int32(w[4].y), Nx = Int32(w[4].z)
        let flecks = clamp(w[4].w), rib = clamp(w[5].x)
        let warpColor = w[1].w > 0 ? xyz(w[1]) : base
        let weftColor = w[2].w > 0 ? xyz(w[2]) : base * S.weaveWeftShade
        let profile = clamp(w[3].x), slubs = clamp(w[3].y), streaks = clamp(w[3].z), fuzz = clamp(w[3].w)
        let edge = S.weaveEdge * profile
        let fR = Float(R)
        let share = (fR - 1) / fR
        let shown = 1 - 0.5 * flecks
        let side = warpColor * (1 - edge)
        let weftMean = weftColor * (1 - edge / 3)
        let mean = share * warpColor * (1 - edge / 3) + (1 - share) * (side + (weftMean - side) * (shown * (1 - S.weaveDip)))
        let gx = p.x / pitch, fy = p.y / L
        let i = Int32(gx.rounded(.down))
        let iw = Nx > 0 ? wrap(i, Nx) : i
        let jd = wrap(binv &* (iw - (R - 1)), R)
        var m = fy - Float(jd) - 1
        m -= fR * (m / fR).rounded(.down)
        let warp = m < fR - 1
        let u = gx - Float(i) - 0.5
        let detail: SIMD3<Float>, slope: SIMD2<Float>
        if warp {
            let sl: Float = slubs > 0 ? noise(SIMD3(Float(iw) * 0.731 + 0.3, p.y / (S.weaveSlubCell * pitch), 1.5), seed: seed &+ 111) : 0
            var top = warpColor
            if streaks > 0 {
                top *= max(1 + S.weaveStreak * streaks * noise(SIMD3(Float(iw) * 0.618 + 0.5, p.y / (S.weaveStreakCell * pitch), 0.5), seed: seed &+ 101), 0)
            }
            detail = top * (1 - edge * 4 * u * u) * max(1 + S.weaveSlubLift * slubs * sl, 0)
            let A = S.weaveRise * pitch * profile * max(1 + S.weaveSlubRise * slubs * sl, 0)
            let run = (fR - 1) * L
            let e = floatDip(m / (fR - 1), min(S.weaveDip / (fR - 1), 0.5))
            slope = SIMD2(-A * pi * sin(pi * u) * e.x / pitch, A * cos(pi * u) * e.y / run)
        } else {
            let v = m - (fR - 1) - 0.5
            let jp = Int32(fy.rounded(.down))
            let hidden = flecks * hash(SIMD3(iw, jp, 7), 0, seed: seed &+ 151)
            let weft = weftColor * (1 - edge * 4 * v * v)
            let e = dip(gx - Float(i), low: false, high: false)
            detail = side + (weft - side) * (e.x * (1 - hidden))
            let A = S.weaveRise * L * profile * (1 - hidden)
            slope = SIMD2(A * cos(pi * v) * e.y / pitch, -A * pi * sin(pi * v) * e.x / L)
        }
        let kept = keep(pitch, fp: fp)
        var color = mean + (detail - mean) * (kept * (1 - S.weaveFuzzSoft * fuzz))
        let g = S.weaveRise * profile * pi
        var variance = (1 - kept) * 0.5 * g * g
        var slope3 = kept * SIMD3(slope.x, slope.y, 0)
        var ribWay = SIMD3<Float>.zero
        if rib > 0 && (binv == 1 || binv == -1) {
            let gxp = 1 / (fR * pitch), gyp = 1 / (fR * L)
            let across = (gxp * gxp + gyp * gyp).squareRoot()
            let keepRib = keep(1 / across, fp: fp)
            let phase = (fy - Float(binv) * gx) / fR - (binv > 0 ? 1 / fR : 0)
            let c = cos(tau * phase), s = sin(tau * phase)
            color *= max(1 - S.weaveRibShade * rib * c * keepRib, 0)
            let Ar = S.weaveRibRise * pitch * rib
            slope3 += keepRib * Ar * tau * s * SIMD3(-Float(binv) * gxp, gyp, 0)
            let gr = Ar * tau * across
            variance += (1 - keepRib) * 0.5 * gr * gr
            ribWay = simd_normalize(SIMD3(pitch, Float(binv) * L, 0))
        }
        let way: SIMD3<Float> = kept >= 1 ? (warp ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)) : ribWay
        return KindSample(color: simd_max(color, .zero), slope: slope3, way: way, gloss: 0, variance: variance,
                          sheen: S.weaveFuzzSheen * fuzz, place: SIMD3(p.x, 0, p.y), along: 1)
    }

    /// The way a weave's rib runs, as `pattern_rib_way` works it.
    package static func ribWay(_ R: Int32, _ a: Int32, _ b: Int32) -> SIMD3<Float> {
        if R < 3 { return .zero }
        let v = SIMD3<Float>(Float(b), Float(a), 0)
        let l = simd_length(v)
        return l > 1e-6 ? v / l : .zero
    }

    /// A cell's seed in a lattice cell, as `pattern_cell_seed` works it.
    package static func cellSeed(_ c: SIMD3<Int32>, jitter: Float, seed: UInt32) -> SIMD3<Float> {
        let h = SIMD3(hash(c, 0, seed: seed), hash(c, 1, seed: seed), hash(c, 2, seed: seed))
        return SIMD3(Float(c.x), Float(c.y), Float(c.z)) + 0.5 + jitter * (h - 0.5)
    }

    /// The nearest seed to a place in cells, its lattice cell, and the distance to the nearest border with that
    /// border's way out, as `pattern_cells` finds them.
    package static func nearestCell(_ g: SIMD3<Float>, jitter: Float, seed: UInt32)
        -> (cell: SIMD3<Int32>, seed: SIMD3<Float>, border: Float, out: SIMD3<Float>) {
        let fl = g.rounded(.down)
        let lo = SIMD3<Int32>(Int32(fl.x), Int32(fl.y), Int32(fl.z))
            &+ SIMD3<Int32>((0 ..< 3).map { g[$0] - fl[$0] < 0.5 ? Int32(-2) : Int32(-1) })
        var seeds: [SIMD3<Float>] = []
        seeds.reserveCapacity(64)
        var best: Float = 1e20, nearest = 0
        for k in 0 ..< 64 {
            let c = lo &+ SIMD3(Int32(k & 3), Int32((k >> 2) & 3), Int32(k >> 4))
            seeds.append(cellSeed(c, jitter: jitter, seed: seed))
            let dd = simd_length_squared(g - seeds[k])
            if dd < best { (best, nearest) = (dd, k) }
        }
        let bc = lo &+ SIMD3(Int32(nearest & 3), Int32((nearest >> 2) & 3), Int32(nearest >> 4))
        let bp = seeds[nearest]
        var e: Float = 1e20, en = SIMD3<Float>.zero
        for k in 0 ..< 64 where k != nearest {
            let between = seeds[k] - bp
            let l = simd_length(between)
            if l < 1e-6 { continue }
            let n = between / l
            let de = simd_dot(0.5 * (bp + seeds[k]) - g, n)
            if de < e { (e, en) = (de, n) }
        }
        return (bc, bp, e, en)
    }

    /// Worley's cells at a place, as `pattern_cells` works them: `words` laid out by `PatternPaint.Cells`, `base` the
    /// surface's own color in linear light.
    package static func cells(_ p: SIMD3<Float>, fp: Float, seed: UInt32, words w: [SIMD4<Float>], base: SIMD3<Float>) -> KindSample {
        typealias S = Shaders
        func xyz(_ v: SIMD4<Float>) -> SIMD3<Float> { SIMD3(v.x, v.y, v.z) }
        func clamp(_ x: Float) -> Float { min(max(x, 0), 1) }
        let size = max(w[0].x, 1e-3), jitter = clamp(w[0].y), crease = clamp(w[0].z), cw = max(w[0].w, 1e-3)
        let c1 = w[1].w > 0 ? xyz(w[1]) : base
        let c2 = w[2].w > 0 ? xyz(w[2]) : base * S.cellsShades[0]
        let c3 = w[3].w > 0 ? xyz(w[3]) : base * S.cellsShades[1]
        let c4 = w[4].w > 0 ? xyz(w[4]) : base * S.cellsShades[2]
        var sh = simd_max(w[5], .zero)
        var total = sh.x + sh.y + sh.z + sh.w
        if total <= 0 { (sh, total) = (SIMD4(1, 0, 0, 0), 1) }
        let g = p / size
        let near = nearestCell(g, jitter: jitter, seed: seed)
        let h = hash(near.cell, 3, seed: seed) * total
        let cell = h < sh.x ? c1 : h < sh.x + sh.y ? c2 : h < sh.x + sh.y + sh.z ? c3 : c4
        let palette = (sh.x * c1 + sh.y * c2 + sh.z * c3 + sh.w * c4) / total
        let dark = S.cellsCreaseDark * crease
        let grooveMean: Float = crease > 0 ? 1 - exp(-S.cellsBorder * cw / size) : 0
        let groove: Float = crease > 0 ? 1 - ramp(near.border * size, 0, cw, fx: fp) : 0
        let kept = keep(size, fp: fp)
        let keptCrease = kept * keep(cw, fp: fp)
        let mean = palette * (1 - dark * grooveMean)
        let detail = cell * (1 - dark * groove)
        let color = simd_max(mean + (detail - mean) * kept, .zero)
        let inGroove: Float = crease > 0 && near.border * size < cw ? 1 : 0
        let slope = -kept * S.cellsRise * 8 * (g - near.seed) - keptCrease * inGroove * S.cellsCreaseDepth * crease * near.out
        let cs = S.cellsCreaseDepth * crease
        let variance = (1 - kept) * S.cellsDomeSpread * S.cellsRise * S.cellsRise + (1 - keptCrease) * grooveMean * cs * cs
        let gloss = -S.cellsCreaseDull * crease * (grooveMean + (groove - grooveMean) * kept)
        return KindSample(color: color, slope: slope, way: .zero, gloss: gloss, variance: variance, place: p, along: 0)
    }
}

extension PatternPaint {
    /// A log's rings as the painter takes them: their numbers in the member's space, laid out in words.
    package struct Rings: Equatable {
        /// A point on the pith and the way it runs.
        package var pith = SIMD3<Double>(0, 0, 0)
        package var way = SIMD3<Double>(0, 1, 0)
        /// How far the pith leans across its length, and how far it bows.
        package var lean: Double = 0
        package var bend: Double = 0
        /// A ring's width, px, and how far widths vary across the years, 0 to 1.
        package var width: Double = 6
        package var spread: Double = 0
        /// The waver's strength an octave, at most six.
        package var waver: [Double] = []
        /// Latewood's share of a ring and how steeply it starts.
        package var latewood: Double = 0.3
        package var latewoodEdge: Double = 0.7
        /// Earlywood's, latewood's and sapwood's colors in linear light; nil for the surface's own, darkened for
        /// latewood and lifted for sapwood.
        package var earlyColor: SIMD3<Double>?
        package var lateColor: SIMD3<Double>?
        package var sapwoodColor: SIMD3<Double>?
        /// The radius past which the wood is sapwood, px; 0 for none.
        package var sapwood: Double = 0
        package var pores: Double = 0
        /// A pore's width across, px; 0 for a share of the ring, as before `pore_size` was written.
        package var poreSize: Double = 0
        package var poreLength: Double = 8
        package var poreDark: Double = 0
        package var rays: Double = 0
        package var rayLength: Double = 12
        package var rayDark: Double = 0
        /// How far a ring's radius grows a px along the pith, so rings are cones; 0 for cylinders.
        package var taper: Double = 0
        /// How far round a knot the trunk's rings flow, in the knot's own sizes; 0 for the fixed two rings of before,
        /// with each knot's cone measured across the pith rather than along its own way.
        package var knotFlow: Double = 0
        package var knots: [Knot] = []

        /// A branch from the pith: how far along the pith from its point it leaves, px, which way round it, degrees
        /// from the way the pith leans, how far it rises toward the pith's way, degrees, its `size`, the knot's
        /// radius over the trunk's radius past its start, its `start`, the trunk's radius where it springs, px, and
        /// `dead`, the trunk's radius where it died, px, 0 for a branch that lives, and its `check`, how dark a split
        /// along the grain through its heart is, 0 for none.
        package struct Knot: Equatable {
            package var along: Double
            package var round: Double
            package var rise: Double
            package var size: Double
            package var start: Double
            package var dead: Double
            package var check: Double = 0

            package init(along: Double, round: Double, rise: Double, size: Double, start: Double, dead: Double, check: Double = 0) {
                (self.along, self.round, self.rise, self.size, self.start, self.dead) = (along, round, rise, size, start, dead)
                self.check = check
            }
        }

        package init() {}

        /// The pith's way made unit, and the way across it that it leans and bows: the member's up, squared to the
        /// pith, or its x for a pith that runs nearly up.
        package var frame: (way: SIMD3<Double>, lean: SIMD3<Double>, side: SIMD3<Double>) {
            let l = simd_length(way)
            let w = l > 1e-12 ? way / l : SIMD3(0, 1, 0)
            let e: SIMD3<Double> = abs(w.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let u = simd_normalize(e - w * simd_dot(e, w))
            return (w, u, simd_cross(w, u))
        }

        /// The numbers as the shader reads them, `Shaders.ringsWords` words and then three a knot.
        package var words: [SIMD4<Float>] {
            let (w, u, v) = frame
            func f(_ x: Double) -> Float { Float(x) }
            func color(_ c: SIMD3<Double>?) -> SIMD4<Float> { c.map { SIMD4(f($0.x), f($0.y), f($0.z), 1) } ?? .zero }
            let octaves = (0..<6).map { $0 < waver.count ? f(waver[$0]) : 0 }
            var out: [SIMD4<Float>] = [
                SIMD4(f(pith.x), f(pith.y), f(pith.z), f(max(width, 1e-3))),
                SIMD4(f(w.x), f(w.y), f(w.z), f(spread)),
                SIMD4(f(u.x), f(u.y), f(u.z), f(lean)),
                SIMD4(f(bend), f(latewood), f(latewoodEdge), f(sapwood)),
                color(earlyColor), color(lateColor), color(sapwoodColor),
                SIMD4(f(pores), f(poreLength), f(poreDark), f(rays)),
                SIMD4(f(rayLength), f(rayDark), f(Double(min(knots.count, 8))), f(max(poreSize, 0))),
                SIMD4(octaves[0], octaves[1], octaves[2], octaves[3]),
                SIMD4(octaves[4], octaves[5], f(taper), f(max(knotFlow, 0))),
            ]
            for k in knots.prefix(8) {
                let origin = pith + w * k.along + u * (lean * k.along + bend * k.along * k.along / Double(Shaders.ringsBow))
                let turn = k.round * .pi / 180, rise = k.rise * .pi / 180
                let d = simd_normalize(cos(rise) * (cos(turn) * u + sin(turn) * v) + sin(rise) * w)
                out.append(SIMD4(f(origin.x), f(origin.y), f(origin.z), f(max(k.size, 1e-3))))
                out.append(SIMD4(f(d.x), f(d.y), f(d.z), f(k.start)))
                out.append(SIMD4(f(k.dead), f(k.check), 0, 0))
            }
            return out
        }
    }

    /// A stone's veins as the painter takes them: their numbers in the member's space, laid out in words.
    package struct Veins: Equatable {
        /// The way the main veins' sheets face, and the stretch along it each `veins` of them lie in, px.
        package var way = SIMD3<Double>(1, 0.4, 0.3)
        package var spacing: Double = 120
        /// How many main veins a stretch holds; the first stands in its middle.
        package var veins: Double = 1
        /// The warp's strength an octave, at most six.
        package var warp: [Double] = []
        /// A vein's width, px, how far it swells and thins along it, and how dark its middle is.
        package var width: Double = 4
        package var swell: Double = 0
        package var dark: Double = 0.8
        /// A vein's color and the stone's, in linear light; nil for the surface's own, darkened for a vein.
        package var veinColor: SIMD3<Double>?
        package var groundColor: SIMD3<Double>?
        /// Veinlets a main vein holds in each of its cells, the most a veinlet turns from it, degrees, and how far
        /// one reaches from it, px.
        package var veinlets: Double = 0
        package var veinletAngle: Double = 20
        package var veinletReach: Double = 40
        /// How much a cloud falls off either side of a vein, and how far it reaches, px.
        package var cloud: Double = 0
        package var cloudSize: Double = 30
        /// How far a vein lying deeper is softened, 0 to 1.
        package var depth: Double = 0
        /// How far a vein's strength falls along it to gaps, 0 to 1.
        package var breaks: Double = 0
        /// The stretch along the way between two bands the veins gather into, px, 0 for none; a band's width, px, 0
        /// for a share of the stretch; and how far a band is clouded toward the vein's color, 0 to 1.
        package var bands: Double = 0
        package var bandWidth: Double = 0
        package var bandCloud: Double = 0
        /// The ground's variation, a strength an octave, at most six.
        package var ground: [Double] = []

        package init() {}

        /// The way made unit, and two ways along its sheets.
        package var frame: (way: SIMD3<Double>, u: SIMD3<Double>, v: SIMD3<Double>) {
            let l = simd_length(way)
            let w = l > 1e-12 ? way / l : SIMD3(1, 0, 0)
            let e: SIMD3<Double> = abs(w.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)
            let u = simd_normalize(e - w * simd_dot(e, w))
            return (w, u, simd_cross(w, u))
        }

        /// The numbers as the shader reads them, `Shaders.veinsWords` words.
        package var words: [SIMD4<Float>] {
            let (w, u, _) = frame
            func f(_ x: Double) -> Float { Float(x) }
            func color(_ c: SIMD3<Double>?) -> SIMD4<Float> { c.map { SIMD4(f($0.x), f($0.y), f($0.z), 1) } ?? .zero }
            let warps = (0..<6).map { $0 < warp.count ? f(warp[$0]) : 0 }
            let grounds = (0..<6).map { $0 < ground.count ? f(ground[$0]) : 0 }
            return [
                SIMD4(f(w.x), f(w.y), f(w.z), f(max(spacing, 1e-3))),
                SIMD4(f(u.x), f(u.y), f(u.z), f(max(width, 1e-3))),
                SIMD4(f(veins), f(swell), f(dark), f(veinlets)),
                SIMD4(f(veinletAngle * .pi / 180), f(veinletReach), f(cloud), f(cloudSize)),
                color(veinColor), color(groundColor),
                SIMD4(f(depth), f(breaks), f(bands), f(bandWidth)),
                SIMD4(warps[0], warps[1], warps[2], warps[3]),
                SIMD4(warps[4], warps[5], f(bandCloud), 0),
                SIMD4(grounds[0], grounds[1], grounds[2], grounds[3]),
                SIMD4(grounds[4], grounds[5], 0, 0),
            ]
        }
    }
}

extension PatternPaint {
    /// A cloth's weave as the painter takes it: its numbers on the surface, laid out in words.
    package struct Weave: Equatable {
        /// How the threads cross.
        package enum Cross: Equatable { case plain, twill, satin }
        package var cross = Cross.plain
        /// How many threads a twill's or a satin's float passes, and the angle a twill's line runs at, degrees from
        /// the weft; a line steeper or flatter than a whole step a row is drawn at the nearest such.
        package var count: Double = 2
        package var angle: Double = 45
        /// The space between two threads, px.
        package var pitch: Double = 4
        /// The warp's and the weft's colors, in linear light; nil for the surface's own, a little darker for the weft.
        package var warpColor: SIMD3<Double>?
        package var weftColor: SIMD3<Double>?
        /// How round a thread stands, how much it thickens along its length, how much the dye streaks down the warp
        /// and how much loose fiber lifts off it, each 0 to 1.
        package var profile: Double = 0.5
        package var slubs: Double = 0
        package var streaks: Double = 0
        package var fuzz: Double = 0
        /// Whether a twill or a satin is drawn as threads (`[B11]`): a twill at its written angle by its pick's
        /// length, round floats lit by the bump, the weft in flecks, its rib a feature of its own, and its round
        /// fitted to a whole count of threads on a closed surface. False draws the cells as before.
        package var threads = false
        /// Drawn as threads, how much of each dip's weft the seed hides under the warp beside it at most, and how
        /// strongly a twill's rib stands, each 0 to 1.
        package var flecks: Double = 0
        package var rib: Double = 0

        package init() {}

        /// Drawn as threads, the rule a twill steps by, one pick a thread its angle's way, its pick's length in px
        /// and the inverse of its step taken round its repeat; a satin keeps its own rule and square picks.
        package var threadRule: (repeat: Int, a: Int, b: Int, pick: Double, inverse: Int) {
            let (r, a, b) = rule
            switch cross {
            case .twill:
                let degrees = min(max(abs(angle), Shaders.weaveThreadAngles.lowerBound), Shaders.weaveThreadAngles.upperBound)
                let step = angle < 0 ? -1 : 1
                return (r, 1, step, pitch * tan(degrees * .pi / 180), step)
            default:
                let inverse = (1 ..< max(r, 2)).first { (b * $0) % r == 1 } ?? 1
                return (r, a, b, pitch, inverse)
            }
        }

        /// The repeat and the rule the shader's `pattern_warp_up` reads: the warp is up where a i - b j, taken round
        /// `repeat`, is short of its last.
        package var rule: (repeat: Int, a: Int, b: Int) {
            func gcd(_ x: Int, _ y: Int) -> Int { y == 0 ? abs(x) : gcd(y, x % y) }
            let floats = Int(max(count, 1).rounded())
            switch cross {
            case .plain:
                return (2, 1, 1)
            case .twill:
                let r = max(floats + 1, 3)
                let degrees = min(max(abs(angle), 5), 85)
                let slope = tan(degrees * .pi / 180)
                var a = 1, b = 1
                if degrees <= 45 { b = Int((1 / slope).rounded()) } else { a = Int(slope.rounded()) }
                a = min(max(a, 1), r - 1)
                b = min(max(b, 1), r - 1)
                while a > 1 && gcd(a, r) != 1 { a -= 1 }
                while b > 1 && gcd(b, r) != 1 { b -= 1 }
                return (r, a, angle < 0 ? -b : b)
            case .satin:
                var r = max(floats + 1, 5)
                while true {
                    if let step = (2 ... r - 2).first(where: { gcd($0, r) == 1 }) { return (r, 1, step) }
                    r += 1
                }
            }
        }

        /// The share of its cells the warp is up in.
        package var warpShare: Double { let r = rule.repeat; return Double(r - 1) / Double(r) }

        /// The numbers as the shader reads them, `Shaders.weaveWords` words.
        package var words: [SIMD4<Float>] {
            let (r, a, b) = rule
            func f(_ x: Double) -> Float { Float(x) }
            func color(_ c: SIMD3<Double>?) -> SIMD4<Float> { c.map { SIMD4(f($0.x), f($0.y), f($0.z), 1) } ?? .zero }
            guard threads else {
                return [
                    SIMD4(Float(r), Float(a), Float(b), f(max(pitch, 1e-3))),
                    color(warpColor), color(weftColor),
                    SIMD4(f(profile), f(slubs), f(streaks), f(fuzz)),
                ]
            }
            let t = threadRule
            return [
                SIMD4(Float(t.repeat), Float(t.a), Float(t.b), f(max(pitch, 1e-3))),
                color(warpColor), color(weftColor),
                SIMD4(f(profile), f(slubs), f(streaks), f(fuzz)),
                SIMD4(f(max(t.pick, 1e-3)), Float(t.inverse), 0, f(flecks)),
                SIMD4(f(cross == .twill ? rib : 0), 0, 0, 0),
            ]
        }
    }
}

extension PatternPaint {
    /// Worley's cells as the painter takes them: their numbers in the member's space or on the surface, laid out in
    /// words.
    package struct Cells: Equatable {
        /// A cell's size, px, and how far its seed strays from its lattice cell's middle, 0 to 1.
        package var size: Double = 24
        package var jitter: Double = 1
        /// The palette's four colors in linear light, nil for the surface's own, or for the second to fourth that
        /// times `Shaders.cellsShades`, and the share of cells in each.
        package var colors: [SIMD3<Double>?] = [nil, nil, nil, nil]
        package var shares: [Double] = [1, 0, 0, 0]
        /// How deep the crease where cells meet is, 0 to 1, and how wide, px.
        package var crease: Double = 0
        package var creaseWidth: Double = 1.5

        package init() {}

        /// The numbers as the shader reads them, `Shaders.cellsWords` words.
        package var words: [SIMD4<Float>] {
            func f(_ x: Double) -> Float { Float(x) }
            func color(_ k: Int) -> SIMD4<Float> {
                guard k < colors.count, let c = colors[k] else { return .zero }
                return SIMD4(f(c.x), f(c.y), f(c.z), 1)
            }
            let s = (0..<4).map { $0 < shares.count ? f(max(shares[$0], 0)) : 0 }
            return [
                SIMD4(f(max(size, 1e-3)), f(jitter), f(crease), f(max(creaseWidth, 1e-3))),
                color(0), color(1), color(2), color(3),
                SIMD4(s[0], s[1], s[2], s[3]),
            ]
        }
    }
}
