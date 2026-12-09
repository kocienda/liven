// The system adapter's events: the keys a shoot file may name, the poster that sends keys and clicks to the front of
// the screen, and the stop key that ends a system shoot by hand.
//
// Every event the poster sends is marked with `EventPoster.marker` in its source's user data, so the stop key's tap
// tells a person's key from the shoot's own. The poster asks its `check` before every event, which for a system subject
// is that the subject is frontmost, and its `checkPoint` before every event of the pointer, which is that the point is
// on a window of the subject's own; it refuses everything once stopped, and a key or button it holds is released when
// it is stopped, so a stop in the middle of a chord or a drag leaves nothing held.

import AppKit
import ApplicationServices
import Foundation

/// The keys a system shoot may press, by the ANSI layout's virtual key codes.
public enum SystemKeys {
    /// The named keys, by the name a shoot file writes, compared without case.
    public static let named: [String: CGKeyCode] = [
        "return": 36, "tab": 48, "space": 49, "delete": 51, "escape": 53, "forwarddelete": 117,
        "home": 115, "end": 119, "pageup": 116, "pagedown": 121,
        "left": 123, "right": 124, "down": 125, "up": 126,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111,
    ]

    /// The characters of the ANSI layout's keys, unshifted.
    static let characters: [Character: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13,
        "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25,
        "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38,
        "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "`": 50, " ": 49,
    ]

    /// The characters the ANSI layout types with shift, each with the key it is on.
    static let shifted: [Character: Character] = [
        "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "<": ",", ">": ".", "?": "/", "~": "`",
    ]

    /// The modifiers a key may be pressed with, each with its flag and the key that holds it.
    public static let modifiers: [String: (flag: CGEventFlags, key: CGKeyCode)] = [
        "cmd": (.maskCommand, 55), "shift": (.maskShift, 56), "alt": (.maskAlternate, 58), "ctrl": (.maskControl, 59),
    ]

    /// The key a shoot file's `key` names, a named key or one character, and whether it is typed with shift.
    public static func code(for key: String) -> (code: CGKeyCode, shift: Bool)? {
        if let code = named[key.lowercased()] { return (code, false) }
        guard key.count == 1, let character = key.first else { return nil }
        if let code = characters[character] { return (code, false) }
        if character.isUppercase, let lower = character.lowercased().first, let code = characters[lower] {
            return (code, true)
        }
        if let base = shifted[character], let code = characters[base] { return (code, true) }
        return nil
    }

    /// The flags of a list of modifier names, nil where one is not a modifier.
    public static func flags(_ names: [String]) -> CGEventFlags? {
        var flags: CGEventFlags = []
        for name in names {
            guard let modifier = modifiers[name] else { return nil }
            flags.insert(modifier.flag)
        }
        return flags
    }
}

/// Sends a system shoot's keys and clicks, each after its `check`, and nothing once stopped.
final class EventPoster: @unchecked Sendable {
    /// The user data every event the poster sends carries, so the stop key passes over it.
    static let marker: Int64 = 0x4C69_7665_6E00

    private let lock = NSLock()
    private let source: CGEventSource?
    private let check: () throws -> Void
    private let checkPoint: (CGPoint) throws -> Void
    private var stopped: String?
    /// The keys held down, modifiers and the key between its down and its up, in the order pressed.
    private var heldKeys: [CGKeyCode] = []
    private var heldButton: (button: CGMouseButton, at: CGPoint)?

    init(check: @escaping () throws -> Void, checkPoint: @escaping (CGPoint) throws -> Void = { _ in }) {
        source = CGEventSource(stateID: .privateState)
        self.check = check
        self.checkPoint = checkPoint
    }

    /// Why the poster was stopped, nil while it sends.
    var stopReason: String? { lock.withLock { stopped } }

    /// Stops the poster and releases whatever it holds.
    func stop(_ reason: String) {
        lock.withLock {
            if stopped == nil { stopped = reason }
            releaseHeld()
        }
    }

