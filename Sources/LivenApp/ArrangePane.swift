// The inspector's Arrange panes, on Keynote's layout: Position (X and Y), Size (Width and Height, or a Scale or a
// Fit) and Rotate (the dial and Angle). Each shows what the file says in the key that holds the thing at the playhead
// (`Measuring`), with a caption naming that key where it is not the resting one, and a typed number is set whole in
// it. While the thing or a group it is in is in motion the three are grayed under one line saying so, as the canvas
// refuses the drag. Under them, for a shape: its Shadow, and the group it is In and the part it is On as plain text,
// which are shown and not changed here; for a shape, a group or a use, its Material, a pop-up of the materials the style may
// name; and for a shape or a group, its Clip, a pop-up of the outlines the scene
// names. A thing's name is the Name pane's (`NamePane`), which heads its panes.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum ArrangePane {
    /// The panes for the lone thing selected; `shape` adds the Shadow, In and On of a shape.
    static func panes(_ ctx: Inspecting, shape: Bool) -> [NSView] {
        let head = ArrangeHead(wrappingLabelWithString: "")
        head.font = Pane.caption
        head.textColor = .secondaryLabelColor
        head.isSelectable = false
        head.preferredMaxLayoutWidth = Pane.content
        sized(head, Pane.content, nil)
        head.context = ctx

        let far = -100000.0...100000.0
        func number(_ measure: Measuring.Measure, in range: ClosedRange<Double> = far, step: CGFloat = 1, fraction: Int = 0, suffix: String = "",
                    _ value: @escaping (Measuring.Reading) -> Double) -> ValueField {
            let field = ValueField(in: CGFloat(range.lowerBound)...CGFloat(range.upperBound), step: step, fraction: fraction, width: Pane.wideField, suffix: suffix,
                                   get: { [weak head] in CGFloat(head.map { value($0.now) } ?? 0) },
                                   set: { [weak ctx] in ctx?.measure(measure, Double($0)) })
            // A measure written as a formula shows it, and is edited as text.
            field.expression = { [weak ctx] in ctx?.measureExpression(measure) }
            field.commitExpression = { [weak ctx] in ctx?.measure(measure, typed: $0) }
            field.refresh()
            return field
        }
        func caption() -> NSTextField {
            let l = paneLabel("", font: Pane.caption, color: .secondaryLabelColor)
            l.isHidden = true
            return sized(l, Pane.content, 14)
        }
        func row(_ fields: [(String, NSView)]) -> Beside {
            Beside(fields.map { Captioned($0.0, width: Pane.wideField, $0.1) }, gap: 12, height: Pane.control + 16)
        }

        let x = number(.x) { $0.x }, y = number(.y) { $0.y }
        let placeKey = caption()

        let width = number(.width, in: 1...100000) { r in
            switch r.size {
            case .pair(let w, _), .one(let w, _): return w
            default: return 0
            }
        }
        let height = number(.height, in: 1...100000) { r in
            switch r.size {
            case .pair(_, let h), .one(_, let h): return h
            default: return 0
            }
        }
        let scale = number(.scale, in: 0.01...100, step: 0.05, fraction: 2) { r in
            if case .scale(let k) = r.size { return k }
            return 1
        }
        let fit = number(.fit, in: 1...100000) { r in
            if case .fit(let f) = r.size { return f }
            return 1
        }
        let sides = row([("Width", width), ("Height", height)])
        let scaled = row([("Scale", scale)])
        let fitted = row([("Fit", fit)])
        let use = number(.size, in: 1...100000) { r in
            if case .height(let h) = r.size { return h }
            return 1
        }
        let heighted = row([("Size", use)])
        let sizeKey = caption()

        let dial = AngleDial(get: { [weak head] in CGFloat(head?.now.angle ?? 0) }, set: { [weak ctx] in ctx?.measure(.angle, Double($0)) })
        let angle = number(.angle, in: -360...360, suffix: "°") { $0.angle }
        let turn = Beside([dial, Captioned("Angle", width: Pane.wideField, angle)], gap: 12, height: Pane.control + 16)
        let angleKey = caption()

        // The head is the first view of the first pane, so it reads the thing before any field shows its number.
        head.apply = { reading, writes in
            @MainActor func enable(_ field: ValueField, _ on: Bool) { if field.isEnabled != on { field.isEnabled = on } }
            @MainActor func say(_ label: NSTextField, _ key: String?) {
                label.stringValue = key ?? ""
                label.isHidden = key == nil
            }
            var one = false, form = 0
            switch reading.size {
            case .pair: break
            case .one: one = true
            case .scale: form = 1
            case .fit: form = 2
            case .height: form = 3
            }
            sides.isHidden = form != 0
            scaled.isHidden = form != 1
            fitted.isHidden = form != 2
            heighted.isHidden = form != 3
            for field in [x, y, width, scale, fit, use, angle] { enable(field, writes) }
            // A size of one number has a height the shape gives: it is shown and not typed.
            enable(height, writes && !one)
            if dial.isEnabled != writes { dial.isEnabled = writes }
            say(placeKey, reading.placeKey)
            say(sizeKey, reading.sizeKey)
            say(angleKey, reading.angleKey)
        }

        let position = PaneStack("Position", [head, row([("X", x), ("Y", y)]), placeKey])
        // Position, Size and Rotate are sections of their own, refreshed in any order and Position perhaps closed, so
        // Size and Rotate each read the thing again before their fields show its numbers.
        let size = PaneStack("Size", [sides, scaled, fitted, heighted, sizeKey])
        ArrangeReader.put(head, before: size)
        // Its skew at rest, two whole degrees, a shape's or a group's; [0, 0] writes no key.
        func skewField(_ axis: Int) -> ValueField {
            ValueField(in: -89...89, step: 1, fraction: 0, width: Pane.wideField, suffix: "°", get: { [weak ctx] in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return 0 }
                return CGFloat(Measuring.skew(of: one, in: file)[axis])
            }, set: { [weak ctx] v in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return }
                var k = Measuring.skew(of: one, in: file)
                k[axis] = Double(v)
                ctx.edit(Measuring.setSkew(k, of: one))
            })
        }
        let skew = row([("Skew X", skewField(0)), ("Skew Y", skewField(1))])
        // A shape's pivot: the point of its box `at` places, which it turns, scales and skews about. Setting one keeps
        // the box where it stands.
        let pivot = LabelRow("Pivot", NamesChoice(width: ShapePane.control, none: "Center", names: { Scene.pivotNames.filter { $0 != "center" } }, get: { [weak ctx] in
            guard let ctx, let one = ctx.one, let file = ctx.file else { return nil }
            return Measuring.pivot(of: one, in: file)
        }, set: { [weak ctx] name in
            guard let ctx, let one = ctx.one, let rest = (ctx.document?.scene?.drawing as? Scene)?.rest(at: one) else { return }
            ctx.edit(Measuring.setPivot(name, of: one, rest: rest))
        }))
        let rotate = PaneStack("Rotate", [turn, angleKey, skew] + (shape ? [ctx.held(pivot, StateFields.allows(.pivot))] : []))
        ArrangeReader.put(head, before: rotate)
        let clip = LabelRow("Clip", NamesChoice(width: ShapePane.control, none: "None", names: { [weak ctx] in
            guard let ctx, let file = ctx.file else { return [] }
            return FieldValue.outlines(in: file, except: ctx.one)
        }, get: { [weak ctx] in ctx?.written("clip") as? String }, set: { [weak ctx] in ctx?.set("clip", named: "Clip", $0) }))
        // A trace is a clip to another shape's line as far as it is drawn: the same names, beside it.
        let trace = LabelRow("Trace", NamesChoice(width: ShapePane.control, none: "None", names: { [weak ctx] in
            guard let ctx, let file = ctx.file else { return [] }
            return FieldValue.outlines(in: file, except: ctx.one)
        }, get: { [weak ctx] in ctx?.written("trace") as? String }, set: { [weak ctx] in ctx?.set("trace", named: "Trace", $0) }))
        // What it is made of, a shape's, a group's or a use's alike: the materials the style may name, None taking the key out.
        // Its items a submenu a family, the family first and its members under it.
        let material = LabelRow(ShapeFields.material.label, NamesChoice(width: ShapePane.control, none: "None", names: { [weak ctx] in
            ShapeFields.materials(in: ctx?.env?.style)
        }, groups: { [weak ctx] in
            ShapeFields.materialFamilies(in: ctx?.env?.style).map { ($0.family, $0.members) }
        }, get: { [weak ctx] in ctx?.written(ShapeFields.material.key) as? String }, set: { [weak ctx] name in
            guard let ctx, let one = ctx.one else { return }
            ctx.edit(ShapeFields.setMaterial(name, of: one))
        }))
        // How much of it shows at rest, a shape's or a group's alike: 1 is as painted, and writes no key.
        let opacityNow = { [weak ctx] () -> CGFloat in
            guard let ctx, let one = ctx.one, let file = ctx.file else { return 1 }
            return CGFloat(Measuring.opacity(of: one, in: file))
        }
        let setOpacity = { [weak ctx] (v: CGFloat) in
            guard let ctx, let one = ctx.one else { return }
            ctx.track(Measuring.setOpacity(Double(v), of: one))
        }
        let opacityField = ValueField(in: 0...1, step: 0.05, fraction: 2, get: opacityNow, set: setOpacity)
        opacityField.isDefault = { [weak ctx] in ctx?.written("opacity") == nil }
        let opacity = SliderRow("Opacity", field: opacityField, in: 0...1, get: opacityNow, set: setOpacity)
        // How far past true it moves, a shape's, a group's or a use's alike: its own `jaunt`, or grayed the one it
        // takes from above. The slider's first half covers 0 to 0.5 (`JauntDial`); emptying the field takes the key out.
        let jauntNow = { [weak ctx] () -> CGFloat in
            guard let ctx, let one = ctx.one, let reading = ctx.drawing?.jauntReading(at: one) else {
                return CGFloat((ctx?.written(ShapeFields.jaunt.key) as? Double) ?? 0)
            }
            return CGFloat(reading.own ?? reading.taken)
        }
        let setJaunt = { [weak ctx] (v: CGFloat) in
            guard let ctx, let one = ctx.one else { return }
            ctx.track(ShapeFields.setJaunt(Double(v), of: one))
        }
        let jauntField = ValueField(in: 0...2, step: 0.05, fraction: 2, get: jauntNow, set: setJaunt)
        jauntField.isDefault = { [weak ctx] in ctx?.written(ShapeFields.jaunt.key) == nil }
        jauntField.cleared = { [weak ctx] in
            guard let ctx, let one = ctx.one else { return }
            ctx.edit(ShapeFields.setJaunt(nil, of: one))
        }
        let jaunt = SliderRow(ShapeFields.jaunt.label, field: jauntField, in: 0...1, get: jauntNow, set: setJaunt,
                              toValue: { CGFloat(JauntDial.jaunt(at: Double($0))) }, toTravel: { CGFloat(JauntDial.travel(of: Double($0))) })
        let framed = frameSection(ctx).map { ctx.held($0, StateFields.allows(.frame)) }
        ctx.held(clip, StateFields.allows(.clip))
        ctx.held(trace, StateFields.allows(.trace))
        // A state moves a thing and paints it; what it is made of is the movie's, so the pop-up holds while one is shown.
        ctx.held(material, false)
        ctx.held(jaunt, false)
        guard shape else {
            // A group clips its shapes as a shape clips itself; a cast member's use is placed and not clipped here.
            let group = ctx.one.map(ShapeList.isGroup) ?? false
            return [position, size, rotate, PaneStack(nil, [opacity] + (group ? [clip, trace] : []) + [material, jaunt])]
                + clockSection(ctx).map { ctx.held($0, StateFields.allows(.clock)) } + framed
        }

        let shadow = Check("Shadow", get: { [weak ctx] in
            guard let ctx, let one = ctx.one, let file = ctx.file else { return true }
            return Measuring.shadow(of: one, in: file)
        }, set: { [weak ctx] on in
            guard let ctx, let one = ctx.one else { return }
            ctx.edit(Measuring.setShadow(on, of: one))
        })
        ctx.held(shadow, StateFields.allows(.shadow))
        func placed(_ label: String, _ which: @escaping ((in: String?, on: String?)) -> String?) -> PlainRow {
            PlainRow(label) { [weak ctx] in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return nil }
                return which(Measuring.placed(one, in: file))
            }
        }
        // A cast member's shape stands in no group, so neither In nor On is shown in a cast member's window.
        if ctx.document?.isCastMember == true { return [position, size, rotate, PaneStack(nil, [opacity, shadow, clip, trace, material, jaunt])] + framed }
        return [position, size, rotate, PaneStack(nil, [opacity, shadow, clip, trace, material, jaunt, placed("In") { $0.in }, placed("On") { $0.on }])] + framed
    }

    /// "Clock", for a lone group or cast member's use (`Clocking`): Start, typed as seconds or a beat with an offset; Mode,
    /// Once, Loop, Ping-Pong or Hold; Span, Count (for a Loop or a Ping-Pong) and Speed. A value at its default writes
    /// no key, and the last key gone takes `clock` with it. A clock given by a formula shows its text in a Formula row,
    /// where it is changed, and the five are grayed.
    static func clockSection(_ ctx: Inspecting) -> [NSView] {
        guard let one = ctx.one, let file = ctx.file, Clocking.applies(one, in: file) else { return [] }
        weak let held = ctx
        func shown() -> Clocking.Shown {
            guard let one = held?.one, let file = held?.file else { return .none }
            return Clocking.shown(of: one, in: file)
        }
        func keys() -> (start: TimelineTime?, span: Double?, mode: String?, count: Int?, speed: Double?) {
            if case .keys(let start, let span, let mode, let count, let speed) = shown() { return (start, span, mode, count, speed) }
            return (nil, nil, nil, nil, nil)
        }
        func set(_ key: String, _ value: Any?) {
            guard let held, let one = held.one else { return }
            held.edit(Clocking.set(key, value, of: one))
        }
        let start = TextEntry(width: ShapePane.control, get: {
            guard let time = keys().start else { return "" }
            return "\(time.written)"
        }, placeholder: { "0" }, set: { [weak ctx] typed in
            guard let ctx, let one = ctx.one else { return }
            ctx.edit(Clocking.setStart(typed: typed, of: one))
        })
        let mode = Choices(Clocking.modeTitles, width: ShapePane.control, get: {
            Clocking.modes.firstIndex(of: keys().mode ?? "once") ?? 0
        }, set: { set("mode", Clocking.modes[$0]) })
        mode.isDefault = { keys().mode == nil }
        let span = ValueField(in: 0...100000, step: 0.1, fraction: 2, width: Pane.wideField, suffix: "s",
                              get: { CGFloat(keys().span ?? 0) }, set: { set("span", Double($0)) })
        span.isDefault = { keys().span == nil }
        span.cleared = { set("span", nil) }
        let count = ValueField(in: 1...200, step: 1, fraction: 0, width: Pane.wideField,
                               get: { CGFloat(keys().count ?? 1) }, set: { set("count", Double($0)) })
        count.isDefault = { keys().count == nil }
        count.cleared = { set("count", nil) }
        let speed = ValueField(in: -100...100, step: 0.1, fraction: 2, width: Pane.wideField,
                               get: { CGFloat(keys().speed ?? 1) }, set: { set("speed", Double($0)) })
        speed.isDefault = { keys().speed == nil }
        let formula = TextEntry(width: ShapePane.control, get: {
            if case .formula(let text) = shown() { return text }
            return ""
        }, set: { [weak ctx] typed in
            guard let ctx, let one = ctx.one else { return }
            ctx.edit(Clocking.setFormula(typed, of: one))
        })
        let formulaRow = LabelRow("Formula", formula)
        let gate = ClockGate {
            var isFormula = false
            if case .formula = shown() { isFormula = true }
            for field in [start, mode, span, speed] as [Enabling] where field.isEnabled == isFormula { field.isEnabled = !isFormula }
            let counts = !isFormula && Clocking.counts(keys().mode)
            if count.isEnabled != counts { count.isEnabled = counts }
            formulaRow.isHidden = !isFormula
        }
        return [PaneStack("Clock", [gate, LabelRow("Start", start), LabelRow("Mode", mode), LabelRow("Span", span),
                                    LabelRow("Count", count), LabelRow("Speed", speed), formulaRow])]
    }

    /// "In Each Frame", under the Clip: first the thing's behaviors in the order they apply (`Behaving`), each a
    /// pop-up of the behavior it uses, Move Up, Move Down and Remove, and its params as fields, then Add Behavior;
    /// then one text row a `frame` formula the thing has (`Framing`), with its value at the playhead under it, or the
    /// message `liven check` prints where the formula breaks the scene; then, for a simulated thing, its place,
    /// velocity and states now. A formula typed sets it, empty text removes it, and text that is no formula is
    /// refused with the reason in the window's toasts. It shows for every lone thing, for Add Behavior; the text and the
    /// assistant write a new formula.
    static func frameSection(_ ctx: Inspecting) -> [NSView] {
        guard let one = ctx.one, let file = ctx.file else { return [] }
        let formulas = Framing.formulas(of: one, file: file)
        let simulated = Framing.simulated(one, drawing: ctx.drawing, at: ctx.time, failure: ctx.failure).map(\.label)
        let rows = formulas.flatMap { key, _ -> [NSView] in
            let label = Framing.label(key)
            let field = TextEntry(width: ShapePane.control, get: { [weak ctx] in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
                return Framing.formulas(of: one, file: file).first { $0.key == key }?.text ?? ""
            }, set: { [weak ctx] typed in
                guard let ctx, let one = ctx.one else { return }
                switch Framing.set(key, typed: typed, of: one) {
                case .success(let edit): ctx.edit(edit)
                case .failure(let refusal): ctx.edit(Edit("Formula") { _ in throw refusal })
                }
            })
            let now = ValueLine { [weak ctx] in
                guard let ctx, let one = ctx.one else { return nil }
                return Framing.now(key, of: one, drawing: ctx.drawing, at: ctx.time, failure: ctx.failure)
            }
            return [LabelRow(label, field), now]
        }
        let values = simulated.map { label in
            PlainRow(label) { [weak ctx] in
                guard let ctx, let one = ctx.one else { return nil }
                return Framing.simulated(one, drawing: ctx.drawing, at: ctx.time, failure: ctx.failure).first { $0.label == label }?.text
            }
        }
        let behaviors = BehaviorsList(ctx)
        // A thing with a `z` is drawn where its `z` puts it, not where its entry stands in the file.
        let order: [NSView] = Arranging.depthNote([one], in: file) == nil ? [] : [PlainRow("Order") { "By its z, not its place in the file" }]
        return [PaneStack("In Each Frame", [behaviors, AddBehavior(ctx, behaviors)] + rows + values + order)]
    }
}

