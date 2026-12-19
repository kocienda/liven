// The inspector's panes for one shape: a title saying its kind, where the file writes it and the template it is
// like, and the kind's own fields from `ShapeFields`. A field shows what the file says, the shape's or its template's;
// a key neither says is shown at the engine's default, grayed, and is written only when it is changed. Every change is
// written on the shape, as one edit.

import AppKit
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers

/// What the inspector's panes read and how they write: the selection, the layout and the document as the window last
/// told them, and the two ways a control changes the file.
@MainActor final class Inspecting {
    weak var document: Document?
    var selection: [SceneFile.Address] = []
    var layout: SceneLayout?
    /// A change saved at once.
    var edit: (Edit) -> Void = { _ in }
    /// A change that uses a library's move, saved with the move's copy beside the scene.
    var editCopying: (Edit, MoveCopy) -> Void = { _, _ in }
    /// A change shown now and saved once the mouse comes up: a slider's, a held stepper's.
    var track: (Edit) -> Void = { _ in }
    /// A thing renamed to what was typed, through the whole file; a refusal is said in the window's bar.
    var rename: (SceneFile.Address, String) -> Void = { _, _ in }

    var file: SceneFile? { document?.shownFile }
    /// The state the canvas shows, nil at Rest.
    var state: String? { document?.state }
    /// The views a state cannot change, kept disabled while it is chosen.
    private let inert = NSHashTable<NSView>.weakObjects()

    /// `view`, shown and disabled while a state is chosen when the state cannot change what it writes.
    @discardableResult func held(_ view: NSView, _ allowed: Bool) -> NSView {
        if state != nil, !allowed {
            inert.add(view)
            dim(view)
        }
        return view
    }

    /// Every held view disabled again, after the controls refresh.
    func dimInert() { inert.allObjects.forEach(dim) }

    /// The held views forgotten, as the panes are built anew.
    func forgetInert() { inert.removeAllObjects() }

    var env: Env? { document?.scene?.drawing.env }
    /// The drawing shown, the playhead's time in it, and why the file does not read, if it does not.
    var drawing: Drawing? { document?.scene?.drawing }
    var time: Double { layout?.time ?? 0 }
    var failure: String? { document?.failure }
    /// The lone thing selected.
    var one: SceneFile.Address? { selection.count == 1 ? selection[0] : nil }

    /// What `key` is for the lone thing selected: the file's value, its own or its template's.
    func written(_ key: String) -> Any? {
        guard let one, let file else { return nil }
        return FieldValue.written(key, of: one, in: file)
    }

    func set(_ field: ShapeField, _ value: Any?, tracked: Bool = false) {
        guard let one else { return }
        let edit = FieldValue.set(field.key, named: field.label, to: value, of: one)
        tracked ? track(edit) : self.edit(edit)
    }

    /// A key of the lone thing selected that is no field of its kind (its `id`), set or taken away.
    func set(_ key: String, named label: String, _ value: Any?) {
        guard let one else { return }
        edit(FieldValue.set(key, named: label, to: value, of: one))
    }

    /// One number of the Arrange panes, set in the key that holds it at the playhead.
    func measure(_ measure: Measuring.Measure, _ value: Double) {
        guard let one, let layout else { return }
        var edit = Measuring.set(measure, to: value, of: one, in: layout)
        edit.gesture = file.flatMap { Measuring.gesture(measure, to: value, of: one, in: layout, file: $0) }
        track(edit)
    }

    /// The formula one number of the Arrange panes is written as, or nil for a number.
    func measureExpression(_ measure: Measuring.Measure) -> String? {
        guard let one, let layout, let file else { return nil }
        return Measuring.expression(measure, of: one, in: layout, file: file)?.text
    }

    /// Text typed in one number of the Arrange panes: a formula, or a number typed over one, written in the key
    /// that holds the measure now. A whole-point formula is written whole: a number typed over it keeps the other
    /// element as it reads now.
    func measure(_ measure: Measuring.Measure, typed text: String) {
        guard let one, let layout, let file else { return }
        let label = measure.name
        let value: Any
        switch FieldValue.typedExpression(text) {
        case .failure(let refusal): return edit(Edit(label) { _ in throw refusal })
        case .success(let v): value = v
        }
        let whole = Measuring.expression(measure, of: one, in: layout, file: file)
        if value is String || whole != nil {
            guard let (key, element) = Measuring.holder(measure, of: one, in: layout, file: file) else { return }
            var written = value, at = element
            if let whole, whole.element == nil, let element, !(value is String),
               let now = Measuring.reading(of: one, in: layout, file: file) {
                // a number over a whole-point formula: the point, the other element as it reads now
                var pair: [Double]
                switch (measure, now.size) {
                case (.x, _), (.y, _): pair = [now.x, now.y]
                case (_, .pair(let w, let h)), (_, .one(let w, let h)): pair = [w, h]
                default: pair = [0, 0]
                }
                pair[element] = (value as? Int).map(Double.init) ?? (value as? Double) ?? 0
                written = pair.map { $0 == $0.rounded() && abs($0) < 1e15 ? Int($0) as Any : $0 as Any }
                at = nil
            } else if whole?.element == nil, whole != nil {
                at = nil
            }
            guard case .key(let last)? = key.steps.last else { return }
            edit(FieldValue.setExpression(last, named: label, to: written, of: SceneFile.Address(Array(key.steps.dropLast())), element: at))
        } else if let x = (value as? Int).map(Double.init) ?? (value as? Double) {
            self.measure(measure, x)
        }
    }