    /// Releases whatever the poster holds, leaving it able to send.
    func release() {
        lock.withLock { releaseHeld() }
    }

    private func releaseHeld() {
        if let held = heldButton {
            let type: CGEventType = held.button == .right ? .rightMouseUp : .leftMouseUp
            CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: held.at, mouseButton: held.button)
                .map(send)
            heldButton = nil
        }
        for key in heldKeys.reversed() {
            CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false).map(send)
        }
        heldKeys = []
    }

    private func send(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: EventPoster.marker)
        event.post(tap: .cghidEventTap)
    }

    /// Sends one event after the check, refused once stopped; an event of the pointer at `point` is sent only after
    /// `checkPoint` has passed it too.
    private func post(at point: CGPoint? = nil, _ make: () -> CGEvent?) throws {
        try lock.withLock {
            if let stopped { throw SystemSubjectError(stopped) }
            try check()
            if let point { try checkPoint(point) }
            guard let event = make() else { throw SystemSubjectError("macOS made no event") }
            send(event)
        }
    }

    /// Sleeps `seconds` in slices, ending early with the stop's reason.
    func pause(_ seconds: Double) throws {
        let deadline = Posix.now() + seconds
        while true {
            if let stopped = stopReason { throw SystemSubjectError(stopped) }
            let left = deadline - Posix.now()
            if left <= 0 { return }
            usleep(useconds_t(min(left, 0.05) * 1e6))
        }
    }

    /// Presses a key with its modifiers: each modifier down, the key down and up, each modifier up.
    func key(_ code: CGKeyCode, modifiers: [String]) throws {
        var flags: CGEventFlags = []
        for name in modifiers {
            guard let modifier = SystemKeys.modifiers[name] else { throw SystemSubjectError("\(name) is not a modifier") }
            flags.insert(modifier.flag)
            let now = flags
            try post {
                let event = CGEvent(keyboardEventSource: source, virtualKey: modifier.key, keyDown: true)
                event?.type = .flagsChanged
                event?.flags = now
                return event
            }
            lock.withLock { heldKeys.append(modifier.key) }
        }
        for down in [true, false] {
            try post {
                let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
                event?.flags = flags
                return event
            }
            lock.withLock { if down { heldKeys.append(code) } else { heldKeys.removeAll { $0 == code } } }
        }
        for name in modifiers.reversed() {
            guard let modifier = SystemKeys.modifiers[name] else { continue }
            flags.remove(modifier.flag)
            let now = flags
            try post {
                let event = CGEvent(keyboardEventSource: source, virtualKey: modifier.key, keyDown: false)
                event?.type = .flagsChanged
                event?.flags = now
                return event
            }
            lock.withLock { heldKeys.removeAll { $0 == modifier.key } }
        }
    }

    /// Types `text` a character at a time, `delay` seconds apart: each character as its own Unicode string, a newline
    /// as Return.
    func type(_ text: String, delay: Double) throws {
        for (index, character) in text.enumerated() {
            if index > 0 { try pause(delay) }
            if character == "\n" || character == "\r\n" {
                try key(36, modifiers: [])
                continue
            }
            let units = Array(String(character).utf16)
            let code = SystemKeys.characters[Character(character.lowercased())] ?? 0
            for down in [true, false] {
                try post {
                    let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)
                    event?.flags = []
                    event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                    return event
                }
                lock.withLock { if down { heldKeys.append(code) } else { heldKeys.removeAll { $0 == code } } }
            }
        }
    }

    /// Clicks at a point in screen points, top-left origin: the pointer moved there, then `count` clicks.
    func click(at point: CGPoint, button: CGMouseButton, count: Int) throws {
        let (down, up): (CGEventType, CGEventType) = button == .right ? (.rightMouseDown, .rightMouseUp)
            : (.leftMouseDown, .leftMouseUp)
        try post(at: point) {
            CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: button)
        }
        for click in 1...max(1, count) {
            for (type, pressed) in [(down, true), (up, false)] {
                try post(at: point) {
                    let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point,
                                        mouseButton: button)
                    event?.setIntegerValueField(.mouseEventClickState, value: Int64(click))
                    return event
                }
                lock.withLock { heldButton = pressed ? (button, point) : nil }
            }
        }
    }

    /// Drags from one screen point to another in `steps` moves, `delay` seconds apart, the button held between.
    func drag(from start: CGPoint, to end: CGPoint, steps: Int, delay: Double) throws {
        try post(at: start) {
            CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: start, mouseButton: .left)
        }
        try post(at: start) {
            CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: start, mouseButton: .left)
        }
        lock.withLock { heldButton = (.left, start) }
        let count = max(1, steps)
        for step in 1...count {
            try pause(delay)
            let share = Double(step) / Double(count)
            let point = CGPoint(x: start.x + (end.x - start.x) * share, y: start.y + (end.y - start.y) * share)
            try post(at: point) {
                CGEvent(mouseEventSource: source, mouseType: .leftMouseDragged, mouseCursorPosition: point,
                        mouseButton: .left)
            }
            lock.withLock { heldButton = (.left, point) }
        }
        try post(at: end) {
            CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: end, mouseButton: .left)
        }
        lock.withLock { heldButton = nil }
    }
}

