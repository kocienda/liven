import Foundation

/// A subject: an app Liven drives through the subject protocol, version 1.
///
/// One contract, two adapters: `CooperativeSubject` speaks it over the socket an app opens for Liven, and a system
/// adapter for an app that cooperates with nothing implements the same calls through Accessibility. Rects are in
/// points; window points have their origin at the top-left of the window's frame, title bar included.
public protocol Subject: AnyObject {
    func hello() throws -> Hello
    func window() throws -> WindowState
    /// Sets the window's content size in points, answering the size granted.
    func setContentSize(width: Double, height: Double) throws -> [Double]
    /// The rect of an anchor, a string the subject defines, in window points.
    func locate(_ anchor: String) throws -> Rect
    /// Performs an act: its `kind` and the kind's fields. Answers the subject's `value`.
    func act(_ fields: [String: Any]) throws -> Any
    /// Waits for a condition, `settled` or one the subject defines; whether it held within `timeout` seconds.
    func wait(_ condition: String, timeout: Double) throws -> Bool
    /// Any verb, a core one or the app's own `<app>.<verb>`, answered as the subject answers it.
    func call(_ verb: String, _ fields: [String: Any], timeout: Double) throws -> Any
    /// Asks the subject to quit; it exits after answering.
    func quit() throws
}

/// What a subject says of itself.
public struct Hello {
    public let `protocol`: Int
    public let name: String
    public let bundleID: String
    public let version: String
    public let capabilities: [String]
    /// The app's own verbs, each `<app>.<verb>`.
    public let verbs: [String]
    /// The answer as it came, for the shoot's record.
    public let raw: [String: Any]
}

/// The subject's window as it stands.
public struct WindowState {
    /// The content size in points.
    public let content: [Double]
    /// The window's frame `[x, y, w, h]` in screen points, top-left origin of the main display.
    public let frame: [Double]
    /// Pixels a point.
    public let scale: Double
    /// The window numbers, main first.
    public let windows: [Int]
    public let raw: [String: Any]
}

/// A rect in points.
public struct Rect: Equatable {
    public var x: Double
    public var y: Double
    public var w: Double
    public var h: Double

    public init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    public var array: [Double] { [x, y, w, h] }
}

/// An answer that does not say what the protocol says it says.
public struct AnswerError: Error, Equatable, CustomStringConvertible {
    public let verb: String
    public let field: String
    public let problem: String

    public var description: String { "\(verb) answered \(field) \(problem)" }
}

/// The one decoder per verb of the subject protocol's answers: the one place a change of a field's name or kind is
/// reconciled, whoever implements the subject.
public enum CoreAnswers {
    private static func object(_ verb: String, _ answer: Any) throws -> [String: Any] {
        guard let object = answer as? [String: Any] else {
            throw AnswerError(verb: verb, field: "value", problem: "that is not an object")
        }
        return object
    }

    /// A JSON number, not `true` or `false`, which Foundation also reads as `NSNumber`.
    static func numeric(_ value: Any) -> NSNumber? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number
    }

    private static func number(_ verb: String, _ object: [String: Any], _ field: String) throws -> Double {
        guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
        guard let number = numeric(value) else {
            throw AnswerError(verb: verb, field: field, problem: "that is not a number")
        }
        return number.doubleValue
    }

    private static func string(_ verb: String, _ object: [String: Any], _ field: String) throws -> String {
        guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
        guard let string = value as? String else {
            throw AnswerError(verb: verb, field: field, problem: "that is not a string")
        }
        return string
    }

    private static func strings(_ verb: String, _ object: [String: Any], _ field: String) throws -> [String] {
        guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
        guard let strings = value as? [String] else {
            throw AnswerError(verb: verb, field: field, problem: "that is not a list of strings")
        }
        return strings
    }

    private static func numbers(_ verb: String, _ object: [String: Any], _ field: String, count: Int?) throws -> [Double] {
        guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
        guard let list = value as? [Any],
              let numbers = Optional(list.compactMap { numeric($0)?.doubleValue }),
              numbers.count == list.count else {
            throw AnswerError(verb: verb, field: field, problem: "that is not a list of numbers")
        }
        if let count, numbers.count != count {
            throw AnswerError(verb: verb, field: field, problem: "with \(numbers.count) numbers, not \(count)")
        }
        return numbers
    }

    public static func hello(_ answer: Any) throws -> Hello {
        let object = try object("hello", answer)
        let version = try number("hello", object, "protocol")
        guard version == version.rounded(), abs(version) < Double(Int32.max) else {
            throw AnswerError(verb: "hello", field: "protocol", problem: "that is not a whole number")
        }
        return Hello(protocol: Int(version), name: try string("hello", object, "name"),
                     bundleID: try string("hello", object, "bundleId"), version: try string("hello", object, "version"),
                     capabilities: try strings("hello", object, "capabilities"),
                     verbs: try strings("hello", object, "verbs"), raw: object)
    }

    /// A `{width, height}` object as `[w, h]`.
    private static func size(_ verb: String, _ object: [String: Any], _ field: String) throws -> [Double] {
        guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
        guard let size = value as? [String: Any] else {
            throw AnswerError(verb: verb, field: field, problem: "that is not an object {width, height}")
        }
        return [try number(verb, size, "width"), try number(verb, size, "height")]
    }

    /// An `{x, y, width, height}` object, the field itself or, with `field` nil, the whole answer, as `[x, y, w, h]`.
    private static func rect(_ verb: String, _ object: [String: Any], _ field: String?) throws -> [Double] {
        let rect: [String: Any]
        if let field {
            guard let value = object[field] else { throw AnswerError(verb: verb, field: field, problem: "missing") }
            guard let inner = value as? [String: Any] else {
                throw AnswerError(verb: verb, field: field, problem: "that is not an object {x, y, width, height}")
            }
            rect = inner
        } else {
            rect = object
        }
        return try ["x", "y", "width", "height"].map { try number(verb, rect, $0) }
    }

    /// `window.get`'s answer: `contentSize` `{width, height}`, `frame` `{x, y, width, height}` in screen points,
    /// `scale`, and `windowNumbers`, the main window first, as Tug's subject door answers it.
    public static func window(_ answer: Any) throws -> WindowState {
        let object = try object("window.get", answer)
        return WindowState(content: try size("window.get", object, "contentSize"),
                           frame: try rect("window.get", object, "frame"),
                           scale: try number("window.get", object, "scale"),
                           windows: try numbers("window.get", object, "windowNumbers", count: nil).map { Int($0) },
                           raw: object)
    }

    /// `window.setContentSize`'s answer, the size granted: `{width, height}`.
    public static func contentSize(_ answer: Any) throws -> [Double] {
        let object = try object("window.setContentSize", answer)
        return [try number("window.setContentSize", object, "width"), try number("window.setContentSize", object, "height")]
    }

    /// `locate`'s answer, the anchor's rect in window points: `{x, y, width, height}`.
    public static func locate(_ answer: Any) throws -> Rect {
        let rect = try rect("locate", try object("locate", answer), nil)
        return Rect(x: rect[0], y: rect[1], w: rect[2], h: rect[3])
    }

    public static func wait(_ answer: Any) throws -> Bool {
        let object = try object("wait", answer)
        guard let held = object["held"] else { throw AnswerError(verb: "wait", field: "held", problem: "missing") }
        guard let bool = held as? Bool else { throw AnswerError(verb: "wait", field: "held", problem: "that is not true or false") }
        return bool
    }
}
