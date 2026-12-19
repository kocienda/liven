// The inspector's panes for a cast member's use and for several things selected at once.
//
// A cast member's use shows the params its cast member declares (`Params`): a text field for each name in the cast member file's
// `[params]`, the cast member's default as its placeholder, the use's `with` value in it; a color param is a pop-up of the
// colors it is chosen from (`Params.colors`), the skins for a skin, with Custom… and a Default that takes the use's own out.
//
// Several things show the fields they share (`Sharing`): a field every one of them has, and the numbers of Arrange
// they all hold in the same kind of key. Where their values differ a field is empty over "Multiple"; a value set is
// set on every one as one edit. While any of them is in motion, or stands at the end of a move, Arrange is grayed
// under one line saying so.

import AppKit
import LivenAppCore
import LivenKit

@MainActor enum ParamsPane {
    /// The pane of a cast member's params; nil for a cast member that declares none.
    static func make(castMember: String, _ ctx: Inspecting) -> NSView? {
        guard let scene = ctx.document?.sceneURL else { return nil }
        let at = Params.source(of: castMember, sceneAt: scene, props: ctx.env?.props, styles: Settings().stylesFolder)
        guard let file = try? Params.read(at) else {
            return PaneStack("Params", [paneNote("`\(at.lastPathComponent)` does not read, so its params are not shown.")])
        }
        func control(_ param: Params.Param, fallback: @escaping () -> String) -> NSView {
            // A color param is a pop-up of the colors it is chosen from, with Custom… for any other and Default back.
            if let roles = Params.colors(for: param, in: ctx.env?.style) {
                let written = { [weak ctx] () -> String in
                    guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
                    return Params.text(param.name, of: one, in: file)
                }
                let pop = ColorChoice(width: ShapePane.control, style: { [weak ctx] in ctx?.env?.style }, roles: { roles }, reset: { [weak ctx] in
                    guard let ctx, let one = ctx.one else { return }
                    ctx.edit(Params.set(param.name, to: "", of: one))
                }, get: { written().isEmpty ? fallback() : written() }, set: { [weak ctx] role in
                    guard let ctx, let one = ctx.one else { return }
                    ctx.edit(Params.set(param.name, to: role, of: one))
                })
                pop.isDefault = { written().isEmpty }
                pop.refresh()
                pop.setAccessibilityLabel(param.name)
                return LabelRow(param.name, pop)
            }
            let entry = TextEntry(width: ShapePane.control, get: { [weak ctx] in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
                return Params.text(param.name, of: one, in: file)
            }, placeholder: fallback, set: { [weak ctx] typed in
                guard let ctx, let one = ctx.one else { return }
                ctx.edit(Params.set(param.name, to: typed, of: one))
            })
            entry.setAccessibilityLabel(param.name)
            return LabelRow(param.name, entry)
        }
        let rows = Params.declared(in: file).map { param -> NSView in
            // What the use's casting gives a param it does not write, which its field shows in the default's place.
            let fallback = { [weak ctx] () -> String in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return param.fallback }
                return Params.cast(param.name, of: one, in: file, drawing: ctx.drawing) ?? param.fallback
            }
            let row = control(param, fallback: fallback)
            // A param a formula, a go or a pose moves in time shows its value at the playhead under its field, as
            // In Each Frame shows a formula's; hidden for one that does not move.
            let now = ValueLine { [weak ctx] in
                guard let ctx, ctx.failure == nil, let one = ctx.one, let file = ctx.file,
                      let use = Params.useName(of: one, in: file, drawing: ctx.drawing) else { return nil }
                return Params.reading(param.name, of: use, drawing: ctx.drawing, at: ctx.time).map { .value($0) }
            }
            guard let one = ctx.one, let file = ctx.file,
                  Params.taken(param.name, of: one, in: file, drawing: ctx.drawing, scene: scene) != nil else { return PaneStack(nil, gap: 2, [row, now]) }
            let caption = LiveLabel(font: Pane.caption, color: .secondaryLabelColor) { [weak ctx] in
                guard let ctx, let one = ctx.one, let file = ctx.file else { return "" }
                return Params.taken(param.name, of: one, in: file, drawing: ctx.drawing, scene: scene) ?? ""
            }
            sized(caption, Pane.content, 14)
            return PaneStack(nil, gap: 2, [row, now, caption])
        }
        return rows.isEmpty ? nil : PaneStack("Params", rows)
    }
}

@MainActor enum SeveralPane {
    static let multiple = "Multiple"

    /// The panes for several things: the fields they share, where they share any, and Arrange.
    static func panes(_ ctx: Inspecting) -> [NSView] {
        let fields = ctx.file.map { Sharing.fields(of: ctx.selection, in: $0) } ?? []
        let rows = fields.flatMap { row($0, ctx) }
        return (rows.isEmpty ? [] : [PaneStack(nil, rows)]) + [arrange(ctx)]
    }

    private static func written(_ field: ShapeField, _ ctx: Inspecting?) -> (value: Any?, multiple: Bool) {
        guard let ctx, let file = ctx.file else { return (nil, false) }
        return Sharing.written(field.key, of: ctx.selection, in: file)
    }

