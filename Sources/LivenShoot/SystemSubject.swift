// The system adapter: the subject protocol for an app that knows nothing of Liven, spoken through Accessibility.
//
// It runs in Liven's agent, the process that holds the Accessibility grant. Its window is the app's Accessibility window
// (the main window, else the focused one, else its first), its frame read and its size set through `AXPosition` and
// `AXSize`, and an anchor is an `AnchorQuery` found among the window's elements. Every rect is in points, a window's
// with its origin at the top-left of the window's frame, the same space the cooperative adapter answers in.
//
// A titled window's content is its frame below the standard title bar, the height AppKit gives a titled window's frame
// over its content; a window whose content runs under its title bar is read the same, since Accessibility does not say
// where an app's content starts.
//
// It acts by Accessibility actions first, a button pressed, a menu item picked or a value set, which move no pointer and
// need nothing frontmost, and by synthesized keys and clicks only for what has no action. While a shoot performs it
// holds the front of the screen: the subject is brought to the front, every synthesized event is sent only after the
// adapter sees the subject frontmost, and the stop key, Escape pressed by a person, ends the shoot and releases what is
// held. It quits an app it launched by pressing the app's own Quit menu item.

import AppKit
import ApplicationServices
import Foundation

/// What a system subject could not do.
public struct SystemSubjectError: Error, Equatable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}

public final class SystemSubject: Subject, HoldsTheScreen, @unchecked Sendable {
    /// How often a wait looks again.
    public static let poll: Double = 0.1
    /// How long a window's frame holds still before it counts as settled.
    public static let settledFor: Double = 0.5
    /// The most elements a step's search visits, so a query in a huge tree ends.
    public static let searchLimit = 20_000
    /// How long the subject is given to come to the front.
    public static let frontTimeout: Double = 3
    /// How long a `quiet` wait needs the window's elements unchanged, by default.
    public static let quietFor: Double = 0.5
    /// How long `locate` gives an anchor to appear: a web view builds its Accessibility tree only once it is first
    /// asked, so its content is missing for a moment after its window shows.
    public static let appearsWithin: Double = 5
    /// The pause between typed characters, by default.
    public static let typeDelay: Double = 0.03
    /// The kinds only a system subject acts by: Accessibility actions on an anchor.
    public static let actionKinds = ["press", "set"]
    /// The conditions a system subject waits on.
    public static let conditions = ["settled", "quiet", "exists", "gone"]

    public let app: NSRunningApplication
    /// Whether the app was already running and is driven where it stands: it is never quit.
    public let attached: Bool
    let element: AXUIElement
    private let lock = NSLock()
    /// What sends keys and clicks, made when perform begins with the stop key armed.
    private var poster: EventPoster?
    private var stopKey: StopKey?

    public init(app: NSRunningApplication, attached: Bool) {
        self.app = app
        self.attached = attached
        element = AXUIElementCreateApplication(app.processIdentifier)
    }

