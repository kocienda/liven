import Foundation

extension Bingo {
    /// A list's items, as `Value.list` holds them: a list of numbers alone, of points alone or of points in depth
    /// alone kept as plain doubles, 8, 16 or 24 bytes an item, and any other list as its values. Read as a
    /// collection of values either way, so a reader never asks which; two lists of the same items are equal
    /// however each is held.
    public struct List: RandomAccessCollection, Equatable, ExpressibleByArrayLiteral {
        @usableFromInline enum Storage: Equatable {
            case values([Value])
            /// One double an item.
            case numbers([Double])
            /// Two doubles an item, x then y.
            case points([Double])
            /// Three doubles an item, x, y then z.
            case points3([Double])
        }

        /// Set only by the list's own methods; internal rather than `private(set)`, since `append` and `subscript` are
        /// inlined where they are called, which is what a list built item by item costs least through.
        @usableFromInline var storage: Storage
        /// The items a list made empty was asked to hold room for, taken up once its first item says its kind.
        @usableFromInline var wanted = 0

        public init() { storage = .numbers([]) }

        public init(arrayLiteral elements: Value...) { self.init(elements) }

        /// The same items in storage of its own, shared with no other list: a flat row reads a kept list through its
        /// own copy, since every thread retaining and releasing one shared buffer makes them wait on one another.
        func owned() -> List {
            var copy = self
            switch storage {
            case .values(let v): copy.storage = .values(v.withUnsafeBufferPointer { Array($0) })
            case .numbers(let d): copy.storage = .numbers(d.withUnsafeBufferPointer { Array($0) })
            case .points(let d): copy.storage = .points(d.withUnsafeBufferPointer { Array($0) })
            case .points3(let d): copy.storage = .points3(d.withUnsafeBufferPointer { Array($0) })
            }
            return copy
        }

        /// The values held packed where they are all of one packable kind.
        public init(_ values: [Value]) {
            storage = .values(values)
            guard let first = values.first else { storage = .numbers([]); return }
            switch first {
            case .number:
                var d: [Double] = []
                d.reserveCapacity(values.count)
                for v in values { guard case .number(let x) = v else { return }; d.append(x) }
                storage = .numbers(d)
            case .point:
                var d: [Double] = []
                d.reserveCapacity(values.count * 2)
                for v in values { guard case .point(let x, let y) = v else { return }; d.append(x); d.append(y) }
                storage = .points(d)
            case .point3:
                var d: [Double] = []
                d.reserveCapacity(values.count * 3)
                for v in values { guard case .point3(let x, let y, let z) = v else { return }; d.append(x); d.append(y); d.append(z) }
                storage = .points3(d)
            default: return
            }
        }

        /// The bytes one item takes held as `value` is: 8, 16 or 24 for a packed kind and a whole value otherwise.
        static func width(of value: Value) -> Int {
            switch value {
            case .number: 8
            case .point: 16
            case .point3: 24
            default: MemoryLayout<Value>.stride
            }
        }

        public var startIndex: Int { 0 }
        @inlinable public var endIndex: Int {
            switch storage {
            case .values(let v): v.count
            case .numbers(let d): d.count
            case .points(let d): d.count / 2
            case .points3(let d): d.count / 3
            }
        }

        @inlinable public subscript(i: Int) -> Value {
            switch storage {
            case .values(let v): v[i]
            case .numbers(let d): .number(d[i])
            case .points(let d): .point(d[2 * i], d[2 * i + 1])
            case .points3(let d): .point3(d[3 * i], d[3 * i + 1], d[3 * i + 2])
            }
        }

        /// The items as values, for a reader that keeps them as an array.
        public var values: [Value] {
            if case .values(let v) = storage { return v }
            return Array(self)
        }

        /// Room for `n` items, taken up now where the list's kind is known and at its first item where it is empty.
        public mutating func reserveCapacity(_ n: Int) {
            if isEmpty { wanted = n; return }
            switch storage {
            case .values(var v): storage = .numbers([]); v.reserveCapacity(n); storage = .values(v)
            case .numbers(var d): storage = .numbers([]); d.reserveCapacity(n); storage = .numbers(d)
            case .points(var d): storage = .numbers([]); d.reserveCapacity(2 * n); storage = .points(d)
            case .points3(var d): storage = .numbers([]); d.reserveCapacity(3 * n); storage = .points3(d)
            }
        }

        /// `value` added at the end: packed while it is of the list's kind, and the list held as values from the
        /// first item that is not.
        @inlinable public mutating func append(_ value: Value) {
            if isEmpty {
                let n = Swift.max(wanted, 1)
                wanted = 0
                switch value {
                case .number(let x): var d: [Double] = []; d.reserveCapacity(n); d.append(x); storage = .numbers(d)
                case .point(let x, let y): var d: [Double] = []; d.reserveCapacity(2 * n); d.append(x); d.append(y); storage = .points(d)
                case .point3(let x, let y, let z): var d: [Double] = []; d.reserveCapacity(3 * n); d.append(x); d.append(y); d.append(z); storage = .points3(d)
                default: var v: [Value] = []; v.reserveCapacity(n); v.append(value); storage = .values(v)
                }
                return
            }
            // Each case takes its array out of `storage` before appending, so the array has one owner and the
            // append is made in place. The switch is over `storage` alone: a tuple would hold a second reference
            // for the switch's length and copy the whole array at every item.
            switch storage {
            case .numbers(var d):
                if case .number(let x) = value { storage = .values([]); d.append(x); storage = .numbers(d); return }
            case .points(var d):
                if case .point(let x, let y) = value { storage = .values([]); d.append(x); d.append(y); storage = .points(d); return }
            case .points3(var d):
                if case .point3(let x, let y, let z) = value { storage = .values([]); d.append(x); d.append(y); d.append(z); storage = .points3(d); return }
            case .values(var v):
                storage = .values([]); v.append(value); storage = .values(v); return
            }
            // An item of another kind: the list is held as values from here on.
            var v = Array(self)
            v.append(value)
            storage = .values(v)
        }

        public static func == (a: List, b: List) -> Bool {
            switch (a.storage, b.storage) {
            case (.numbers(let x), .numbers(let y)), (.points(let x), .points(let y)), (.points3(let x), .points3(let y)): return x == y
            case (.values(let x), .values(let y)): return x == y
            default: return a.count == b.count && zip(a, b).allSatisfy { $0 == $1 }
            }
        }
    }
}

extension Bingo.Value {
    /// A list of `values`, held packed where they are all of one packable kind.
    public static func list(_ values: [Bingo.Value]) -> Bingo.Value { .list(Bingo.List(values)) }
}

extension Bingo {
    /// The most bytes one list may hold: half the Mac's memory, past which a list is refused in words before it is
    /// made rather than left to end the process.
    static let listBytesLimit = Double(ProcessInfo.processInfo.physicalMemory) / 2

    /// The refusal of a list of `count` items `width` bytes each, nil where it fits under `listBytesLimit`.
    static func listTooLarge(count: Double, width: Int) -> String? {
        let bytes = count * Double(width)
        guard bytes > listBytesLimit else { return nil }
        let gb = { (b: Double) in String(format: "%.1f GB", b / 1_073_741_824) }
        return "a list this Mac can hold: \(String(format: "%.0f", count)) items would take \(gb(bytes)), past half its memory (\(gb(listBytesLimit)))"
    }
}
