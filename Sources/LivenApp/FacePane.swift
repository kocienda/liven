// The Property Inspector's Face section, for a selected sprite whose cast member wears a face: the expression it
// wears, then each part's state and how far it is toward it, the lids and the brows as one row while their sides are
// linked and two while they are apart, where the eyes look on a pad, and the head's tilt. Each control is one edit of
// `Facing`, which writes the fewest keys that say the face.
//
// A cast member's window and the Audition show the same section for the member they draw alone (`FaceLooking`): there
// the edits are made on a face set only to look at (`FaceWear`), which draws the member wearing it and writes no file.

import AppKit
import LivenAppCore
import LivenKit

/// A face set only to look at, written to no file: a cast member's window's or the Audition's selected member's.
@MainActor struct FaceLooking {
    /// What the section is built for (`Facing.signature`): it is built again when this changes.
    let signature: String
    /// The rail's title while it is shown with nothing selected; nil to keep the window's.
    let title: String?
    /// The face the member wears as drawn now, with the setting laid over it.
    let face: () -> FaceListing?
    /// The setting, and the member drawn again wearing another.
    let wear: () -> FaceWear
    let show: (FaceWear) -> Void
}

@MainActor enum FacePane {
    /// What the controls read each time they show: the face as drawn now, the file its keys are written in, and where.
    typealias Reading = (face: FaceListing, file: SceneFile, use: SceneFile.Address)

    /// The pane for the sprite `sprite`; nil for a sprite whose cast member has no face.
    static func make(sprite: String, _ ctx: Inspecting) -> NSView? {
        let read = { [weak ctx] () -> Reading? in
            guard let ctx, let one = ctx.one, let file = ctx.file, let face = Facing.face(of: sprite, in: ctx.drawing) else { return nil }
            return (face, file, one)
        }
        return make(read: read, edit: { [weak ctx] in ctx?.edit($0) }, note: nil)
    }

    /// The pane for a member drawn alone, its face set only to look at; nil while it wears none.
    static func make(looking: FaceLooking) -> NSView? {
        let read = { () -> Reading? in looking.face().map { ($0, looking.wear().file, FaceWear.use) } }
        return make(read: read, edit: { looking.show(looking.wear().applying($0)) },
                    note: "Shown only: the cast member's file is not changed.")
    }

    private static func make(read reading: @escaping () -> Reading?, edit made: @escaping (Edit) -> Void, note: String?) -> NSView? {
        guard let first = reading() else { return nil }
        let built = Facing.listing(first.face, of: first.use, in: first.file)
        let read = { () -> (face: FaceListing, listing: Facing.Listing, use: SceneFile.Address)? in
            reading().map { ($0.face, Facing.listing($0.face, of: $0.use, in: $0.file), $0.use) }
        }
        let edit = { (make: (FaceListing, SceneFile.Address) -> Edit) in
            guard let now = read() else { return }
            made(make(now.face, now.use))
        }

        var rows: [NSView] = []
        let names = built.expressions
        var titles: [String?] = [names[0], nil] + names.dropFirst().prefix(built.movie).map { $0 }
        if built.movie > 0 { titles.append(nil) }
        titles += names.dropFirst(1 + built.movie).map { $0 }
        let expression = Choices(titles, width: ShapePane.control, get: { read().flatMap { names.firstIndex(of: $0.listing.expression) } ?? 0 },
                                 set: { i in edit { Facing.choose(names[i], of: $1, face: $0) } })
        rows.append(LabelRow("Expression", expression))
        rows.append(FaceColumnsRow())

        for family in built.families {
            let key = family.key
            let now = { read()?.listing.families.first { $0.key == key } }
            let paired = family.sides.count == 2
            let first = FacePartRow(states: family.sides[0].states, title: {
                paired && now()?.linked == false ? Self.side(family.sides[0].key) : family.title
            }, get: { now()?.sides.first }, set: { value in
                let to = paired && now()?.linked == false ? family.sides[0].key : key
                edit { Facing.set(to, to: value, of: $1, face: $0) }
            }, link: paired ? (get: { now()?.linked ?? true }, set: { linked in
                edit { linked ? Facing.link(key, of: $1, face: $0) : Facing.unlink(key, of: $1, face: $0) }
            }) : nil)
            rows.append(first)
            if paired {
                let right = family.sides[1]
                let second = FacePartRow(states: right.states, title: { Self.side(right.key) }, get: { now()?.sides.last },
                                         set: { value in edit { Facing.set(right.key, to: value, of: $1, face: $0) } }, link: nil,
                                         shown: { now()?.linked == false })
                rows.append(second)
            }
        }

        let pad = GazePad(get: { read()?.listing.gaze ?? [0, 0] }, set: { gaze in edit { Facing.gaze(gaze, of: $1, face: $0) } })
        rows.append(LabelRow("Gaze", pad, height: GazePad.side))
        let tilt = ValueField(in: -90...90, suffix: "°", get: { CGFloat(read()?.listing.tilt ?? 0) },
                              set: { degrees in edit { _, use in Facing.tilt(Double(degrees), of: use) } })
        rows.append(LabelRow("Head tilt", tilt))
        if let note { rows.append(paneNote(note)) }
        return PaneStack("Face", rows)
    }