    /// A shape's field typed as text: a formula, or a number typed over one.
    func set(_ field: ShapeField, typed text: String) {
        switch FieldValue.typedExpression(text) {
        case .failure(let refusal): edit(Edit(field.label) { _ in throw refusal })
        case .success(let value): set(field, value)
        }
    }
}

@MainActor enum ShapePane {
    /// The width of a control beside its label.
    static let control: CGFloat = 150

    /// The title: the kind, and in small type where the file writes the shape and the template it is like.
    static func title(_ ctx: Inspecting) -> String? {
        guard let one = ctx.one, let file = ctx.file, let kind = FieldValue.kind(of: one, in: file) else { return nil }
        return Settings().offering().title(ColorText.title(kind), of: kind)
    }

    /// Where the one shape selected is in the file, and the template it is like.
    static func place(_ ctx: Inspecting) -> String? {
        guard let one = ctx.one else { return nil }
        let like = ctx.file.flatMap { FieldValue.template(of: one, in: $0) }
        return one.description + (like.map { " · like \($0)" } ?? "")
    }

    /// The keys a text's Font section holds, in its order.
    static let fontKeys = ["font", "case", "tracking", "align"]

    /// The panes of a kind's own fields; none for a kind with none. A text's are its text and color, then the Font
    /// section, then the rest of its paint. A kind that glows ends on its glow's fields.
    static func panes(of kind: String, _ ctx: Inspecting) -> [NSView] {
        let glow: [NSView] = ShapeFields.glows(kind) ? [PaneStack(nil, ShapeFields.glow.flatMap { held($0, ctx) })] : []
        let fields = ShapeFields.of(kind)
        if kind == "text", ctx.document?.isCastMember != true, let first = fields.firstIndex(where: { fontKeys.contains($0.key) }) {
            let before = fields[..<first].flatMap { held($0, ctx) }
            let after = fields[first...].filter { !fontKeys.contains($0.key) }.flatMap { held($0, ctx) }
            return [PaneStack(nil, before), ctx.held(PaneStack("Font", fontSection(fields, ctx)), StateFields.allows(.font))] + (after.isEmpty ? [] : [PaneStack(nil, after)]) + glow
        }
        return [ShapePane.fields(of: kind, ctx)].compactMap { $0 } + glow
    }

    /// The pane of a kind's own fields; nil for a kind with none.
    static func fields(of kind: String, _ ctx: Inspecting) -> NSView? {
        let fields = ShapeFields.of(kind)
        guard ctx.document?.isCastMember == true else {
            let rows = fields.flatMap { held($0, ctx) }
            return rows.isEmpty ? nil : PaneStack(nil, rows)
        }
        // In a cast member's window a field a param holds shows the value as written, under a menu of the params; and
        // one pull-down under the fields binds any of them.
        let rows: [NSView] = fields.map { HeldRow($0, row($0, ctx), ctx) }
        return rows.isEmpty ? nil : PaneStack(nil, rows + [LabelRow("Param", ParamPull(binding: fields, ctx))])
    }

    /// A field's rows, disabled while a state is chosen when its key is none a state holds.
    private static func held(_ field: ShapeField, _ ctx: Inspecting) -> [NSView] {
        row(field, ctx).map { ctx.held($0, StateFields.allows(key: field.key)) }
    }

    private static func row(_ field: ShapeField, _ ctx: Inspecting) -> [NSView] {
        let said = { [weak ctx] in ctx?.written(field.key) != nil }
        switch field.control {
        case .color:
            let pop = ColorChoice(width: control, style: { [weak ctx] in ctx?.env?.style }, get: { [weak ctx] in
                (ctx?.written(field.key) as? String) ?? field.fallback ?? ""
            }, set: { [weak ctx] in ctx?.set(field, $0) })
            pop.isDefault = { !said() }
            pop.refresh()
            return [LabelRow(field.label, pop)]

        case .choice(let words, let none):
            let titles = (none ? ["None"] : []) + words.map(ColorText.title)
            let pop = Choices(titles, width: control, get: { [weak ctx] in
                let word = (ctx?.written(field.key) as? String) ?? field.fallback
                return (word.flatMap { words.firstIndex(of: $0) }).map { $0 + (none ? 1 : 0) } ?? (none ? 0 : -1)
            }, set: { [weak ctx] i in
                ctx?.set(field, none && i == 0 ? nil : words[i - (none ? 1 : 0)])
            })
            pop.isDefault = { !said() && field.fallback != nil }
            pop.refresh()
            return [LabelRow(field.label, pop)]

        case .word:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.text(ctx?.written(field.key)) },
                                  placeholder: { field.fallback ?? "" }, set: { [weak ctx] in ctx?.set(field, FieldValue.word($0)) })
            return [LabelRow(field.label, entry)]

        case .font:
            // The family, then its typeface: what is chosen is written as one face's PostScript name.
            let (family, typeface) = fontChoices(field, ctx, typefaceWidth: Pane.content)
            return [family, typeface]

        case .number(let range, let step, let places):
            return [LabelRow(field.label, number(field, range, step: step, places: places, ctx))]