    /// Says the adapter reads the app's web content. Chromium, and so every Electron app, keeps its web content out of
    /// the Accessibility tree until a client says so, and hears it only once it has started, so it is said again
    /// each time a search waits; an app that does not know the attribute ignores it.
    func asksForWebContent() {
        AXUIElementSetAttributeValue(element, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    /// The running app a bundle id names, for a shoot that drives one already running; refused where none or several
    /// run, since a shoot drives exactly the app it says.
    public static func running(_ bundleID: String) throws -> NSRunningApplication {
        let found = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).filter { !$0.isTerminated }
        guard let app = found.first else { throw SystemSubjectError("no app with the bundle id \(bundleID) is running") }
        guard found.count == 1 else {
            throw SystemSubjectError("\(found.count) apps with the bundle id \(bundleID) are running; a shoot drives one")
        }
        return app
    }

    /// Waits up to `timeout` seconds for the app to show a window through Accessibility.
    public func waitForWindow(timeout: Double) throws {
        let deadline = Posix.now() + timeout
        while true {
            if (try? mainWindow()) != nil { return }
            guard Posix.now() < deadline else {
                throw SystemSubjectError("\(name) showed no window within \(Int(timeout)) s")
            }
            usleep(useconds_t(Self.poll * 1e6))
        }
    }

    var name: String { app.localizedName ?? app.bundleIdentifier ?? "the app" }

    // MARK: Accessibility reads

    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        guard let value = attribute(element, name) else { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
    }

    static func actions(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
        return (names as? [String]) ?? []
    }

    /// An element's frame in screen points, top-left origin of the main display.
    static func frame(_ element: AXUIElement) -> CGRect? {
        guard let position = attribute(element, kAXPositionAttribute), let size = attribute(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: point, size: extent)
    }

    /// The app's window: its main window, else its focused one, else its first.
    func mainWindow() throws -> AXUIElement {
        for name in [kAXMainWindowAttribute, kAXFocusedWindowAttribute] {
            if let value = Self.attribute(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() {
                return value as! AXUIElement
            }
        }
        var windows: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windows)
        if error == .apiDisabled {
            throw SystemSubjectError("macOS refused an Accessibility read of \(name): Liven's agent lacks the "
                + "Accessibility grant, which `liven grants --request` asks for")
        }
        guard let first = (windows as? [AXUIElement])?.first else { throw SystemSubjectError("\(name) has no window") }
        return first
    }

    /// The height of a window's title bar: the standard titled frame's over its content, for a standard window.
    static func titleBar(_ window: AXUIElement) -> Double {
        guard string(window, kAXSubroleAttribute) == kAXStandardWindowSubrole else { return 0 }
        return standardTitleBar
    }

    /// The standard title bar's height, the height AppKit gives a titled window's frame over its content.
    public static var standardTitleBar: Double {
        let content = NSRect(x: 0, y: 0, width: 100, height: 100)
        return NSWindow.frameRect(forContentRect: content, styleMask: [.titled]).height - content.height
    }

    /// The process whose window is frontmost at `point`, in screen points from the top-left of the main display: the
    /// first window the window server lists front to back that holds the point and is drawn, whatever its layer, so
    /// a menu, a panel or the Dock above the subject's window is what the point is on.
    static func owner(at point: CGPoint) -> (pid: pid_t, name: String)? {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        for info in list {
            guard let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds), rect.contains(point),
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32 else { continue }
            return (pid, info[kCGWindowOwnerName as String] as? String ?? "pid \(pid)")
        }
        return nil
    }

    /// The check before every event of the pointer: the point is on a window of the subject's own, or the shoot stops
    /// rather than click whatever stands there.
    func checkOwns(_ point: CGPoint) throws {
        let owner = Self.owner(at: point)
        guard owner?.pid == app.processIdentifier else {
            throw SystemSubjectError("(\(Int(point.x)), \(Int(point.y))) is not on a window of \(name)"
                + (owner.map { " (\($0.name)'s is there)" } ?? "")
                + ": the shoot stops rather than click another app")
        }
    }