/// The stop key: a tap on the session's key events, read on a thread of its own for as long as it is open, that calls
/// its handler once when a person presses Escape. The shoot's own events are passed over by their marker. The tap is an
/// active one that hands every event on unchanged: macOS lets a process with Accessibility make an active tap, so the
/// stop key rests on the agent's Accessibility grant, while a listen-only tap on the keyboard needs Input Monitoring,
/// which the agent does not hold. While Secure Event Input is on, as it is while a password field has the keyboard,
/// macOS hands the tap no keys, so Escape does not stop a shoot then.
public final class StopKey: @unchecked Sendable {
    /// The key that stops a system shoot.
    public static let name = "Escape"
    static let code: Int64 = 53

    private let onStop: () -> Void
    private let lock = NSLock()
    private var fired = false
    private var tap: CFMachPort?
    private var loop: CFRunLoop?
    private var thread: Thread?

    /// Opens the tap, refused where macOS will not make one: a system shoot sends nothing without a way out.
    public init(onStop: @escaping () -> Void) throws {
        self.onStop = onStop
        let ready = DispatchSemaphore(value: 0)
        var failure: String?
        let thread = Thread { [unowned self] in
            let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
            guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                              eventsOfInterest: mask, callback: stopKeyTapped,
                                              userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
                failure = "macOS made no tap on the keyboard"
                ready.signal()
                return
            }
            let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
            let loop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(loop, source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            self.lock.withLock {
                self.tap = tap
                self.loop = loop
            }
            ready.signal()
            CFRunLoopRun()
        }
        thread.name = "liven.stop-key"
        thread.start()
        ready.wait()
        if let failure { throw SystemSubjectError(failure) }
        self.thread = thread
    }

    /// Closes the tap and ends its thread.
    public func close() {
        let (tap, loop) = lock.withLock { (self.tap, self.loop) }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let loop { CFRunLoopStop(loop) }
        lock.withLock {
            self.tap = nil
            self.loop = nil
        }
    }

    deinit { close() }

    fileprivate func tapped(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = lock.withLock({ self.tap }) { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard type == .keyDown, event.getIntegerValueField(.keyboardEventKeycode) == Self.code,
              event.getIntegerValueField(.eventSourceUserData) != EventPoster.marker else { return }
        let first = lock.withLock { () -> Bool in
            defer { fired = true }
            return !fired
        }
        if first { DispatchQueue.global().async(execute: onStop) }
    }
}

private func stopKeyTapped(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                           info: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    if let info { Unmanaged<StopKey>.fromOpaque(info).takeUnretainedValue().tapped(type, event) }
    return Unmanaged.passUnretained(event)
}