        case .slider(let range, let step, let places):
            let value = number(field, range, step: step, places: places, ctx)
            return [SliderRow(field.label, field: value, in: CGFloat(range.lowerBound)...CGFloat(range.upperBound), get: { [weak ctx] in
                CGFloat(FieldValue.number(ctx?.written(field.key)) ?? field.fallback.flatMap(Double.init) ?? range.lowerBound)
            }, set: { [weak ctx] in
                ctx?.set(field, FieldValue.held(Double($0), in: range, places: places), tracked: true)
            })]

        case .crop:
            let entry = ComboEntry(width: control, items: { [weak ctx] in (ctx?.env?.bindings.crops.keys.sorted()) ?? [] },
                                   get: { [weak ctx] in FieldValue.cropText(ctx?.written(field.key)) },
                                   set: { [weak ctx] in ctx?.set(field, FieldValue.crop($0)) })
            entry.placeholderString = "a name, or x, y, w, h"
            return [LabelRow(field.label, entry)]

        case .span:
            let seconds = 0.0...100000.0
            func end(_ i: Int) -> ValueField {
                ValueField(in: CGFloat(seconds.lowerBound)...CGFloat(seconds.upperBound), step: 0.1, fraction: 2, width: Pane.wideField, suffix: "s", get: { [weak ctx] in
                    CGFloat(FieldValue.span(ctx?.written(field.key))?[i] ?? 0)
                }, set: { [weak ctx] v in
                    var span = FieldValue.span(ctx?.written(field.key)) ?? [0, 1]
                    span[i] = FieldValue.held(Double(v), in: seconds, places: 2)
                    ctx?.set(field, span, tracked: true)
                })
            }
            return [paneLabel(field.label),
                    Beside([Captioned("From", width: Pane.wideField, end(0)), Captioned("To", width: Pane.wideField, end(1))], gap: 12, height: Pane.control + 16)]

        case .flag:
            let pop = Choices(["On", "Off"], width: control, get: { [weak ctx] in
                (FieldValue.flag(ctx?.written(field.key)) ?? (field.fallback == "true")) ? 0 : 1
            }, set: { [weak ctx] i in ctx?.set(field, i == 0) })
            pop.isDefault = { !said() }
            pop.refresh()
            return [LabelRow(field.label, pop)]

        case .paint:
            return paint(field, ctx)

