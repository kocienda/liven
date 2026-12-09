import Foundation

/// The adapter for an app that cooperates: the subject protocol spoken over the socket the app opens for Liven.
public final class CooperativeSubject: Subject {
    /// How long a call waits for its answer unless it says otherwise.
    public static let callTimeout: Double = 30
    /// How much longer than its own timeout a `wait` is given to answer.
    public static let waitGrace: Double = 5

    /// How long a call with `fields` waits for its answer: a verb that carries its own deadline as `timeoutMs` is given
    /// that and `waitGrace` more, a `wait` that names none the subject's own 5 s and the grace, and any other verb
    /// `callTimeout`.
    public static func timeout(for verb: String, _ fields: [String: Any]) -> Double {
        if let ms = ShootSpec.number(fields["timeoutMs"]), ms >= 0 { return ms / 1000 + waitGrace }
        return verb == "wait" ? 5 + waitGrace : callTimeout
    }

    public let client: WireClient

    public init(client: WireClient) {
        self.client = client
    }

    public func hello() throws -> Hello {
        try CoreAnswers.hello(client.call("hello", timeout: Self.callTimeout))
    }

    public func window() throws -> WindowState {
        try CoreAnswers.window(client.call("window.get", timeout: Self.callTimeout))
    }

    public func setContentSize(width: Double, height: Double) throws -> [Double] {
        try CoreAnswers.contentSize(client.call("window.setContentSize", ["width": width, "height": height],
                                                timeout: Self.callTimeout))
    }

    public func locate(_ anchor: String) throws -> Rect {
        try CoreAnswers.locate(client.call("locate", ["anchor": anchor], timeout: Self.callTimeout))
    }

    public func act(_ fields: [String: Any]) throws -> Any {
        try client.call("act", fields, timeout: Self.callTimeout)
    }

    public func wait(_ condition: String, timeout: Double) throws -> Bool {
        // The protocol's wait takes its deadline in milliseconds.
        try CoreAnswers.wait(client.call("wait", ["condition": condition, "timeoutMs": Int((timeout * 1000).rounded())],
                                         timeout: timeout + Self.waitGrace))
    }

    public func call(_ verb: String, _ fields: [String: Any], timeout: Double) throws -> Any {
        try client.call(verb, fields, timeout: timeout)
    }

    public func quit() throws {
        try client.call("quit", timeout: Self.callTimeout)
    }
}