    /// The window numbers of the app's on-screen windows at `frame`, matched through the window server's list.
    func windowNumbers(at frame: CGRect) -> [Int] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        var exact: [Int] = []
        var others: [Int] = []
        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? Int32) == app.processIdentifier,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let number = info[kCGWindowNumber as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds) else { continue }
            let close = abs(rect.minX - frame.minX) < 1 && abs(rect.minY - frame.minY) < 1
                && abs(rect.width - frame.width) < 1 && abs(rect.height - frame.height) < 1
            if close { exact.append(number) } else { others.append(number) }
        }
        return exact + others
    }

    /// Pixels a point on the display that holds most of `frame`.
    static func scale(at frame: CGRect) -> Double {
        let screens = NSScreen.screens
        guard let main = screens.first else { return 2 }
        // NSScreen's frames have a bottom-left origin; turn the window's over the main display's height.
        let flipped = CGRect(x: frame.minX, y: main.frame.height - frame.maxY, width: frame.width, height: frame.height)
        let best = screens.max { a, b in
            a.frame.intersection(flipped).width * a.frame.intersection(flipped).height
                < b.frame.intersection(flipped).width * b.frame.intersection(flipped).height
        }
        return Double((best ?? main).backingScaleFactor)
    }

    // MARK: The front of the screen

    /// The process of the app macOS has frontmost, read through Accessibility and else the workspace.
    static func frontmostPID() -> pid_t? {
        let system = AXUIElementCreateSystemWide()
        if let focused = attribute(system, kAXFocusedApplicationAttribute), CFGetTypeID(focused) == AXUIElementGetTypeID() {
            var pid: pid_t = 0
            if AXUIElementGetPid(focused as! AXUIElement, &pid) == .success { return pid }
        }
        return NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    var isFrontmost: Bool { Self.frontmostPID() == app.processIdentifier }

    /// The check before every synthesized event: the subject is frontmost, or the shoot stops.
    func checkFrontmost() throws {
        guard isFrontmost else {
            let front = Self.frontmostPID().flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName }
            throw SystemSubjectError("\(name) is no longer frontmost" + (front.map { " (\($0) is)" } ?? "")
                + ": the shoot stops rather than send keys or clicks to another app")
        }
    }

    /// Brings the subject and its window to the front, waiting until macOS has it frontmost.
    func bringToFront() throws {
        AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        if let window = try? mainWindow() {
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        }
        app.activate()
        let deadline = Posix.now() + Self.frontTimeout
        while !isFrontmost {
            guard Posix.now() < deadline else {
                throw SystemSubjectError("\(name) did not come to the front within \(Int(Self.frontTimeout)) s")
            }
            usleep(useconds_t(Self.poll * 1e6))
        }
    }

    /// Brings the subject to the front and arms the stop key; refused where the key cannot be armed, since a system
    /// shoot sends no event without a way out.
    public func performBegins(stop: @escaping (String) -> Void) throws {
        try bringToFront()
        // A subject gone before its poster checks nothing it could be frontmost as, so the check fails rather than pass.
        let gone = SystemSubjectError("the subject is gone: the shoot sends no more keys or clicks")
        let poster = EventPoster(check: { [weak self] in
            guard let self else { throw gone }
            try self.checkFrontmost()
        }, checkPoint: { [weak self] point in
            guard let self else { throw gone }
            try self.checkOwns(point)
        })
        let reason = "stopped by the stop key (\(StopKey.name))"
        let key: StopKey
        do {
            key = try StopKey {
                poster.stop(reason)
                stop(reason)
            }
        } catch {
            throw SystemSubjectError("the stop key could not be armed (\(error)): a system shoot sends no event without it")
        }
        lock.withLock {
            self.poster = poster
            self.stopKey = key
        }
    }

    /// Closes the stop key and releases anything held.
    public func performEnds() {
        let (poster, key) = lock.withLock { () -> (EventPoster?, StopKey?) in
            defer {
                self.poster = nil
                self.stopKey = nil
            }
            return (self.poster, self.stopKey)
        }
        key?.close()
        poster?.release()
    }

    /// The poster, for an act that synthesizes events: only while the shoot performs, with the stop key armed.
    func events() throws -> EventPoster {
        guard let poster = lock.withLock({ poster }) else {
            throw SystemSubjectError("a system subject sends keys and clicks only while the shoot performs, with its "
                + "stop key armed")
        }
        return poster
    }

    /// Why perform was stopped by hand, nil while it runs.
    var stopReason: String? { lock.withLock { poster }?.stopReason }

    // MARK: The protocol

    public func hello() throws -> Hello {
        let bundle = app.bundleURL.flatMap { Bundle(url: $0) }
        let version = bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let raw: [String: Any] = [
            "protocol": 1, "name": name, "bundleId": app.bundleIdentifier ?? "", "version": version,
            "capabilities": ["window", "locate", "settled"], "verbs": ["hello"] + ShootSpec.coreVerbs + ["quit"], "adapter": "system",
            "pid": Int(app.processIdentifier), "attached": attached,
        ]
        return try CoreAnswers.hello(raw)
    }

    public func window() throws -> WindowState {
        try CoreAnswers.window(windowAnswer())
    }

    func windowAnswer() throws -> [String: Any] {
        let window = try mainWindow()
        guard let frame = Self.frame(window) else { throw SystemSubjectError("\(name)'s window has no frame") }
        let bar = Self.titleBar(window)
        return [
            "contentSize": ["width": Double(frame.width), "height": max(0, Double(frame.height) - bar)],
            "frame": ["x": Double(frame.minX), "y": Double(frame.minY), "width": Double(frame.width),
                      "height": Double(frame.height)],
            "scale": Self.scale(at: frame),
            "windowNumbers": windowNumbers(at: frame),
        ]
    }

    public func setContentSize(width: Double, height: Double) throws -> [Double] {
        try CoreAnswers.contentSize(setContentSizeAnswer(width: width, height: height))
    }

    func setContentSizeAnswer(width: Double, height: Double) throws -> [String: Any] {
        let window = try mainWindow()
        var size = CGSize(width: width, height: height + Self.titleBar(window))
        guard let value = AXValueCreate(.cgSize, &size) else { throw SystemSubjectError("cannot make a size") }
        let error = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
        guard error == .success else {
            throw SystemSubjectError("\(name) refused its window's size through Accessibility (\(error.rawValue))")
        }
        let content = try windowAnswer()["contentSize"] as! [String: Any]
        return content
    }

    public func locate(_ anchor: String) throws -> Rect {
        try CoreAnswers.locate(locateAnswer(anchor))
    }

    func locateAnswer(_ anchor: String) throws -> [String: Any] {
        // Only an element not there yet is waited for: an anchor that is no query is refused at once.
        guard AnchorQuery(anchor: anchor) != nil else {
            throw SystemSubjectError("the anchor \(anchor) is not an Accessibility query")
        }
        let deadline = Posix.now() + Self.appearsWithin
        var answered: (AXUIElement, AnchorQuery)?
        while true {
            asksForWebContent()
            answered = try? element(answering: anchor)
            guard answered == nil, Posix.now() < deadline else { break }
            usleep(useconds_t(Self.poll * 1e6))
        }
        let (found, query) = try answered ?? element(answering: anchor)
        let window = try mainWindow()
        guard let windowFrame = Self.frame(window) else { throw SystemSubjectError("\(name)'s window has no frame") }
        guard let frame = Self.frame(found) else {
            throw SystemSubjectError("the element \(query.text) has no frame")
        }
        return ["x": Double(frame.minX - windowFrame.minX), "y": Double(frame.minY - windowFrame.minY),
                "width": Double(frame.width), "height": Double(frame.height)]
    }

    /// The element of the window an anchor's query answers, or nil where none does.
    func lookUp(_ query: AnchorQuery) throws -> AXUIElement? {
        var current = try mainWindow()
        for step in query.steps {
            guard let found = Self.find(step, beneath: current) else { return nil }
            current = found
        }
        return current
    }

    /// The element an anchor, an `AnchorQuery` as its `anchor` writes it, answers; refused where none does.
    func element(answering anchor: String) throws -> (AXUIElement, AnchorQuery) {
        guard let query = AnchorQuery(anchor: anchor) else {
            throw SystemSubjectError("the anchor \(anchor) is not an Accessibility query")
        }
        let window = try mainWindow()
        var current = window
        for (index, step) in query.steps.enumerated() {
            guard let found = Self.find(step, beneath: current) else {
                let path = query.steps[...index].map(\.text).joined(separator: " > ")
                throw SystemSubjectError("no element of \(name)'s window answers \(path)")
            }
            current = found
        }
        return (current, query)
    }

    /// The first element beneath `root`, depth first in the app's order of children, that answers `step`.
    static func find(_ step: AnchorQuery.Step, beneath root: AXUIElement) -> AXUIElement? {
        var stack = children(root).reversed() as [AXUIElement]
        var visited = 0
        while let element = stack.popLast(), visited < searchLimit {
            visited += 1
            if step.matches(role: string(element, kAXRoleAttribute), title: string(element, kAXTitleAttribute),
                            identifier: string(element, kAXIdentifierAttribute), value: string(element, kAXValueAttribute),
                            description: string(element, kAXDescriptionAttribute)) {
                return element
            }
            stack.append(contentsOf: children(element).reversed())
        }
        return nil
    }

    // MARK: Acts

    /// The query an act's fields name: the shoot file's anchor made a query as `query`, or a query written whole as
    /// `anchor`, as a setup program sends one.
    static func query(in fields: [String: Any]) -> String? {
        (fields["query"] as? String) ?? (fields["anchor"] as? String)
    }

    /// A point in window points made a point on the screen.
    func screenPoint(x: Double, y: Double) throws -> CGPoint {
        guard let frame = Self.frame(try mainWindow()) else { throw SystemSubjectError("\(name)'s window has no frame") }
        return CGPoint(x: frame.minX + x, y: frame.minY + y)
    }

    static func point(_ value: Any?) -> (x: Double, y: Double)? {
        guard let table = value as? [String: Any], let x = ShootSpec.number(table["x"]),
              let y = ShootSpec.number(table["y"]) else { return nil }
        return (x, y)
    }

    /// Performs an act and answers when it was delivered. `press`, `set` and `menu` are Accessibility actions; `key`,
    /// `type`, `click` and `drag` are synthesized events, each sent only while the subject is frontmost.
    public func act(_ fields: [String: Any]) throws -> Any {
        guard let kind = fields["kind"] as? String else { throw SystemSubjectError("an act takes a `kind`") }
        let delivered: [String: Any] = ["deliveredAt": Date().timeIntervalSince1970 * 1000,
                                        "uptimeMs": ProcessInfo.processInfo.systemUptime * 1000]
        if let stopped = stopReason { throw SystemSubjectError(stopped) }
        switch kind {
        case "press":
            guard let anchor = Self.query(in: fields) else { throw SystemSubjectError("press takes an `anchor`") }
            let (found, query) = try element(answering: anchor)
            if Self.actions(found).contains(kAXPressAction) {
                let error = AXUIElementPerformAction(found, kAXPressAction as CFString)
                guard error == .success else {
                    throw SystemSubjectError("\(name) refused the press of \(query.text) (\(error.rawValue))")
                }
            } else {
                // No action to press it by: a click at its middle, the one place a press means.
                guard let frame = Self.frame(found) else { throw SystemSubjectError("\(query.text) has no frame") }
                try events().click(at: CGPoint(x: frame.midX, y: frame.midY), button: .left, count: 1)
            }
        case "set":
            guard let anchor = Self.query(in: fields) else { throw SystemSubjectError("set takes an `anchor`") }
            guard let value = fields["value"] else { throw SystemSubjectError("set takes a `value`") }
            let (found, query) = try element(answering: anchor)
            let error = AXUIElementSetAttributeValue(found, kAXValueAttribute as CFString, value as CFTypeRef)
            guard error == .success else {
                throw SystemSubjectError("\(name) refused the value of \(query.text) (\(error.rawValue))")
            }
        case "menu":
            guard let path = fields["path"] as? [String], !path.isEmpty else {
                throw SystemSubjectError("a system subject picks a menu item by its `path` of titles")
            }
            try pick(menu: path)
        case "key":
            guard let named = fields["key"] as? String, let key = SystemKeys.code(for: named) else {
                throw SystemSubjectError("key takes a `key`, a character or a named key")
            }
            var modifiers = (fields["modifiers"] as? [String]) ?? []
            if key.shift, !modifiers.contains("shift") { modifiers.append("shift") }
            try events().key(key.code, modifiers: modifiers)
        case "type":
            guard let text = fields["text"] as? String else { throw SystemSubjectError("type takes a `text`") }
            let delay = ShootSpec.number(fields["delayMs"]).map { $0 / 1000 } ?? Self.typeDelay
            try events().type(text, delay: delay)
        case "click":
            let point: CGPoint
            if let anchor = Self.query(in: fields) {
                let (found, query) = try element(answering: anchor)
                guard let frame = Self.frame(found) else { throw SystemSubjectError("\(query.text) has no frame") }
                point = CGPoint(x: frame.midX, y: frame.midY)
            } else if let x = ShootSpec.number(fields["x"]), let y = ShootSpec.number(fields["y"]) {
                point = try screenPoint(x: x, y: y)
            } else {
                throw SystemSubjectError("click takes an `anchor`, or `x` and `y` in window points")
            }
            let button: CGMouseButton = (fields["button"] as? String) == "right" ? .right : .left
            let count = ShootSpec.number(fields["clickCount"]).map { Int($0) } ?? 1
            try events().click(at: point, button: button, count: count)
        case "drag":
            guard let from = Self.point(fields["from"]), let to = Self.point(fields["to"]) else {
                throw SystemSubjectError("drag takes `from` and `to`, each `{x, y}` in window points")
            }
            let steps = ShootSpec.number(fields["steps"]).map { Int($0) } ?? 10
            let delay = ShootSpec.number(fields["stepDelayMs"]).map { $0 / 1000 } ?? 0.016
            try events().drag(from: try screenPoint(x: from.x, y: from.y), to: try screenPoint(x: to.x, y: to.y),
                              steps: steps, delay: delay)
        default:
            throw SystemSubjectError("a system subject does not act by `\(kind)`")
        }
        return delivered
    }

    /// The menu bar's items, or a menu item's: the items of the menu it opens.
    static func menuItems(of element: AXUIElement) -> [AXUIElement] {
        let kids = children(element)
        if kids.count == 1, string(kids[0], kAXRoleAttribute) == kAXMenuRole { return children(kids[0]) }
        return kids
    }

    /// Whether a menu item's title answers a title a path names: the same words, or the same words before a tab, since
    /// an app that draws its own key equivalents (Sublime Text's) writes them into the title after one.
    public static func menuTitle(_ itemTitle: String?, answers title: String) -> Bool {
        guard let itemTitle else { return false }
        if itemTitle == title { return true }
        guard let tab = itemTitle.firstIndex(of: "\t") else { return false }
        return itemTitle[..<tab] == title
    }

    func menuBar() throws -> AXUIElement {
        guard let bar = Self.attribute(element, kAXMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else {
            throw SystemSubjectError("\(name) shows no menu bar through Accessibility")
        }
        return bar as! AXUIElement
    }

    /// Presses the menu item a path of titles names, from the menu bar down, by its Accessibility action.
    func pick(menu path: [String]) throws {
        var current = try menuBar()
        for (index, title) in path.enumerated() {
            guard let item = Self.menuItems(of: current).first(where: {
                Self.menuTitle(Self.string($0, kAXTitleAttribute), answers: title)
            })
            else {
                throw SystemSubjectError("\(name)'s menus have no item \(path[...index].joined(separator: " ▸ "))")
            }
            current = item
        }
        if (Self.attribute(current, kAXEnabledAttribute) as? Bool) == false {
            throw SystemSubjectError("\(name)'s menu item \(path.joined(separator: " ▸ ")) is disabled")
        }
        let error = AXUIElementPerformAction(current, kAXPressAction as CFString)
        guard error == .success else {
            throw SystemSubjectError("\(name) refused the menu item \(path.joined(separator: " ▸ ")) (\(error.rawValue))")
        }
    }

    // MARK: Waits

    /// `settled`: the window's frame unchanged for `settledFor` seconds; `quiet`: its elements unchanged for `quietFor`.
    public func wait(_ condition: String, timeout: Double) throws -> Bool {
        try wait(condition, query: nil, quiet: Self.quietFor, timeout: timeout)
    }

    func wait(_ condition: String, query: AnchorQuery?, quiet: Double, timeout: Double) throws -> Bool {
        let probe: () -> Int?
        let holdFor: Double
        switch condition {
        case "settled":
            probe = { [self] in (try? mainWindow()).flatMap(Self.frame).map { "\($0)".hashValue } }
            holdFor = Self.settledFor
        case "quiet":
            probe = { [self] in (try? mainWindow()).map(Self.fingerprint) }
            holdFor = quiet
        case "exists", "gone":
            guard let query else { throw SystemSubjectError("\(condition) takes an `anchor`") }
            let wanted = condition == "exists"
            let deadline = Posix.now() + timeout
            while true {
                if let stopped = stopReason { throw SystemSubjectError(stopped) }
                asksForWebContent()
                if ((try? lookUp(query)) != nil) == wanted { return true }
                guard Posix.now() < deadline else { return false }
                usleep(useconds_t(Self.poll * 1e6))
            }
        default:
            throw SystemSubjectError("a system subject waits on \(Self.conditions.joined(separator: ", ")), "
                + "not `\(condition)`")
        }
        let deadline = Posix.now() + timeout
        var last: Int?
        var since = Posix.now()
        while Posix.now() < deadline {
            if let stopped = stopReason { throw SystemSubjectError(stopped) }
            let now = probe()
            if now != last {
                last = now
                since = Posix.now()
            } else if now != nil, Posix.now() - since >= holdFor {
                return true
            }
            usleep(useconds_t(Self.poll * 1e6))
        }
        return false
    }

    /// A hash of a window's elements as they stand, their roles, titles, values and frames, up to `searchLimit` of them.
    static func fingerprint(_ window: AXUIElement) -> Int {
        var hasher = Hasher()
        var stack = [window]
        var visited = 0
        while let element = stack.popLast(), visited < searchLimit {
            visited += 1
            hasher.combine(string(element, kAXRoleAttribute))
            hasher.combine(string(element, kAXTitleAttribute))
            hasher.combine(string(element, kAXValueAttribute))
            hasher.combine(frame(element).map { "\($0)" })
            stack.append(contentsOf: children(element).reversed())
        }
        return hasher.finalize()
    }

    public func call(_ verb: String, _ fields: [String: Any], timeout: Double) throws -> Any {
        switch verb {
        case "hello": return try hello().raw
        case "window.get": return try windowAnswer()
        case "window.setContentSize":
            guard let width = ShootSpec.number(fields["width"]), let height = ShootSpec.number(fields["height"]) else {
                throw SystemSubjectError("window.setContentSize takes `width` and `height`")
            }
            return try setContentSizeAnswer(width: width, height: height)
        case "locate":
            guard let anchor = Self.query(in: fields) else { throw SystemSubjectError("locate takes `anchor`") }
            return try locateAnswer(anchor)
        case "act": return try act(fields)
        case "wait":
            let condition = fields["condition"] as? String ?? "settled"
            let ms = ShootSpec.number(fields["timeoutMs"]) ?? timeout * 1000
            var query: AnchorQuery?
            if let anchor = Self.query(in: fields) {
                guard let read = AnchorQuery(anchor: anchor) else {
                    throw SystemSubjectError("the anchor \(anchor) is not an Accessibility query")
                }
                query = read
            }
            let quiet = ShootSpec.number(fields["quietMs"]).map { $0 / 1000 } ?? Self.quietFor
            return ["held": try wait(condition, query: query, quiet: quiet, timeout: ms / 1000)]
        case "quit":
            try quit()
            return [String: Any]()
        default:
            throw SystemSubjectError("a system subject has no verb \(verb)")
        }
    }

    // MARK: Quit

    /// The app's own Quit: the menu item whose key equivalent is ⌘Q.
    func quitItem() -> AXUIElement? {
        guard let bar = try? menuBar() else { return nil }
        for menu in Self.menuItems(of: bar) {
            for item in Self.menuItems(of: menu) where Self.string(item, kAXMenuItemCmdCharAttribute)?.uppercased() == "Q" {
                let modifiers = (Self.attribute(item, kAXMenuItemCmdModifiersAttribute) as? NSNumber)?.intValue ?? 0
                if modifiers == 0 { return item }
            }
        }
        return nil
    }

    /// Quits an app Liven launched by pressing its own Quit menu item, as a person choosing Quit would; one with no
    /// such item is left to the conductor, which ends its process. An app that was already running is left as it
    /// stands.
    public func quit() throws {
        guard !attached else { return }
        guard let item = quitItem() else { throw SystemSubjectError("\(name) has no Quit menu item") }
        let error = AXUIElementPerformAction(item, kAXPressAction as CFString)
        guard error == .success else { throw SystemSubjectError("\(name) refused its Quit (\(error.rawValue))") }
    }
}