        case .names:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.namesText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let names = FieldValue.names(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, names)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .lengths:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.lengthsText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let lengths = FieldValue.lengths(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, lengths)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .direction:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.lengthsText(ctx?.written(field.key)) },
                                  placeholder: { "0, 0, 1" }, set: { [weak ctx] typed in
                guard let way = FieldValue.direction(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, way)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .points, .points3:
            let dimension = field.control == .points3 ? 3 : 2
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.pointsText(ctx?.written(field.key), dimension: dimension) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let points = FieldValue.points(typed, dimension: dimension) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, points)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .rings:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.ringsText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let rings = FieldValue.rings(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, rings)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .pattern:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.patternText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let pattern = FieldValue.pattern(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, pattern)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .edgeLine:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.edgeLineText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let line = FieldValue.edgeLine(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, line)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .swells:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.swellsText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let swells = FieldValue.swells(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, swells)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .wraps:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.wrapsText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let wraps = FieldValue.wraps(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, wraps)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .cage:
            // A cage is written in its member's file; the row says how large it is.
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.cageText(ctx?.written(field.key)) }, set: { _ in })
            entry.isEditable = false
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .landings:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.landingsText(ctx?.written(field.key)) },
                                  placeholder: { "none" }, set: { [weak ctx] typed in
                guard let landings = FieldValue.landings(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, landings)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .joins:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.joinsText(ctx?.written(field.key)) },
                                  placeholder: { field.fallback ?? "none" }, set: { [weak ctx] typed in
                guard let joins = FieldValue.joins(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, joins)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .box:
            let entry = TextEntry(width: control, get: { [weak ctx] in
                FieldValue.expression(ctx?.written(field.key)) ?? FieldValue.boxText(ctx?.written(field.key))
            }, placeholder: { "the size" }, set: { [weak ctx] typed in
                // a formula is written as text
                if typed.trimmingCharacters(in: .whitespaces).hasPrefix("=") { ctx?.set(field, typed: typed); return }
                guard let box = FieldValue.box(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, box)
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .pair(let range):
            let entry = TextEntry(width: control, get: { [weak ctx] in
                FieldValue.expression(ctx?.written(field.key)) ?? FieldValue.boxText(ctx?.written(field.key))
            }, placeholder: { "two numbers" }, set: { [weak ctx] typed in
                // a formula is written as text
                if typed.trimmingCharacters(in: .whitespaces).hasPrefix("=") { ctx?.set(field, typed: typed); return }
                guard let pair = FieldValue.pair(typed, in: range) else { ctx?.edit(Edit(field.label) { _ in }); return }
                ctx?.set(field, FieldValue.written(pair))
            })
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .path:
            let entry = TextEntry(width: control, get: { [weak ctx] in FieldValue.text(ctx?.written(field.key)) },
                                  set: { [weak ctx] in ctx?.set(field, FieldValue.word($0)) })
            let choose = PaneButton("Choose…") { [weak ctx] in
                guard let ctx, let scene = ctx.document?.sceneURL, let window = ctx.document?.windowControllers.first?.window else { return }
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.image]
                panel.directoryURL = scene.deletingLastPathComponent()
                panel.prompt = "Choose"
                panel.beginSheetModal(for: window) { [weak ctx] response in
                    guard response == .OK, let file = panel.url else { return }
                    ctx?.set(field, FieldValue.path(to: file, fromSceneAt: scene))
                }
            }
            return [LabelRow(field.label, entry), LabelRow("", choose)]
        }
    }

    /// A paint's rows: the pop-up of colors, the style's gradients and a gradient written in place; and, while the
    /// key holds one written in place, its stops, whether it is linear or radial, and a linear one's angle.
    private static func paint(_ field: ShapeField, _ ctx: Inspecting) -> [NSView] {
        let now = { [weak ctx] () -> Painting.Value in Painting.read(ctx?.written(field.key), style: ctx?.env?.style) }
        let pop = PaintChoice(width: control, offersNone: field.fallback == nil, style: { [weak ctx] in ctx?.env?.style },
                              get: { () -> Painting.Value in
            let value = now()
            if value == .none, let fallback = field.fallback { return .color(fallback) }
            return value
        }, set: { [weak ctx] paint in
            guard let ctx, let one = ctx.one else { return }
            let written: Painting.Value
            if case .inline = paint {
                written = .inline(Painting.starting(from: now(), fallback: field.fallback, style: ctx.env?.style))
            } else {
                written = paint
            }
            ctx.edit(Painting.set(field.key, named: field.label, to: written, of: one))
        })
        pop.isDefault = { [weak ctx] in ctx?.written(field.key) == nil }
        pop.refresh()

        /// The gradient written in place, changed by `change` and written back as one edit.
        func inline(_ ctx: Inspecting?, _ change: (inout Gradient) -> Void) {
            guard let ctx, let one = ctx.one, case .inline(var g) = Painting.read(ctx.written(field.key), style: ctx.env?.style) else { return }
            change(&g)
            ctx.edit(Painting.set(field.key, named: field.label, to: .inline(g), of: one))
        }
        func gradient(_ ctx: Inspecting?) -> Gradient? {
            if case .inline(let g) = Painting.read(ctx?.written(field.key), style: ctx?.env?.style) { return g }
            return nil
        }
        let stops = TextEntry(width: control, get: { [weak ctx] in gradient(ctx).map(Painting.stopsText) ?? "" },
                              placeholder: { "0 blue, 1 white" }, set: { [weak ctx] typed in
            guard let read = Painting.stops(typed) else { ctx?.edit(Edit(field.label) { _ in }); return }
            inline(ctx) { $0.stops = read }
        })
        stops.setAccessibilityLabel("\(field.label) Stops")
        let angle = ValueField(in: -360...360, step: 15, fraction: 0, suffix: "°", get: { [weak ctx] in CGFloat(gradient(ctx)?.angle ?? 0) },
                               set: { [weak ctx] v in inline(ctx) { $0.angle = Double(v) } })
        angle.setAccessibilityLabel("\(field.label) Angle")
        let radial = Choices(["Linear", "Radial"], width: control, get: { [weak ctx] in gradient(ctx)?.radial == true ? 1 : 0 },
                             set: { [weak ctx] i in inline(ctx) { $0.radial = i == 1; $0.angle = $0.radial ? 0 : 90 } })
        radial.setAccessibilityLabel("\(field.label) Gradient")
        let isInline = { [weak ctx] in gradient(ctx) != nil }
        return [LabelRow(field.label, pop),
                ShownRow(LabelRow("Stops", stops), when: isInline),
                ShownRow(LabelRow("Gradient", radial), when: isInline),
                ShownRow(LabelRow("Angle", angle), when: { [weak ctx] in gradient(ctx).map { !$0.radial } ?? false })]
    }

    /// The family pop-up and the typeface pop-up for the `font` field, sharing one reading of the file.
    private static func fontChoices(_ field: ShapeField, _ ctx: Inspecting, typefaceWidth: CGFloat) -> (FamilyChoice, TypefaceChoice) {
        let sections = { [weak ctx] in FontFields.sections(ctx?.env?.fontCatalog) }
        let shown = { [weak ctx] in FontFields.shown(ctx?.written(field.key), in: sections(), catalog: ctx?.env?.fontCatalog) }
        let family = FamilyChoice(sections: sections, shown: shown, set: { [weak ctx] in ctx?.set(field, $0) })
        family.setAccessibilityLabel("Font family")
        let typeface = TypefaceChoice(width: typefaceWidth, shown: shown, set: { [weak ctx] in ctx?.set(field, $0) })
        typeface.setAccessibilityLabel("Typeface")
        return (family, typeface)
    }

    /// The Font section, laid out as Keynote's and Pages' are: the family at full width; the typeface with the size
    /// beside it, the size's field in the same column as Tracking's; the case segments at full width; Tracking; and
    /// Align as three segments at full width. Every control is the small size the pane's pop-ups are.
    private static func fontSection(_ fields: [ShapeField], _ ctx: Inspecting) -> [NSView] {
        var rows: [NSView] = []
        func field(_ key: String) -> ShapeField? { fields.first { $0.key == key } }
        if let font = field("font") {
            let size = ValueField(in: 1...10000, step: 1, get: { [weak ctx] in
                guard let ctx, let one = ctx.one, let layout = ctx.layout, let file = ctx.file else { return 0 }
                return CGFloat(FontFields.size(of: one, in: layout, file: file) ?? 0)
            }, set: { [weak ctx] in
                guard let ctx, let one = ctx.one, let layout = ctx.layout else { return }
                ctx.track(FontFields.setSize(Double($0), of: one, in: layout))
            })
            size.isDefault = { [weak ctx] in
                guard let ctx, let one = ctx.one, let layout = ctx.layout, let file = ctx.file else { return true }
                return FontFields.size(of: one, in: layout, file: file) == nil
            }
            size.setAccessibilityLabel("Size")
            size.refresh()
            let typefaceWidth = Pane.content - size.fittingSize.width - 8
            let (family, typeface) = fontChoices(font, ctx, typefaceWidth: typefaceWidth)
            rows += [family, ends(typeface, size)]
        }
        if let letters = field("case") {
            let segments = Segments(FontFields.caseLabels, get: { [weak ctx] in FontFields.caseSegment(ctx?.written(letters.key)) }, set: { [weak ctx] i in
                guard let ctx else { return }
                switch FontFields.casePressed(i, now: ctx.written(letters.key)) {
                case .nothing: break
                case .remove: ctx.set(letters, nil)
                case .word(let w): ctx.set(letters, w)
                }
            })
            let tips = ["Capitals", "Lower case", "Title case"]
            for (i, tip) in tips.enumerated() { segments.setToolTip(tip, forSegment: i) }
            segments.setAccessibilityLabel(letters.label)
            rows.append(wide(segments))
        }
        if let tracking = field("tracking") { rows += row(tracking, ctx) }
        if let align = field("align") {
            let segments = Segments(["", "", ""], get: { [weak ctx] in FontFields.alignSegment(ctx?.written(align.key)) }, set: { [weak ctx] i in
                guard let ctx else { return }
                if case .word(let w) = FontFields.alignPressed(i, now: ctx.written(align.key)) { ctx.set(align, w) }
            })
            for (i, (symbol, tip)) in [("text.alignleft", "Left"), ("text.aligncenter", "Center"), ("text.alignright", "Right")].enumerated() {
                segments.setImage(NSImage(systemSymbolName: symbol, accessibilityDescription: tip), forSegment: i)
                segments.setToolTip(tip, forSegment: i)
            }
            segments.setAccessibilityLabel(align.label)
            rows.append(wide(segments))
        }
        return rows
    }

    /// A row of two controls, one at each end, centered on one line.
    private static func ends(_ leading: NSView, _ trailing: NSView) -> NSView {
        let row = NSView()
        for v in [leading, trailing] {
            v.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(v)
            v.centerYAnchor.constraint(equalTo: row.centerYAnchor).isActive = true
        }
        leading.leadingAnchor.constraint(equalTo: row.leadingAnchor).isActive = true
        trailing.trailingAnchor.constraint(equalTo: row.trailingAnchor).isActive = true
        return sized(row, Pane.content, Pane.control)
    }

    /// Segments across the pane's full width.
    private static func wide(_ segments: Segments) -> NSView {
        return sized(segments, Pane.content, nil)
    }

    /// A number's field: the file's value, or the default grayed where the file says none; emptied, the key goes.
    private static func number(_ field: ShapeField, _ range: ClosedRange<Double>, step: Double, places: Int, _ ctx: Inspecting) -> ValueField {
        let value = ValueField(in: CGFloat(range.lowerBound)...CGFloat(range.upperBound), step: CGFloat(step), fraction: places, get: { [weak ctx] in
            CGFloat(FieldValue.number(ctx?.written(field.key)) ?? field.fallback.flatMap(Double.init) ?? range.lowerBound)
        }, set: { [weak ctx] in
            ctx?.set(field, FieldValue.held(Double($0), in: range, places: places), tracked: true)
        })
        value.isDefault = { [weak ctx] in ctx?.written(field.key) == nil }
        if !field.required { value.cleared = { [weak ctx] in ctx?.set(field, nil) } }
        // A value written as a formula shows it, and is edited as text.
        value.expression = { [weak ctx] in FieldValue.expression(ctx?.written(field.key)) }
        value.commitExpression = { [weak ctx] in ctx?.set(field, typed: $0) }
        value.refresh()
        return value
    }
}