    /// A side's short name beside its row: `Lid L`, `Brow R`.
    static func side(_ key: String) -> String {
        let words = key.split(separator: "-")
        guard words.count == 2 else { return key }
        return words[0].prefix(1).uppercased() + words[0].dropFirst() + " " + (words[1] == "left" ? "L" : "R")
    }
}

extension LabelRow {
    /// A row whose control is taller than a control row.
    convenience init(_ label: String, _ control: NSView, height: CGFloat) {
        self.init(label, control)
        for c in constraints where c.firstAttribute == .height && c.firstItem === self { c.constant = height }
    }
}

/// The heads over the part rows' two controls: the state each part is in, and how far toward it from its neutral.
final class FaceColumnsRow: NSView {
    init() {
        super.init(frame: .zero)
        let state = paneLabel("State", font: Pane.caption, color: .secondaryLabelColor)
        let amount = paneLabel("Amount", font: Pane.caption, color: .secondaryLabelColor)
        amount.toolTip = "How far each part is from its neutral toward the state chosen: at the left the neutral, at the right the state in full"
        for v in [state, amount] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.bottomAnchor.constraint(equalTo: bottomAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            state.leadingAnchor.constraint(equalTo: leadingAnchor, constant: FacePartRow.popLeading + 4),
            amount.leadingAnchor.constraint(equalTo: leadingAnchor, constant: FacePartRow.popLeading + FacePartRow.popWidth + 6),
        ])
        sized(self, Pane.content, 16)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// One part of a face: its name, the state it is in, how far toward it from its neutral, and for the first row of a
/// pair the button that links the two sides. The amount is offered only for a state other than the neutral, since an
/// amount blends from the neutral and the neutral is the same at every amount.
final class FacePartRow: NSView, Refreshing, Enabling {
    /// Where the state's pop-up stands in the row, and its width, which the column heads line up with.
    static let popLeading: CGFloat = 52, popWidth: CGFloat = 92

    private let name = paneLabel("")
    private let pop = NSPopUpButton(frame: .zero, pullsDown: false)
    private let slider = NSSlider()
    private var linker: FlipButton?
    private let states: [String]
    private let title: () -> String
    private let get: () -> Facing.Side?
    private let set: (Facing.Value) -> Void
    /// Whether the row shows at all; a pair's second row shows only while its sides are apart.
    private let shown: () -> Bool