    private static func set(_ field: ShapeField, _ value: Any?, _ ctx: Inspecting?) {
        guard let ctx else { return }
        ctx.edit(Sharing.set(field, to: value, of: ctx.selection))
    }

    private static func row(_ field: ShapeField, _ ctx: Inspecting) -> [NSView] {
        func entry(_ show: @escaping (Any?) -> String, _ read: @escaping (String) -> Any??) -> NSView {
            let entry = TextEntry(width: ShapePane.control, get: { [weak ctx] in show(written(field, ctx).value) },
                                  placeholder: { [weak ctx] in written(field, ctx).multiple ? multiple : field.fallback ?? "" },
                                  set: { [weak ctx] typed in
                // What does not read as the field's kind of value is not written; the field goes back.
                guard let value = read(typed.trimmingCharacters(in: .whitespaces)) else { ctx?.edit(Edit(field.label) { _ in }); return }
                if value == nil, field.required { ctx?.edit(Edit(field.label) { _ in }); return }
                set(field, value, ctx)
            })
            entry.setAccessibilityLabel(field.label)
            return LabelRow(field.label, entry)
        }
        func number(_ range: ClosedRange<Double>, _ places: Int) -> NSView {
            entry({ FieldValue.number($0).map { FieldValue.number($0, places: places) } ?? "" }) { typed in
                if typed.isEmpty { return .some(nil) }
                guard let x = Double(typed), x.isFinite else { return nil }
                return .some(FieldValue.held(x, in: range, places: places))
            }
        }
        switch field.control {
        // Several paints are chosen as colors: a gradient they share shows by its name, one written in place as Multiple.
        case .color, .paint:
            let pop = ColorChoice(width: ShapePane.control, style: { [weak ctx] in ctx?.env?.style }, get: { [weak ctx] in
                let now = written(field, ctx)
                return now.multiple ? "" : (now.value as? String) ?? field.fallback ?? ""
            }, set: { [weak ctx] in set(field, $0, ctx) })
            pop.isDefault = { [weak ctx] in
                let now = written(field, ctx)
                return !now.multiple && now.value == nil
            }
            pop.refresh()
            return [LabelRow(field.label, pop)]

        case .choice(let words, let none):
            // The first choice stands for values that differ, and choosing it changes nothing.
            let titles: [String?] = [multiple, nil] + (none ? ["None"] : []) + words.map(ColorText.title)
            let first = none ? 2 : 1
            let pop = Choices(titles, width: ShapePane.control, get: { [weak ctx] in
                let now = written(field, ctx)
                if now.multiple { return 0 }
                let word = (now.value as? String) ?? field.fallback
                return (word.flatMap { words.firstIndex(of: $0) }).map { $0 + first } ?? (none ? 1 : 0)
            }, set: { [weak ctx] i in
                guard i > 0 else { ctx?.edit(Edit(field.label) { _ in }); return }
                set(field, none && i == 1 ? nil : words[i - first], ctx)
            })
            return [LabelRow(field.label, pop)]

        case .word, .path, .font:
            return [entry({ FieldValue.text($0) }) { .some(FieldValue.word($0)) }]

        case .crop:
            return [entry({ FieldValue.cropText($0) }) { .some(FieldValue.crop($0)) }]

        case .number(let range, _, let places), .slider(let range, _, let places):
            return [number(range, places)]

        case .flag:
            let pop = Choices([multiple, nil, "On", "Off"], width: ShapePane.control, get: { [weak ctx] in
                let now = written(field, ctx)
                if now.multiple { return 0 }
                return (FieldValue.flag(now.value) ?? (field.fallback == "true")) ? 2 : 3
            }, set: { [weak ctx] i in
                guard i > 1 else { ctx?.edit(Edit(field.label) { _ in }); return }
                set(field, i == 2, ctx)
            })
            return [LabelRow(field.label, pop)]

        case .lengths:
            return [entry({ FieldValue.lengthsText($0) }) { FieldValue.lengths($0) }]

        case .points:
            return [entry({ FieldValue.pointsText($0) }) { FieldValue.points($0) }]

        case .direction:
            return [entry({ FieldValue.lengthsText($0) }) { FieldValue.direction($0) }]

        case .points3:
            return [entry({ FieldValue.pointsText($0, dimension: 3) }) { FieldValue.points($0, dimension: 3) }]

        case .rings:
            return [entry({ FieldValue.ringsText($0) }) { FieldValue.rings($0) }]

        case .pattern:
            return [entry({ FieldValue.patternText($0) }) { FieldValue.pattern($0) }]

        case .edgeLine:
            return [entry({ FieldValue.edgeLineText($0) }) { FieldValue.edgeLine($0) }]

        case .swells:
            return [entry({ FieldValue.swellsText($0) }) { FieldValue.swells($0) }]

        case .wraps:
            return [entry({ FieldValue.wrapsText($0) }) { FieldValue.wraps($0) }]

        case .cage:
            // A cage is written in its member's file; the row says how large it is, and edits nothing.
            let entry = TextEntry(width: ShapePane.control, get: { [weak ctx] in
                let now = written(field, ctx)
                return now.multiple ? "" : FieldValue.cageText(now.value)
            }, set: { _ in })
            entry.isEditable = false
            entry.setAccessibilityLabel(field.label)
            return [LabelRow(field.label, entry)]

        case .landings:
            return [entry({ FieldValue.landingsText($0) }) { FieldValue.landings($0) }]

        case .joins:
            return [entry({ FieldValue.joinsText($0) }) { FieldValue.joins($0) }]

        case .names:
            return [entry({ FieldValue.namesText($0) }) { FieldValue.names($0) }]

        case .box:
            return [entry({ FieldValue.boxText($0) }) { FieldValue.box($0) }]

        case .pair(let range):
            return [entry({ FieldValue.boxText($0) }) { typed in FieldValue.pair(typed, in: range).map { .some(FieldValue.written($0)) } }]

        case .span:
            return [entry({ v in FieldValue.span(v).map { $0.map { FieldValue.number($0, places: 2) }.joined(separator: ", ") } ?? "" }) { typed in
                if typed.isEmpty { return .some(nil) }
                let parts = typed.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
                guard parts.count == 2, let span = parts as? [Double] else { return nil }
                return .some(span)
            }]
        }
    }