/// A push button on a control row.
final class PaneButton: NSButton {
    private let pressed: () -> Void

    init(_ title: String, pressed: @escaping () -> Void) {
        self.pressed = pressed
        super.init(frame: .zero)
        self.title = title
        bezelStyle = .rounded
        font = Pane.label
        target = self
        action = #selector(press(_:))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func press(_ sender: Any?) { pressed() }
}

/// A color, chosen by role: a pop-up of the style's palette roles, each with a swatch of its color in the style the
/// scene is drawn in, in name order; and under a rule, Custom…, which opens the color panel and writes `#rrggbb`. A
/// value that is already hex shows as Custom with its swatch. There is no alpha: the engine reads none. `roles`, where
/// given, lists the roles offered in place of the whole palette, as a cast member's param offers its own (`Params.colors`);
/// `reset`, where given, adds Default under a rule while the value is the file's own, which takes it out.
final class ColorChoice: NSPopUpButton, Refreshing {
    private let style: () -> Style?
    private let roles: (() -> [String])?
    private let reset: (() -> Void)?
    private let get: () -> String
    private let set: (String) -> Void
    /// Whether the color shown is one the file does not say, the engine's default: it is shown faded.
    var isDefault: () -> Bool = { false }
    /// What the pop-up shows when there is no color: the things selected have different ones, or a move leaves it.
    var emptyTitle = SeveralPane.multiple { didSet { built = []; refresh() } }
    /// What the menu was last built from: the roles with their colors, and the value where it is no role.
    private var built: [String] = []
    /// The pop-up the color panel writes through now.
    private static weak var picking: ColorChoice?
    /// The item Default stands for, which no role is named.
    private static let resetting = "\u{0}default"