    init(states: [String], title: @escaping () -> String, get: @escaping () -> Facing.Side?, set: @escaping (Facing.Value) -> Void,
         link: (get: () -> Bool, set: (Bool) -> Void)?, shown: @escaping () -> Bool = { true }) {
        self.states = states
        self.title = title
        self.get = get
        self.set = set
        self.shown = shown
        super.init(frame: .zero)
        pop.font = Pane.label
        pop.addItems(withTitles: states)
        pop.target = self
        pop.action = #selector(chose(_:))
        slider.minValue = 0
        slider.maxValue = 1
        slider.controlSize = .small
        slider.isContinuous = false
        slider.target = self
        slider.action = #selector(slid(_:))
        var views: [NSView] = [name, pop, slider]
        if let link {
            let b = FlipButton(symbol: "link", help: "Set both sides as one", get: link.get, set: link.set)
            linker = b
            views.append(b)
        }
        for v in views {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            name.widthAnchor.constraint(equalToConstant: 48),
            pop.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.popLeading),
            pop.widthAnchor.constraint(equalToConstant: Self.popWidth),
            slider.leadingAnchor.constraint(equalTo: pop.trailingAnchor, constant: 6),
            // Every row's slider ends where a linked row's does, so the sliders line up down the section.
            slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -43),
        ])
        linker?.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true
        sized(self, Pane.content, Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // A section's body is taken out of the window while it is hidden or closed, and the inspector's refresh does not
    // reach it there: the row reads what it shows again as it comes back.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { refresh() }
    }

    @objc private func chose(_ sender: Any?) {
        guard let state = pop.titleOfSelectedItem, state != get()?.value.state else { return }
        set(Facing.Value(state))
    }

    @objc private func slid(_ sender: Any?) {
        guard let now = get()?.value else { return }
        set(Facing.Value(now.state, amount: slider.doubleValue))
    }

    func refresh() {
        isHidden = !shown()
        let text = title()
        name.stringValue = text
        pop.setAccessibilityLabel(text)
        slider.setAccessibilityLabel("\(text) amount")
        guard let side = get() else { return }
        pop.selectItem(withTitle: side.value.state)
        slider.doubleValue = side.value.amount
        slider.isEnabled = isEnabled && side.blends
        slider.toolTip = side.blends
            ? "How far toward \(side.value.state) from the neutral \(side.neutral): at the left \(side.neutral), at the right \(side.value.state) in full"
            : "\(side.neutral) is the neutral, which every amount blends from, so the amount changes nothing here. Choose another state to use it."
    }

    var isEnabled = true {
        didSet {
            name.textColor = isEnabled ? .labelColor : .tertiaryLabelColor
            pop.isEnabled = isEnabled
            slider.isEnabled = isEnabled && get()?.blends != false
            linker?.isEnabled = isEnabled
        }
    }
}

/// Where the eyes look: a square with a knob, its center straight ahead and its edge as far as they go. A drag moves
/// the knob and its release writes the gaze; a double-click puts the eyes straight ahead.
final class GazePad: NSView, Refreshing, Enabling {
    static let side: CGFloat = 64
    private static let knob: CGFloat = 12
    private let get: () -> [Double]
    private let set: ([Double]) -> Void
    /// The gaze shown, the dragged one while a drag runs.
    private var gaze: [Double] = [0, 0]
    private var dragging = false

    init(get: @escaping () -> [Double], set: @escaping ([Double]) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        sized(self, Self.side, Self.side)
        setAccessibilityLabel("Gaze")
        toolTip = "Where the eyes look. Double-click for straight ahead."
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // The gaze's y runs down the frame, as the movie's does.
    override var isFlipped: Bool { true }

    var isEnabled = true { didSet { needsDisplay = true } }

    func refresh() {
        guard !dragging else { return }
        let read = get()
        gaze = read.count == 2 ? read : [0, 0]
        needsDisplay = true
    }

    /// The reach of the knob's center from the pad's.
    private var reach: CGFloat { (Self.side - Self.knob) / 2 - 2 }

    private func gaze(at point: NSPoint) -> [Double] {
        var x = Double((point.x - bounds.midX) / reach), y = Double((point.y - bounds.midY) / reach)
        let length = (x * x + y * y).squareRoot()
        if length > 1 { x /= length; y /= length }
        return [x, y]
    }

    override func draw(_ dirtyRect: NSRect) {
        let box = bounds.insetBy(dx: 0.5, dy: 0.5)
        let well = NSBezierPath(roundedRect: box, xRadius: 6, yRadius: 6)
        NSColor.controlBackgroundColor.setFill()
        well.fill()
        NSColor.separatorColor.setStroke()
        well.stroke()
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: bounds.midX, y: box.minY + 6))
        cross.line(to: NSPoint(x: bounds.midX, y: box.maxY - 6))
        cross.move(to: NSPoint(x: box.minX + 6, y: bounds.midY))
        cross.line(to: NSPoint(x: box.maxX - 6, y: bounds.midY))
        cross.stroke()
        let center = NSPoint(x: bounds.midX + CGFloat(gaze[0]) * reach, y: bounds.midY + CGFloat(gaze[1]) * reach)
        let knob = NSBezierPath(ovalIn: NSRect(x: center.x - Self.knob / 2, y: center.y - Self.knob / 2, width: Self.knob, height: Self.knob))
        (isEnabled ? NSColor.controlAccentColor : NSColor.tertiaryLabelColor).setFill()
        knob.fill()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        if event.clickCount == 2 {
            gaze = [0, 0]
            needsDisplay = true
            return set(gaze)
        }
        dragging = true
        gaze = gaze(at: convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        gaze = gaze(at: convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard dragging else { return }
        dragging = false
        set(gaze)
    }
}
