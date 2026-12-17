import Foundation
import LivenEngine
import simd

/// A cast member's kept `let`s in the cache on disk (`DiskCache`), so they survive a relaunch. Each value is one
/// entry, named by what its cell is keyed by (`CastMembers.KeptCell`) with the member written as a digest of its text
/// in place of the load's serial number for it (`TextIDs`), and by the load's context (`LoadContext`) and whether the
/// member is drawn alone, which every kept `let` may read. A value is written in a format of the cache's own: a tag
/// byte and its numbers' bits, little-endian, a word its length and its bytes, a list its count and its items.
enum KeptDisk {
    static let kind = "kept"

    /// The entry's name for a cell: `context` the load's (`context(_:alone:)`), `member` the cell key's first part
    /// with the member named by its text's digest, and `rest` the rest of the cell key.
    static func name(context: String, member: String, rest: String) -> String {
        var key = DiskKey(kind)
        key.text(context)
        key.text(member)
        key.text(rest)
        return key.name
    }

    /// The part of every entry's name a load gives: its context's text and whether its member is drawn alone.
    static func context(_ text: String, alone: Bool) -> String {
        DiskCache.name(Data("\(alone ? "alone" : "movie")\n\(text)".utf8))
    }

    /// A member as an entry's name writes it: its name and its text's digest.
    static func member(_ name: String, text: String) -> String {
        "\(name)#\(DiskCache.name(Data(text.utf8)))"
    }

    /// The value written as an entry's payload.
    static func encode(_ value: Bingo.Value) -> Data {
        var data = Data()
        func put(_ v: Double) { withUnsafeBytes(of: (v + 0).bitPattern.littleEndian) { data.append(contentsOf: $0) } }
        func count(_ n: Int) { withUnsafeBytes(of: UInt32(n).littleEndian) { data.append(contentsOf: $0) } }
        func write(_ value: Bingo.Value) {
            switch value {
            case .number(let d):
                data.append(0)
                put(d)
            case .point(let x, let y):
                data.append(1)
                put(x); put(y)
            case .point3(let x, let y, let z):
                data.append(2)
                put(x); put(y); put(z)
            case .word(let s):
                data.append(3)
                count(s.utf8.count)
                data.append(contentsOf: Array(s.utf8))
            case .list(let items):
                data.append(4)
                count(items.count)
                items.forEach(write)
            case .turn(let t):
                data.append(5)
                let v = t.quaternion.vector
                put(v.x); put(v.y); put(v.z); put(v.w)
            case .transform(let m):
                data.append(6)
                for c in 0..<4 { for r in 0..<4 { put(m.matrix[c][r]) } }
            }
        }
        write(value)
        return data
    }

    /// The value a payload holds, nil where it holds none or anything after it.
    static func decode(_ data: Data) -> Bingo.Value? {
        let bytes = [UInt8](data)
        var at = 0
        func word<T: FixedWidthInteger>(_: T.Type) -> T? {
            let n = MemoryLayout<T>.size
            guard at + n <= bytes.count else { return nil }
            var v: T = 0
            for k in 0..<n { v |= T(bytes[at + k]) << (8 * k) }
            at += n
            return v
        }
        func number() -> Double? { word(UInt64.self).map(Double.init(bitPattern:)) }
        func numbers(_ n: Int) -> [Double]? {
            var out: [Double] = []
            for _ in 0..<n {
                guard let d = number() else { return nil }
                out.append(d)
            }
            return out
        }
        func read(depth: Int) -> Bingo.Value? {
            guard depth < 64, at < bytes.count else { return nil }
            let tag = bytes[at]
            at += 1
            switch tag {
            case 0: return number().map { .number($0) }
            case 1: return numbers(2).map { .point($0[0], $0[1]) }
            case 2: return numbers(3).map { .point3($0[0], $0[1], $0[2]) }
            case 3:
                guard let n = word(UInt32.self).map(Int.init), at + n <= bytes.count,
                      let s = String(bytes: bytes[at..<at + n], encoding: .utf8) else { return nil }
                at += n
                return .word(s)
            case 4:
                guard let n = word(UInt32.self).map(Int.init), n <= bytes.count else { return nil }
                var items: [Bingo.Value] = []
                items.reserveCapacity(n)
                for _ in 0..<n {
                    guard let item = read(depth: depth + 1) else { return nil }
                    items.append(item)
                }
                return .list(items)
            case 5:
                guard let q = numbers(4) else { return nil }
                // Set as written, not made unit again, so the turn read is the turn kept, bit for bit.
                var turn = Turn3.none
                turn.quaternion = simd_quatd(vector: SIMD4(q[0], q[1], q[2], q[3]))
                return .turn(turn)
            case 6:
                guard let m = numbers(16) else { return nil }
                let columns = (0..<4).map { c in SIMD4(m[4 * c], m[4 * c + 1], m[4 * c + 2], m[4 * c + 3]) }
                return .transform(Transform3(simd_double4x4(columns)))
            default: return nil
            }
        }
        guard let value = read(depth: 0), at == bytes.count else { return nil }
        return value
    }
}