    init(width: CGFloat, style: @escaping () -> Style?, roles: (() -> [String])? = nil, reset: (() -> Void)? = nil,
         get: @escaping () -> String, set: @escaping (String) -> Void) {
        self.style = style
        self.roles = roles
        self.reset = reset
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
        let now = get()
        let palette = style()?.palette ?? [:]
        let roles = self.roles?() ?? style().map(ColorText.roles) ?? []
        let resettable = reset != nil && !isDefault()
        let key = roles.map { "\($0)=\(palette[$0] ?? "")" } + (roles.contains(now) ? [] : [now]) + (resettable ? ["reset"] : [])
        if key != built {
            built = key
            removeAllItems()
            // No color to show: the things selected have different ones.
            if now.isEmpty {
                add(emptyTitle, value: "", hex: nil)
                menu?.addItem(.separator())
            }
            for role in roles { add(ColorText.title(role), value: role, hex: palette[role]) }
            if !roles.contains(now), !now.isEmpty {
                menu?.addItem(.separator())
                add(ColorText.isHex(now) ? "Custom" : now, value: now, hex: ColorText.isHex(now) ? now : nil)
            }
            menu?.addItem(.separator())
            add("Custom…", value: nil, hex: nil)
            if resettable {
                menu?.addItem(.separator())
                add("Default", value: Self.resetting, hex: nil)
            }
        }
        if let i = itemArray.firstIndex(where: { ($0.representedObject as? String) == now }) { selectItem(at: i) }
        alphaValue = isDefault() ? 0.55 : 1
    }

    private func add(_ title: String, value: String?, hex: String?) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.representedObject = value
        if let hex { item.image = Self.swatch(hex) }
        menu?.addItem(item)
    }

    /// A small round rect of the color, with a hairline so white and ink both show on the menu.
    private static func swatch(_ hex: String) -> NSImage {
        NSImage(size: NSSize(width: 14, height: 12), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 2.5, yRadius: 2.5)
            (NSColor(cgColor: rgb(hex)) ?? .clear).setFill()
            path.fill()
            NSColor.labelColor.withAlphaComponent(0.3).setStroke()
            path.lineWidth = 1
            path.stroke()
            return true
        }
    }

    @objc private func chose(_ sender: Any?) {
        let now = get()
        if selectedItem?.representedObject as? String == Self.resetting {
            reset?()
            return
        }
        guard let role = selectedItem?.representedObject as? String else {
            // Custom…: the pop-up goes back to what the file says, and the color panel writes from here on.
            refresh()
            let panel = NSColorPanel.shared
            panel.showsAlpha = false
            panel.isContinuous = false
            if let hex = try? style()?.hex(now), let color = NSColor(cgColor: rgb(hex)) { panel.color = color }
            Self.picking = self
            panel.setTarget(self)
            panel.setAction(#selector(picked(_:)))
            panel.orderFront(nil)
            return
        }
        if role != now { set(role) }
    }

    @objc private func picked(_ sender: Any?) {
        guard let c = NSColorPanel.shared.color.usingColorSpace(.sRGB) else { return }
        set(ColorText.hex(red: Double(c.redComponent), green: Double(c.greenComponent), blue: Double(c.blueComponent)))
    }

    /// A pop-up taken off the window no longer hears the color panel.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil, Self.picking === self {
            NSColorPanel.shared.setTarget(nil)
            NSColorPanel.shared.setAction(nil)
        }
    }
}

/// A row shown only while `when` says so.
final class ShownRow: NSView, Refreshing {
    private let when: () -> Bool

    init(_ row: NSView, when: @escaping () -> Bool) {
        self.when = when
        super.init(frame: .zero)
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor), row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let shown = when()
        if isHidden == shown { isHidden = !shown }
    }
}

/// A paint, chosen as `ColorChoice` chooses a color, with more under rules: None where the key has no default, the
/// style's gradients by name, and Gradient, which writes one in place to be changed under the pop-up. A gradient
/// written in place shows as Gradient; Custom… opens the color panel and writes `#rrggbb`.
final class PaintChoice: NSPopUpButton, Refreshing {
    private let offersNone: Bool
    private let style: () -> Style?
    private let get: () -> Painting.Value
    private let set: (Painting.Value) -> Void
    /// Whether the paint shown is one the file does not say, the engine's default: it is shown faded.
    var isDefault: () -> Bool = { false }
    private var built: [String] = []
    private static weak var picking: PaintChoice?

    /// What the items that are no color and no gradient stand for, as their represented object.
    private enum Item { static let none = "none:", inline = "inline:", custom = "custom:" }

