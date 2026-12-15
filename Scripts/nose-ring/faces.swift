import Foundation
import simd
typealias V3 = SIMD3<Double>
let here = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] + "/" : "./"
func pairs(_ id: String) -> [(Double, Double)] {
    let text = try! String(contentsOfFile: here + "tr/\(id).txt", encoding: .utf8)
    let line = text.split(separator: "\n").last { $0.hasPrefix("0.00  through") }!
    var nums: [Double] = [], cur = ""
    for ch in line.dropFirst(13) { if ch.isNumber || ch == "-" || ch == "." || ch == "e" { cur.append(ch) } else if !cur.isEmpty { nums.append(Double(cur)!); cur = "" } }
    return stride(from: 0, to: nums.count - 1, by: 2).map { (nums[$0] / 1000, nums[$0 + 1] / 1000) }
}
func line(_ id: String) -> [V3] { let a = pairs(id + "-a"), b = pairs(id + "-b"); return a.indices.map { V3(a[$0].0, a[$0].1, b[$0].0) } }
func one(_ n: String) -> V3 { line("f-" + n)[0] }
struct Frame { var c: V3, l: V3, m: V3, nf: V3, L: Double, S: Double
    func to(_ p: V3) -> V3 {
        let d = p - c, lc = simd_dot(d, l), mc = simd_dot(d, m), depth = -simd_dot(d, nf)
        var lo = -min(L, S) + 1e-9, hi = 200.0
        for _ in 0..<80 { let o = (lo + hi) / 2, f = pow(lc / (L + o), 2) + pow(mc / (S + o), 2) - 1; if f > 0 { lo = o } else { hi = o } }
        let o = (lo + hi) / 2
        return V3(atan2(mc / (S + o), lc / (L + o)) * 180 / .pi, o, depth)
    }
    func from(_ s: V3) -> V3 { let t = s.x * .pi / 180; return c + (L + s.y) * cos(t) * l + (S + s.y) * sin(t) * m - s.z * nf }
}
// faces: the person's ring setting as a plate's two faces, written from B3a's formula sheet (`sample.sh`'s fine set,
// `lcE(1, a, k)`): the sheet stated at the stations, each face 0.35 to either side of it along the sheet's normal
// blurred over `sigma` mm, shut round over 0.35 mm at both ends, every point in the rim's own frame; and checked by
// the member's own interpolation (across, a cubic through nine places even in k; along, a cubic through the
// stations at their own a with tangents from the neighbors). `faces <work> check|write <sigma> [grow]`, the traces read
// from `<work>/tr/` and `setting.txt` and `ring.bingo` written into `<work>`; `setting.sh` runs it.
let C = one("NC"), nfv = simd_normalize(one("NF")), l0 = one("ND")
let lv = simd_normalize(l0 - simd_dot(l0, nfv) * nfv), mv = simd_cross(nfv, lv)
let num = pairs("f-NUM-a")[0], RL = num.0, RS = num.1
let rim = Frame(c: C, l: lv, m: mv, nf: nfv, L: RL, S: RS)
let fine = (0...16).map { line("s-fine-\($0)") }
let args = CommandLine.arguments, mode = args[2], sigma = Double(args[3])!, grow = args.count > 4 && args[4] == "grow"
let half = 0.35, closeL = 0.35
var qs = Set(stride(from: 0, through: 240, by: 12)); for e in [0, 1, 2, 3, 4, 6, 8, 12, 16, 20] { qs.insert(e); qs.insert(240 - e) }; for e in stride(from: 84, through: 132, by: 4) { qs.insert(e) }
let Q = qs.sorted(), A = Q.map { Double($0) / 240 }, N = A.count
func cr(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ t: Double) -> V3 {
    let t2 = t * t, t3 = t2 * t
    return a * (-0.5 * t3 + t2 - 0.5 * t) + b * (1.5 * t3 - 2.5 * t2 + 1) + c * (-1.5 * t3 + 2 * t2 + 0.5 * t) + d * (0.5 * t3 - 0.5 * t2)
}
/// The member's interpolation of a grid [station][place] at (a, k).
func interp(_ P: [[V3]], _ a: Double, _ k: Double) -> V3 {
    func across(_ i: Int) -> V3 {
        let kk = (k + 1) * 4, j = max(0, min(7, Int(kk.rounded(.down)))), t = kk - Double(j), r = P[i]
        let b = r[j], c = r[j + 1], a = j > 0 ? r[j - 1] : 2 * b - c, d = j < 7 ? r[j + 2] : 2 * c - b
        return cr(a, b, c, d, t)
    }
    var i = 0; while i < N - 2 && a > A[i + 1] { i += 1 }
    let v0 = across(i), v1 = across(i + 1)
    let vm = i > 0 ? across(i - 1) : v0, vp = i + 2 < N ? across(i + 2) : v1
    let t0 = i == 0 ? (v1 - v0) / (A[1] - A[0]) : (v1 - vm) / (A[i + 1] - A[i - 1])
    let t1 = i + 2 == N ? (v1 - v0) / (A[i + 1] - A[i]) : (vp - v0) / (A[i + 2] - A[i])
    let h = A[i + 1] - A[i], t = max(0, min(1, (a - A[i]) / h)), t2 = t * t, t3 = t2 * t
    return (2 * t3 - 3 * t2 + 1) * v0 + (t3 - 2 * t2 + t) * h * t0 + (-2 * t3 + 3 * t2) * v1 + (t3 - t2) * h * t1
}
func rounded(_ g: [[V3]]) -> [[V3]] {   // to the rim's frame, 0.01 degree and 0.001 mm, and back
    var S = g.map { $0.map { rim.to($0) } }, prev = S[0][0].x
    for i in S.indices { for j in S[i].indices {
        let ref = j > 0 ? S[i][j - 1].x : prev
        while S[i][j].x - ref > 180 { S[i][j].x -= 360 }; while S[i][j].x - ref < -180 { S[i][j].x += 360 }
        if j == 0 { prev = S[i][j].x }
        S[i][j] = V3((S[i][j].x * 100).rounded() / 100, (S[i][j].y * 1000).rounded() / 1000, (S[i][j].z * 1000).rounded() / 1000)
    } }
    return S
}
// 1. the sheet at the stations, as the setting will state it, and read densely by the member's interpolation
let mid = rounded(Q.map { q in stride(from: 0, through: 16, by: 2).map { fine[$0][q] } }).map { $0.map { rim.from($0) } }
let QA = 961, KA = 33
let Md = (0..<KA).map { kj in (0..<QA).map { interp(mid, Double($0) / 960, -1 + Double(kj) / 16) } }
// 2. its normal, from neighbors, then blurred by distance over sigma
var nd = [[V3]](repeating: [V3](repeating: V3(), count: QA), count: KA)
for kj in 0..<KA { for q in 0..<QA {
    let q0 = max(0, q - 1), q1 = min(QA - 1, q + 1), k0 = max(0, kj - 1), k1 = min(KA - 1, kj + 1)
    nd[kj][q] = -simd_normalize(simd_cross(Md[kj][q1] - Md[kj][q0], Md[k1][q] - Md[k0][q]))
} }
var nb = nd
if sigma > 0 {
    DispatchQueue.concurrentPerform(iterations: KA) { kj in
        var row = [V3](repeating: V3(), count: QA)
        for q in 0..<QA {
            var s = V3(); let p = Md[kj][q]
            for k2 in max(0, kj - 8)...min(KA - 1, kj + 8) { for q2 in max(0, q - 40)...min(QA - 1, q + 40) {
                let d2 = simd_distance_squared(Md[k2][q2], p); if d2 > 9 * sigma * sigma { continue }
                s += exp(-d2 / (2 * sigma * sigma)) * nd[k2][q2]
            } }
            row[q] = simd_normalize(s)
        }
        nb.withUnsafeMutableBufferPointer { $0[kj] = row }
    }
}
// 3. the faces at the stations
let L0 = simd_distance(Md[16][1], Md[16][0]) * 960, L1 = simd_distance(Md[16][QA - 1], Md[16][QA - 2]) * 960
func thick(_ a: Double) -> Double { let x = min(1, a * L0 / closeL, (1 - a) * L1 / closeL); return 2 * half * sqrt(max(0, 1 - (1 - x) * (1 - x))) }
func face(_ sgn: Double) -> [[V3]] {
    Q.map { q in (0..<9).map { j in
        let kj = 4 * j, qd = 4 * q, n = nb[kj][qd], c = max(0.3, simd_dot(n, nd[kj][qd]))
        return Md[kj][qd] + sgn * 0.5 * thick(Double(q) / 240) * (grow ? 1 / c : 1) * n
    } }
}
let SA = rounded(face(1)), SB = rounded(face(-1))
let FA = SA.map { $0.map { rim.from($0) } }, FB = SB.map { $0.map { rim.from($0) } }
// 4. checks, on the member's interpolation of the two faces
func ptTri(_ p: V3, _ a: V3, _ b: V3, _ c: V3) -> V3 {
    let ab = b - a, ac = c - a, ap = p - a
    let d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap); if d1 <= 0 && d2 <= 0 { return a }
    let bp = p - b, d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp); if d3 >= 0 && d4 <= d3 { return b }
    let vc = d1 * d4 - d3 * d2; if vc <= 0 && d1 >= 0 && d3 <= 0 { return a + d1 / (d1 - d3) * ab }
    let cp = p - c, d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp); if d6 >= 0 && d5 <= d6 { return c }
    let vb = d5 * d2 - d1 * d6; if vb <= 0 && d2 >= 0 && d6 <= 0 { return a + d2 / (d2 - d6) * ac }
    let va = d3 * d6 - d5 * d4; if va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0 { return b + (d4 - d3) / ((d4 - d3) + (d5 - d6)) * (c - b) }
    let dn = 1 / (va + vb + vc); return a + ab * (vb * dn) + ac * (vc * dn)
}
func gaps(_ g: [[V3]], _ s: [[V3]], win: Int = 10) -> [Double] {
    let J = g.count, Qn = g[0].count, SJ = s.count, SQ = s[0].count
    var out = [Double](repeating: 0, count: J * Qn)
    DispatchQueue.concurrentPerform(iterations: J) { j in
        for q in 0..<Qn {
            let p = g[j][q], qq = Int(Double(q) * Double(SQ - 1) / Double(Qn - 1)), jj = Int(Double(j) * Double(SJ - 1) / Double(max(1, J - 1)))
            var best = Double.infinity
            for j0 in max(0, jj - win)..<min(SJ - 1, jj + win) { for q0 in max(0, qq - win)..<min(SQ - 1, qq + win) {
                best = min(best, simd_distance(p, ptTri(p, s[j0][q0], s[j0][q0 + 1], s[j0 + 1][q0])), simd_distance(p, ptTri(p, s[j0 + 1][q0], s[j0][q0 + 1], s[j0 + 1][q0 + 1])))
            } }
            out[j * Qn + q] = best
        }
    }
    return out
}
func stats(_ g: [Double]) -> String { let s = g.sorted(); return String(format: "median %.3f, 99 in 100 within %.3f, largest %.3f", s[s.count / 2], s[s.count * 99 / 100], s.last!) }
let fa = (0..<KA).map { kj in (0..<QA).map { interp(FA, Double($0) / 960, -1 + Double(kj) / 16) } }
let fb = (0..<KA).map { kj in (0..<QA).map { interp(FB, Double($0) / 960, -1 + Double(kj) / 16) } }
let mm = (0..<KA).map { kj in (0..<QA).map { 0.5 * (fa[kj][$0] + fb[kj][$0]) } }
print(String(format: "sigma %.2f%@: the middle sheet, (A + B) / 2, against B3a's formula sheet: %@", sigma, grow ? " grown" : "", stats(gaps(mm, fine) + gaps(fine, mm))))
// folds: a face's own orientation against the way it was laid (from B toward A)
var turned: [String: Int] = [:]
for kj in 1..<(KA - 1) { for q in 1..<(QA - 1) {
    let up = fa[kj][q] - fb[kj][q]; if simd_length(up) < 0.2 { continue }
    for (fi, f) in [fa, fb].enumerated() {
        if simd_dot(simd_cross(f[kj][q + 1] - f[kj][q - 1], f[kj + 1][q] - f[kj - 1][q]), up) >= 0 {
            turned[String(format: "%@ a %.2f", fi == 0 ? "outer" : "inner", (Double(q) / 960 * 100).rounded() / 100), default: 0] += 1 }
    }
} }
print("  faces turned over: \(turned.values.reduce(0, +)) " + turned.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
let lo = 20, hi = QA - 20
let tA = gaps(fa.map { Array($0[lo..<hi]) }, fb.map { Array($0[lo..<hi]) }), tB = gaps(fb.map { Array($0[lo..<hi]) }, fa.map { Array($0[lo..<hi]) })
let ts = (tA + tB).sorted()
print(String(format: "  thickness square, face to face, a 0.02 to 0.98: least %.3f, 1 in 100 under %.3f, median %.3f, most %.3f", ts.first!, ts[ts.count / 100], ts[ts.count / 2], ts.last!))
var lean = 0.0; for kj in 0..<KA { for q in 0..<QA { lean = max(lean, acos(min(1, simd_dot(nb[kj][q], nd[kj][q])))) } }
print(String(format: "  the faces' way leans from the sheet's normal by up to %.1f deg", lean * 180 / .pi))
if mode == "write" {
    var out = "# The person's ring, written by Scripts/nose-ring/faces.swift from B3a's formula sheet `lcE(1, a, k)`: the plate's two faces,\n# each 0.35 mm from the sheet along its normal blurred over \(sigma) mm, shut round over \(closeL) mm at both ends. In the rim's own frame:\n# middle `nzNc`, long axis `nzNd` (clock 0), facing `nzNf`, half sizes \(RL) by \(RS) mm. Each line: a, then nine places across from\n# the upper edge (k -1) to the lower (k 1) on the outer face and the same on the inner, each clock (degrees), out (mm), depth (mm).\n"
    for i in Q.indices { out += String(format: "%.4f", A[i]); for v in SA[i] + SB[i] { out += String(format: "  %.2f %.3f %.3f", v.x, v.y, v.z) }; out += "\n" }
    try! out.write(toFile: here + "setting.txt", atomically: true, encoding: .utf8)
    print("wrote setting.txt, \(N) stations by 9 by 2 faces")
}
if mode == "write" {
    // the member's lines: the stations' a, and each face's points, station by station, nine across each
    func tri(_ v: V3) -> String { String(format: "[%.2f, %.3f, %.3f]", v.x, v.y, v.z) }
    var b = "# THE RING'S SETTING FOR THE PERSON, written by `Scripts/nose-ring/setting.sh` (`faces.swift`, sigma \(sigma)\(grow ? ", grown" : "")) from B3a's formula sheet\n"
    b += "# `lcE(1, a, k)` and not typed (`notes/skin/nose-ring-readings.md`). `rgA` the stations' share of the strip's length; `rgSO` and\n"
    b += "# `rgSI` the plate's outer and inner faces, station by station, nine places a station across from the upper edge to the\n"
    b += "# lower, each [clock (degrees), out from the rim (mm), depth (mm)] in the rim's own frame. Each face stands 0.35 mm off\n"
    b += "# the sheet along its normal blurred over \(sigma) mm\(grow ? ", farther where that way leans off the normal," : "") and the two close over \(closeL) mm at both ends.\n"
    b += "let rgA = [" + A.map { String(format: "%.6f", $0) }.joined(separator: ", ") + "]\n"
    b += "let rgSO = [" + SA.flatMap { $0 }.map(tri).joined(separator: ", ") + "]\n"
    b += "let rgSI = [" + SB.flatMap { $0 }.map(tri).joined(separator: ", ") + "]\n"
    try! b.write(toFile: here + "ring.bingo", atomically: true, encoding: .utf8)
    print("wrote ring.bingo")
}