/// A view of no size at the head of the Clock section, which grays and shows its rows as the clock is written each
/// time the panes read the file again, before any of them shows its value.
final class ClockGate: NSView, Refreshing {
    private let apply: () -> Void

    init(_ apply: @escaping () -> Void) {
        self.apply = apply
        super.init(frame: .zero)
        sized(self, Pane.content, 0)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() { apply() }
}

/// A formula's value at the playhead, under its row, right-aligned as a row's value is; or, where the formula breaks
/// the scene, the message `liven check` prints, wrapped and in red. Hidden where there is nothing to show.
final class ValueLine: NSTextField, Refreshing {
    private let get: () -> Framing.Shown?

    init(get: @escaping () -> Framing.Shown?) {
        self.get = get
        super.init(frame: .zero)
        isEditable = false
        isSelectable = true
        isBordered = false
        drawsBackground = false
        font = Pane.caption
        lineBreakMode = .byWordWrapping
        cell?.wraps = true
        preferredMaxLayoutWidth = Pane.content
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let shown = get()
        switch shown {
        case .value(let text)?:
            stringValue = text
            alignment = .right
            textColor = .secondaryLabelColor
        case .broken(let message)?:
            stringValue = message
            alignment = .left
            textColor = .systemRed
        case nil:
            stringValue = ""
        }
        isHidden = shown == nil
    }
}

/// The Name pane, which heads the panes of a lone shape, group or cast member's use: its name, typed in place. A name typed
/// renames it through the whole file, every `in` and `on` that names it with it (`Renaming`), as one undo step; one
/// that cannot be a name is refused with the reason in the window's toasts, and the field goes back. A shape with no
/// name shows none, and is given one by typing it. A cast member's own shapes take no name, so a cast member's window has no pane.
@MainActor enum NamePane {
    static func make(_ ctx: Inspecting) -> NSView? {
        guard ctx.document?.isCastMember != true else { return nil }
        let field = TextEntry(width: ShapePane.control, get: { [weak ctx] in
            guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
            return Renaming.name(of: one, in: file) ?? ""
        }, placeholder: { "Unnamed" }, set: { [weak ctx] typed in
            guard let ctx, let one = ctx.one else { return }
            ctx.rename(one, typed)
        })
        return PaneStack(nil, [LabelRow("Name", field)])
    }
}

/// The line over the Arrange panes that says why they write nothing, hidden while they do. It reads the thing's place,
/// size and tilt once for every field of the three panes, and keeps the last it read, so a thing in motion shows where
/// it last stood.
final class ArrangeHead: NSTextField, Refreshing {
    weak var context: Inspecting?
    private(set) var now = Measuring.Reading(x: 0, y: 0, size: .pair(width: 0, height: 0), angle: 0)
    /// Shows a reading's form and captions, and whether the fields write.
    var apply: @MainActor (Measuring.Reading, Bool) -> Void = { _, _ in }