    /// Position, Size and Rotate for several: each number they all hold, empty over "Multiple" where it differs.
    private static func arrange(_ ctx: Inspecting) -> NSView {
        let head = SeveralHead(wrappingLabelWithString: "")
        head.font = Pane.caption
        head.textColor = .secondaryLabelColor
        head.isSelectable = false
        head.preferredMaxLayoutWidth = Pane.content
        sized(head, Pane.content, nil)
        head.context = ctx

        func field(_ label: String, _ measure: Measuring.Measure, _ value: @escaping (Sharing.Measures) -> Sharing.Shared) -> (TextEntry, Captioned) {
            let entry = TextEntry(width: Pane.wideField, get: { [weak head] in
                if let head, case .same(let v) = value(head.now) { return FieldValue.number(v, places: 2) }
                return ""
            }, placeholder: { [weak head] in head.map { value($0.now) } == .multiple ? multiple : "" }, set: { [weak ctx] typed in
                guard let ctx, let layout = ctx.layout else { return }
                guard let x = Double(typed.trimmingCharacters(in: .whitespaces)), x.isFinite else { ctx.edit(Edit(measure.name) { _ in }); return }
                ctx.edit(Sharing.set(measure, to: x, of: ctx.selection, in: layout))
            })
            entry.alignment = .right
            entry.setAccessibilityLabel(label)
            return (entry, Captioned(label, width: Pane.wideField, entry))
        }
        func row(_ fields: [Captioned]) -> Beside { Beside(fields, gap: 12, height: Pane.control + 16) }
        let x = field("X", .x) { $0.x }, y = field("Y", .y) { $0.y }
        let width = field("Width", .width) { $0.width }, height = field("Height", .height) { $0.height }
        let angle = field("Angle", .angle) { $0.angle }
        let place = row([x.1, y.1]), size = row([width.1, height.1]), turn = row([angle.1])
        let sizeTitle = sized(paneLabel("Size", font: Pane.title), nil, 16)
        let placeTitle = sized(paneLabel("Position", font: Pane.title), nil, 16)

        head.apply = { m, writes in
            for (entry, _) in [x, y, width, height, angle] where entry.isEnabled != writes { entry.isEnabled = writes }
            // A number not every one of them holds is not shown; while they write nothing the fields stay, grayed.
            x.1.isHidden = writes && m.x == .none
            y.1.isHidden = writes && m.y == .none
            place.isHidden = x.1.isHidden && y.1.isHidden
            placeTitle.isHidden = place.isHidden
            width.1.isHidden = writes && m.width == .none
            height.1.isHidden = writes && m.height == .none
            size.isHidden = width.1.isHidden && height.1.isHidden
            sizeTitle.isHidden = size.isHidden
        }
        let stack = PaneStack(nil, [head, placeTitle, place, sizeTitle, size, sized(paneLabel("Rotate", font: Pane.title), nil, 16), turn])
        // Each of the three starts as a pane does, a little under the one before.
        for row in [place, size] { stack.setCustomSpacing(Pane.bottom + Pane.rowGap, after: row) }
        return stack
    }
}

/// The line over several things' Arrange that says why it writes nothing, hidden while it does. It reads what they
/// share once for every field, and keeps the last it read.
final class SeveralHead: NSTextField, Refreshing {
    weak var context: Inspecting?
    private(set) var now = Sharing.Measures()
    var apply: @MainActor (Sharing.Measures, Bool) -> Void = { _, _ in }

    func refresh() {
        guard let ctx = context, let layout = ctx.layout, let file = ctx.file else { return }
        let read = Sharing.measures(of: ctx.selection, in: layout, file: file)
        if let read { now = read }
        stringValue = read == nil ? "One of them is in motion at this time, or stands at the end of a move. Move the playhead to where they all stand at rest." : ""
        isHidden = read != nil
        apply(now, read != nil)
    }
}