    init(width: CGFloat, offersNone: Bool, style: @escaping () -> Style?, get: @escaping () -> Painting.Value, set: @escaping (Painting.Value) -> Void) {
        self.offersNone = offersNone
        self.style = style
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

    private static func tag(_ value: Painting.Value) -> String {
        switch value {
        case .none: return Item.none
        case .color(let c): return "color:" + c
        case .gradient(let g): return "gradient:" + g
        case .inline: return Item.inline
        }
    }

    func refresh() {
        let now = get()
        let palette = style()?.palette ?? [:]
        let roles = style().map(ColorText.roles) ?? []
        let gradients = Painting.gradients(in: style())
        var own: String?
        if case .color(let c) = now, !roles.contains(c) { own = c }
        let key = roles.map { "\($0)=\(palette[$0] ?? "")" } + ["|"] + gradients + ["|", own ?? ""]
        if key != built {
            built = key
            removeAllItems()
            if offersNone {
                add("None", Item.none, hex: nil)
                menu?.addItem(.separator())
            }
            for role in roles { add(ColorText.title(role), "color:" + role, hex: palette[role]) }
            if let own {
                menu?.addItem(.separator())
                add(ColorText.isHex(own) ? "Custom" : own, "color:" + own, hex: ColorText.isHex(own) ? own : nil)
            }
            if !gradients.isEmpty {
                menu?.addItem(.separator())
                for g in gradients { add(ColorText.title(g), "gradient:" + g, hex: nil) }
            }
            menu?.addItem(.separator())
            add("Gradient", Item.inline, hex: nil)
            add("Custom…", Item.custom, hex: nil)
        }
        let tag = Self.tag(now)
        if let i = itemArray.firstIndex(where: { ($0.representedObject as? String) == tag }) { selectItem(at: i) }
        alphaValue = isDefault() ? 0.55 : 1
    }

    private func add(_ title: String, _ value: String, hex: String?) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.representedObject = value
        if let hex {
            item.image = NSImage(size: NSSize(width: 14, height: 12), flipped: false) { rect in
                let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 2.5, yRadius: 2.5)
                (NSColor(cgColor: rgb(hex)) ?? .clear).setFill()
                path.fill()
                NSColor.labelColor.withAlphaComponent(0.3).setStroke()
                path.lineWidth = 1
                path.stroke()
                return true
            }
        }
        menu?.addItem(item)
    }

    @objc private func chose(_ sender: Any?) {
        guard let chosen = selectedItem?.representedObject as? String else { return }
        let now = get()
        let paint: Painting.Value
        switch chosen {
        case Item.none: paint = .none
        case Item.inline: paint = .inline(Gradient(stops: []))
        case Item.custom:
            // The pop-up goes back to what the file says, and the color panel writes from here on.
            refresh()
            let panel = NSColorPanel.shared
            panel.showsAlpha = false
            panel.isContinuous = false
            if case .color(let c) = now, let hex = try? style()?.hex(c), let color = NSColor(cgColor: rgb(hex)) { panel.color = color }
            Self.picking = self
            panel.setTarget(self)
            panel.setAction(#selector(picked(_:)))
            panel.orderFront(nil)
            return
        default:
            let parts = chosen.split(separator: ":", maxSplits: 1).map(String.init)
            paint = parts[0] == "gradient" ? .gradient(parts[1]) : .color(parts[1])
        }
        if Self.tag(paint) != Self.tag(now) || isDefault() { set(paint) }
    }

    @objc private func picked(_ sender: Any?) {
        guard let c = NSColorPanel.shared.color.usingColorSpace(.sRGB) else { return }
        set(.color(ColorText.hex(red: Double(c.redComponent), green: Double(c.greenComponent), blue: Double(c.blueComponent))))
    }

    /// A pop-up taken off the window no longer hears the color panel.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil, Self.picking === self {
            NSColorPanel.shared.setTarget(nil)
            NSColorPanel.shared.setAction(nil)
        }
    }
}

/// A field with a list of names to choose from: what is typed or chosen is written on Return, Tab, leaving, or a
/// choice from the list, and only when it is not what the field last showed.
final class ComboEntry: NSComboBox, Refreshing {
    private let items: () -> [String]
    private let get: () -> String
    private let set: (String) -> Void
    private var shown: String?
    private var listed: [String] = []