    func refresh() {
        guard let ctx = context, let one = ctx.one, let layout = ctx.layout else { return }
        let why = Measuring.held(one, in: layout)
        if let file = ctx.file, let reading = Measuring.reading(of: one, in: layout, file: file) { now = reading }
        stringValue = why ?? ""
        isHidden = why == nil
        apply(now, why == nil && ctx.file != nil)
    }
}

/// A hidden view first among a pane's subviews, whose fields read `ArrangeHead`'s reading: it has the head read the thing
/// again first, so the pane shows the thing as it is whether or not the head's own pane is open or refreshed before.
final class ArrangeReader: NSView, Refreshing {
    private weak var head: ArrangeHead?

    init(_ head: ArrangeHead) {
        self.head = head
        super.init(frame: .zero)
        isHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() { head?.refresh() }

    /// A reader put first among `pane`'s subviews and none of its rows, which a stack would take out while hidden.
    static func put(_ head: ArrangeHead, before pane: NSView) {
        pane.addSubview(ArrangeReader(head), positioned: .below, relativeTo: nil)
    }
}

/// A checkbox with its name beside it, on a control row.
final class Check: NSButton, Refreshing {
    private let get: () -> Bool
    private let set: (Bool) -> Void

    init(_ title: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        setButtonType(.switch)
        self.title = title
        font = Pane.label
        target = self
        action = #selector(toggled(_:))
        sized(self, nil, Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func toggled(_ sender: Any?) { set(state == .on) }

    func refresh() { state = get() ? .on : .off }
}

/// A pop-up of names that change with the scene: `none` first, which takes the key away, then the names in order. A
/// name the file says that is not among them is shown under a rule, as written, so the pop-up never misstates it.
final class NamesChoice: NSPopUpButton, Refreshing {
    private let none: String
    private let names: () -> [String]
    /// The names grouped, where the pop-up lays them out a submenu a group: each group's head and the names under it.
    private let groups: (() -> [(head: String, names: [String])])?
    private let get: () -> String?
    private let set: (String?) -> Void
    private var built: [String]?

    init(width: CGFloat, none: String, names: @escaping () -> [String], groups: (() -> [(head: String, names: [String])])? = nil,
         get: @escaping () -> String?, set: @escaping (String?) -> Void) {
        self.none = none
        self.names = names
        self.groups = groups
        self.get = get
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        target = self
        action = #selector(chose(_:))
        sized(self, width, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        guard let groups else { return refreshFlat() }
        let now = get()
        let grouped = groups()
        let top = grouped.filter { $0.names.isEmpty }.map(\.head)
        // A name chosen inside a submenu cannot be the pop-up's selected item, so it is shown as one of its own under None.
        let shown = now.flatMap { top.contains($0) ? nil : $0 }
        let key = grouped.flatMap { [$0.head] + $0.names + ["/"] } + ["|", shown ?? ""]
        if key != built {
            built = key
            removeAllItems()
            addItem(withTitle: none)
            if let shown {
                addItem(withTitle: shown)
                lastItem?.representedObject = shown
            }
            if !grouped.isEmpty { menu?.addItem(.separator()) }
            for group in grouped {
                guard !group.names.isEmpty else {
                    addItem(withTitle: group.head)
                    lastItem?.representedObject = group.head
                    continue
                }
                let sub = NSMenu(title: group.head)
                for (i, name) in ([group.head] + group.names).enumerated() {
                    if i == 1 { sub.addItem(.separator()) }
                    let item = NSMenuItem(title: name, action: #selector(chose(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = name
                    item.state = name == now ? .on : .off
                    sub.addItem(item)
                }
                let head = NSMenuItem(title: group.head, action: nil, keyEquivalent: "")
                head.submenu = sub
                menu?.addItem(head)
            }
        }
        if let now, let i = itemArray.firstIndex(where: { $0.submenu == nil && ($0.representedObject as? String) == now }) { selectItem(at: i) } else { selectItem(at: 0) }
    }

    private func refreshFlat() {
        let now = get()
        let listed = names()
        let key = listed + ["|", now.flatMap { listed.contains($0) ? nil : $0 } ?? ""]
        if key != built {
            built = key
            removeAllItems()
            addItem(withTitle: none)
            if !listed.isEmpty { menu?.addItem(.separator()) }
            for name in listed {
                addItem(withTitle: name)
                lastItem?.representedObject = name
            }
            if let now, !listed.contains(now) {
                menu?.addItem(.separator())
                addItem(withTitle: now)
                lastItem?.representedObject = now
            }
        }
        if let now, let i = itemArray.firstIndex(where: { ($0.representedObject as? String) == now }) { selectItem(at: i) } else { selectItem(at: 0) }
    }

    @objc private func chose(_ sender: Any?) {
        // An item of a submenu sends itself; the pop-up's own items send the pop-up.
        let chosen = ((sender as? NSMenuItem) ?? selectedItem)?.representedObject as? String
        if chosen != get() { set(chosen) }
    }
}

/// A name and a word of plain text against the right margin; the row is gone while there is no word to show.
final class PlainRow: NSView, Refreshing {
    private let get: () -> String?
    private let value = paneLabel("", color: .secondaryLabelColor)

    init(_ label: String, get: @escaping () -> String?) {
        self.get = get
        super.init(frame: .zero)
        let name = paneLabel(label)
        value.lineBreakMode = .byTruncatingMiddle
        value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for v in [name, value] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            value.trailingAnchor.constraint(equalTo: trailingAnchor),
            value.leadingAnchor.constraint(greaterThanOrEqualTo: name.trailingAnchor, constant: 8),
        ])
        sized(self, Pane.content, Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let word = get()
        value.stringValue = word ?? ""
        value.toolTip = word
        isHidden = word == nil
    }
}

/// Keynote's rotation knob: drag the handle round; the angle is where it points. The handle points up at 0 and turns
/// clockwise, as a scene's `tilt` does and as the canvas's own tilt handle stands. A drag is followed in a loop of its
/// own, so every angle on the way is shown and the last one saved.
final class AngleDial: FlippedView, Refreshing, Enabling {
    private let get: () -> CGFloat
    private let set: (CGFloat) -> Void
    private let d: CGFloat = 24

    init(get: @escaping () -> CGFloat, set: @escaping (CGFloat) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: NSRect(x: 0, y: 0, width: 24, height: 24))
        toolTip = "Drag to rotate"
        setAccessibilityRole(.slider)
        setAccessibilityLabel("Angle")
        sized(self, d, d)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isEnabled = true { didSet { needsDisplay = true } }

    func refresh() { needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        let dim: CGFloat = isEnabled ? 1 : 0.4
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.5, dy: 0.5))
        NSColor.labelColor.withAlphaComponent(0.08 * dim).setFill()
        circle.fill()
        NSColor.labelColor.withAlphaComponent(0.25 * dim).setStroke()
        circle.lineWidth = 1
        circle.stroke()
        // The view is flipped, so a positive turn here is clockwise on screen.
        let t = NSAffineTransform()
        t.translateX(by: d / 2, yBy: d / 2)
        t.rotate(byDegrees: get())
        t.concat()
        let w: CGFloat = 2.5, h = d * 0.4
        NSColor.labelColor.withAlphaComponent(0.7 * dim).setFill()
        NSBezierPath(roundedRect: NSRect(x: -w / 2, y: -d * 0.22 - h / 2, width: w, height: h), xRadius: w / 2, yRadius: w / 2).fill()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, let window else { return }
        var next: NSEvent? = event
        while let e = next, e.type != .leftMouseUp {
            turn(e)
            next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp], until: .distantFuture, inMode: .eventTracking, dequeue: true)
        }
    }

    private func turn(_ event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let v = CGPoint(x: p.x - d / 2, y: p.y - d / 2)
        guard hypot(v.x, v.y) > 2 else { return }
        // The whole degree that turns the handle to point at the pointer; with Shift, a step of 15.
        let a = atan2(v.x, -v.y) * 180 / .pi
        let to = event.modifierFlags.contains(.shift) ? (a / 15).rounded() * 15 : a.rounded()
        if to != get().rounded() { set(to) }
        needsDisplay = true
    }
}