    init(width: CGFloat, items: @escaping () -> [String], get: @escaping () -> String, set: @escaping (String) -> Void) {
        self.items = items
        self.get = get
        self.set = set
        super.init(frame: .zero)
        font = Pane.label
        completes = true
        cell?.sendsActionOnEndEditing = true
        target = self
        action = #selector(commit(_:))
        sized(self, width, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func commit(_ sender: Any?) {
        let typed = stringValue
        guard typed != shown else { return }
        shown = typed
        set(typed)
    }

    func refresh() {
        let names = items()
        if names != listed {
            listed = names
            removeAllItems()
            addItems(withObjectValues: names)
        }
        let v = get()
        guard v != shown else { return }
        shown = v
        if let editor = currentEditor() {
            editor.string = v
            editor.selectAll(nil)
        } else {
            stringValue = v
        }
    }
}

/// The Font section's family pop-up: Style's Face, then each place's families under its heading, each family's name
/// set in its own face while the menu is open; the button itself shows the name in the system's face, as Keynote's
/// does, so a tall or wide face never overflows it: it draws an item of its own (`usesItemFromMenu` off), never the
/// menu's, so the face a chosen item wore in the menu is not seen on the button even while the menu closes. A name
/// the sections hold no family for stands above them as written, with a caution mark where the catalog cannot place
/// it at all. Choosing a family writes its regular face.
final class FamilyChoice: NSPopUpButton, NSMenuDelegate, Refreshing {
    private let sections: () -> [FontFields.Section]
    private let shown: () -> FontFields.Shown
    private let set: (String?) -> Void
    private var families: [FontFields.Family] = []
    /// What the menu was last built from: each heading and its families' names, and the name shown as written.
    private var built: [String]?

    private static let styleTag = -1, writtenTag = -2

    init(sections: @escaping () -> [FontFields.Section], shown: @escaping () -> FontFields.Shown, set: @escaping (String?) -> Void) {
        self.sections = sections
        self.shown = shown
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        (cell as? NSPopUpButtonCell)?.usesItemFromMenu = false
        target = self
        action = #selector(chose(_:))
        sized(self, Pane.content, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func rebuild(_ sections: [FontFields.Section], _ shown: FontFields.Shown) {
        removeAllItems()
        families = []
        func add(_ title: String, tag: Int) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.tag = tag
            menu?.addItem(item)
            return item
        }
        _ = add(FontFields.styleFace, tag: FamilyChoice.styleTag)
        if shown.family == nil, let written = shown.written {
            let item = add(written, tag: FamilyChoice.writtenTag)
            if shown.unplaced {
                let caution = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Not found")
                item.image = caution?.withSymbolConfiguration(.init(paletteColors: [.systemYellow]))
                item.toolTip = "No font `\(written)` beside the movie, in the library or on this Mac"
            }
        }
        for section in sections {
            menu?.addItem(.separator())
            let head = NSMenuItem(title: section.heading, action: nil, keyEquivalent: "")
            head.attributedTitle = NSAttributedString(string: section.heading, attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: NSColor.secondaryLabelColor])
            head.isEnabled = false
            head.tag = Int.min
            menu?.addItem(head)
            for family in section.families {
                _ = add(family.name, tag: families.count)
                families.append(family)
            }
        }
        menu?.delegate = self
        autoenablesItems = false
    }

    /// The menu opening: each family set in itself, at the size of the menu's other items.
    func menuWillOpen(_ menu: NSMenu) {
        let size = Double(Pane.body)
        for item in menu.items where families.indices.contains(item.tag) {
            let family = families[item.tag]
            item.attributedTitle = NSAttributedString(string: family.name, attributes: [.font: FontFields.face(of: family).font(size)])
        }
    }

    /// The menu closed: the plain names again, which the button shows.
    func menuDidClose(_ menu: NSMenu) {
        for item in menu.items where families.indices.contains(item.tag) { item.attributedTitle = nil }
    }

    @objc private func chose(_ sender: Any?) {
        let shown = shown()
        switch selectedTag() {
        case FamilyChoice.styleTag:
            if shown.written != nil { set(nil) }
        case let i where families.indices.contains(i):
            let family = families[i]
            if shown.family?.name != family.name || shown.family?.place != family.place { set(FontFields.face(of: family).name) }
        default:
            break
        }
        refresh()
    }

    func refresh() {
        let sections = sections(), shown = shown()
        let key = sections.flatMap { [$0.heading] + $0.families.map(\.name) } + ["", shown.family == nil ? (shown.written ?? "") : "", shown.unplaced ? "!" : ""]
        if key != built {
            built = key
            rebuild(sections, shown)
        }
        if let family = shown.family, let i = families.firstIndex(where: { $0.name == family.name && $0.place == family.place }) {
            selectItem(withTag: i)
        } else {
            selectItem(withTag: shown.written == nil ? FamilyChoice.styleTag : FamilyChoice.writtenTag)
        }
        // The button's own item: the selected one's plain name and mark.
        let face = NSMenuItem(title: selectedItem?.title ?? "", action: nil, keyEquivalent: "")
        face.image = selectedItem?.image
        face.toolTip = selectedItem?.toolTip
        (cell as? NSPopUpButtonCell)?.menuItem = face
        needsDisplay = true
    }
}

/// The Font section's typeface pop-up: the shown family's faces by style name. Empty, and grayed, for the style's
/// face or a name the sections hold no family for.
final class TypefaceChoice: NSPopUpButton, Refreshing {
    private let shown: () -> FontFields.Shown
    private let set: (String) -> Void
    private var listed: [String]?

    init(width: CGFloat, shown: @escaping () -> FontFields.Shown, set: @escaping (String) -> Void) {
        self.shown = shown
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        target = self
        action = #selector(chose(_:))
        sized(self, width, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func chose(_ sender: Any?) {
        let shown = shown(), i = indexOfSelectedItem
        if shown.typefaces.indices.contains(i), i != shown.typeface { set(shown.typefaces[i].name) }
    }

    func refresh() {
        let shown = shown()
        let names = shown.typefaces.map { $0.style.isEmpty ? $0.display : $0.style }
        if names != listed {
            listed = names
            removeAllItems()
            // One item a face, by index: `addItems(withTitles:)` keeps a title once, and two faces of a family may
            // share a style name, which would leave the items out of step with the faces they write.
            for name in names { menu?.addItem(NSMenuItem(title: name, action: nil, keyEquivalent: "")) }
        }
        if let i = shown.typeface { selectItem(at: i) } else { select(nil) }
        isEnabled = !names.isEmpty
    }
}
