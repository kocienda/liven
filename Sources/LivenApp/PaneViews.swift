// The inspector's measurements and controls: Keynote's Format sidebar, as Phraso lays its style inspector out on it.
// Copied from Phraso (`Sources/PhrasoApp/StyleViews.swift`) and not shared with it, since nothing is fetched to build.
// Each control takes a `get` and a `set` closure and shows what `get` gives again on `refresh()`; nothing here knows
// what a scene is.

import AppKit

/// The measurements of Keynote's Format sidebar, read from its inspector nibs (TMATextInspector, TMAPositionInspector,
/// TMARotateInspector, TMAShadowDrop…, TMAStrokeBasic…, TMATextSpacingInspector). Every pane is laid out on them.
enum Pane {
    static let width: CGFloat = 270        // a pane
    static let margin: CGFloat = 16        // leading and trailing
    static let content: CGFloat = 238      // width - 2 * margin
    static let control: CGFloat = 24       // the height of a control row
    static let rowGap: CGFloat = 9         // between control rows
    static let titleTop: CGFloat = 13      // pane top to its title
    static let bodyTop: CGFloat = 4        // a section's header to its first row
    static let titleBottom: CGFloat = 12   // title to the first control
    static let bottom: CGFloat = 13        // last control to the pane's end
    static let field: CGFloat = 50         // a value field
    static let wideField: CGFloat = 65     // X, Y, Angle
    static let stepperGap: CGFloat = 3     // field to its stepper
    static let well = CGSize(width: 66, height: 23)
    static let slider: CGFloat = 151       // a slider beside a field and stepper
    /// The top rail: the first strip of each of the window's columns, the sidebar's tabs, the Editor Header and the
    /// Property Inspector's head, all one height on their column's ground with one hairline under them, inside the
    /// height, and their controls the same inset from the column's edges.
    static let rail: CGFloat = 36
    static let railInset: CGFloat = 12
    /// The app's one scale of type: body and control text, and the one size under it, a secondary line's. Nothing
    /// is set smaller, and no control is drawn at the small or mini size.
    static let body: CGFloat = 13
    static let captionSize: CGFloat = 11
    /// A Score row's name, between the two: a row is a line of a list, read at a glance beside its bars.
    static let rowName: CGFloat = 12
    static let label = NSFont.systemFont(ofSize: body)
    static let title = NSFont.systemFont(ofSize: body, weight: .semibold)
    static let caption = NSFont.systemFont(ofSize: captionSize)
    /// The sidebar's gray, under white fields and wells.
    static let background = NSColor(name: nil) { a in
        a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.925, alpha: 1)
    }
    /// The width a scroll bar takes when the system always shows them (none when they overlay).
    @MainActor static var scroller: CGFloat {
        NSScroller.preferredScrollerStyle == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
    }
}

/// A view that reads what it shows and shows it again whenever that may have changed.
@MainActor protocol Refreshing: AnyObject {
    func refresh()
}

/// A view that dims with the controls in it, the way a disabled row does.
@MainActor protocol Enabling: AnyObject {
    var isEnabled: Bool { get set }
}

extension NSControl: Enabling {}

/// A view laid out top down, so a scroll view starts at its top.
class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// A label in one of the pane's fonts.
@MainActor func paneLabel(_ s: String, font: NSFont = Pane.label, color: NSColor = .labelColor) -> NSTextField {
    let l = NSTextField(labelWithString: s)
    l.font = font
    l.textColor = color
    l.lineBreakMode = .byTruncatingTail
    return l
}

/// Pins a view to a size, either side left free when nil.
@discardableResult @MainActor func sized<V: NSView>(_ v: V, _ w: CGFloat?, _ h: CGFloat?) -> V {
    v.translatesAutoresizingMaskIntoConstraints = false
    if let w { v.widthAnchor.constraint(equalToConstant: w).isActive = true }
    if let h { v.heightAnchor.constraint(equalToConstant: h).isActive = true }
    return v
}

/// A pane: an optional bold title, then control rows a fixed gap apart, with Keynote's top and bottom margins.
final class PaneStack: NSStackView {
    /// The pane's title, which an accordion section's header carries in its place (`dropTitle`).
    let title: String?
    private var titleView: NSView?

    init(_ title: String?, gap: CGFloat = Pane.rowGap, _ rows: [NSView]) {
        self.title = title
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = gap
        edgeInsets = NSEdgeInsets(top: Pane.titleTop, left: 0, bottom: Pane.bottom, right: 0)
        if let title {
            let t = sized(paneLabel(title, font: Pane.title), nil, 16)
            addArrangedSubview(t)
            setCustomSpacing(gap == Pane.rowGap ? Pane.titleBottom : gap, after: t)
            titleView = t
        }
        rows.forEach(addArrangedSubview)
        sized(self, Pane.content, nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The title taken out, for a pane shown under a header that says it.
    func dropTitle() {
        guard let titleView else { return }
        titleView.removeFromSuperview()
        self.titleView = nil
        edgeInsets.top = Pane.bodyTop
    }
}

/// A rounded tint for a name to sit in.
final class RoundedWell: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 8
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.08).cgColor
        }
    }
}

/// A pane title that is also the switch for the pane (Keynote's Shadow, Reflection).
final class CheckTitle: NSButton, Refreshing {
    private let get: () -> Bool
    private let set: (Bool) -> Void

    init(_ text: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        setButtonType(.switch)
        // the label sits a little further from the box than a plain checkbox's
        attributedTitle = NSAttributedString(string: "\u{2009}" + text, attributes: [.font: Pane.title])
        target = self
        action = #selector(toggled(_:))
        sized(self, nil, 16)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func toggled(_ sender: Any?) { set(state == .on) }

    func refresh() { state = get() ? .on : .off }
}

/// Label on the left, its control against the right margin, on one control row.
final class LabelRow: NSView, Enabling {
    private let name: NSTextField
    private let control: NSView

    init(_ label: String, _ control: NSView) {
        name = paneLabel(label)
        self.control = control
        super.init(frame: .zero)
        for v in [name, control] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            v.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            control.trailingAnchor.constraint(equalTo: trailingAnchor),
            name.trailingAnchor.constraint(lessThanOrEqualTo: control.leadingAnchor, constant: -8),
        ])
        sized(self, Pane.content, Pane.control)
        // A control that names itself keeps its name; any other is read out by its row's label.
        if !label.isEmpty, (control.accessibilityLabel() ?? "").isEmpty { control.setAccessibilityLabel(label) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isEnabled = true {
        didSet {
            name.textColor = isEnabled ? .labelColor : .tertiaryLabelColor
            (control as? Enabling)?.isEnabled = isEnabled
        }
    }
}

/// Keynote's slider row: the name on its own line, then the slider with its field and stepper against the right
/// margin.
final class SliderRow: NSView, Refreshing, Enabling {
    private let name: NSTextField
    private let slider = NSSlider()
    private let field: ValueField
    private let get: () -> CGFloat
    private let set: (CGFloat) -> Void
    /// A weighted slider's travel to its value and back (`JauntDial`); none where the slider moves by the value.
    private let toValue: ((CGFloat) -> CGFloat)?
    private let toTravel: ((CGFloat) -> CGFloat)?

    /// `range` is the slider's travel: the value's own, or with `toValue` and `toTravel` the travel they map from.
    init(_ label: String, field: ValueField, in range: ClosedRange<CGFloat>, get: @escaping () -> CGFloat, set: @escaping (CGFloat) -> Void,
         toValue: ((CGFloat) -> CGFloat)? = nil, toTravel: ((CGFloat) -> CGFloat)? = nil) {
        name = paneLabel(label)
        self.field = field
        self.get = get
        self.set = set
        self.toValue = toValue
        self.toTravel = toTravel
        super.init(frame: .zero)
        slider.minValue = Double(range.lowerBound)
        slider.maxValue = Double(range.upperBound)
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(slid(_:))
        for v in [name, slider, field] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            name.topAnchor.constraint(equalTo: topAnchor),
            name.leadingAnchor.constraint(equalTo: leadingAnchor),
            name.heightAnchor.constraint(equalToConstant: 16),
            slider.leadingAnchor.constraint(equalTo: leadingAnchor),
            slider.widthAnchor.constraint(equalToConstant: Pane.slider),
            slider.centerYAnchor.constraint(equalTo: field.centerYAnchor),
            field.topAnchor.constraint(equalTo: name.bottomAnchor),
            field.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        sized(self, Pane.content, 16 + Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func slid(_ sender: Any?) {
        let travel = CGFloat(slider.doubleValue)
        let v = toValue?(travel) ?? travel
        field.show(v)
        set(v)
    }

    func refresh() { slider.doubleValue = Double(toTravel?(get()) ?? get()) }

    var isEnabled = true {
        didSet {
            name.textColor = isEnabled ? .labelColor : .tertiaryLabelColor
            slider.isEnabled = isEnabled
            field.isEnabled = isEnabled
        }
    }
}

/// A slider's values while it is dragged, made one edit when the drag ends: the edit is asked for after the run loop
/// leaves its tracking mode, and only the last value put is written.
final class Settled: NSObject {
    private let write: (CGFloat) -> Void
    private var pending: CGFloat?

    init(_ write: @escaping (CGFloat) -> Void) { self.write = write }

    func put(_ value: CGFloat) {
        pending = value
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(settle), object: nil)
        perform(#selector(settle), with: nil, afterDelay: 0)
    }

    @objc private func settle() {
        guard let value = pending else { return }
        pending = nil
        write(value)
    }
}

/// A control with its name in small type centered beneath its first `width` points.
final class Captioned: NSView {
    init(_ caption: String, width: CGFloat, _ content: NSView) {
        super.init(frame: .zero)
        let label = paneLabel(caption, font: Pane.caption, color: .secondaryLabelColor)
        label.alignment = .center
        for v in [content, label] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor),
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.heightAnchor.constraint(equalToConstant: Pane.control),
            label.topAnchor.constraint(equalTo: content.bottomAnchor, constant: 2),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.widthAnchor.constraint(equalToConstant: width),
            label.heightAnchor.constraint(equalToConstant: 14),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// A number with its unit inside the field and a stepper beside it: Keynote's "120 pt". The field also steps with the
/// arrow keys, as Keynote's do: Up and Down move the value by one step (ten with Shift) from whatever is typed, and
/// leave it selected so the next number typed replaces it.
final class ValueField: NSView, NSTextFieldDelegate, Refreshing, Enabling {
    let field = NSTextField()
    let stepper = NSStepper()
    private let range: ClosedRange<CGFloat>
    private let step: CGFloat
    private let formatter: NumberFormatter
    private let get: () -> CGFloat
    private let set: (CGFloat) -> Void

    /// The value the field last showed, which tells a change made elsewhere from one being typed.
    private var shown: CGFloat?
    /// Whether the value shown is one the file does not say, the engine's default: it is shown grayed, as a
    /// placeholder is.
    var isDefault: () -> Bool = { false }
    /// The field emptied, where an empty field means something (the key taken away); nil where it does not, and an
    /// empty field goes back to its value.
    var cleared: (() -> Void)?
    /// The formula the file writes for this value, shown as text in place of a number; nil for a number.
    var expression: () -> String? = { nil }
    /// Text typed as a formula, or typed over one: a formula is written as text, never read as a number. Nil where
    /// this value takes no formula, and text starting with `=` goes back to the value.
    var commitExpression: ((String) -> Void)?

    /// The formula the field last showed, nil while it shows a number.
    private var shownExpression: String?
    /// Text the field was left with that is a formula, or was typed over one, which the formatter does not read.
    private var typedText: String?

    init(in range: ClosedRange<CGFloat>, step: CGFloat = 1, fraction: Int = 0, width: CGFloat = Pane.field,
         suffix: String = "", stepperGap: CGFloat = Pane.stepperGap,
         get: @escaping () -> CGFloat, set: @escaping (CGFloat) -> Void) {
        self.range = range
        self.step = step
        self.get = get
        self.set = set
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = fraction
        f.isLenient = true
        let unit = suffix.isEmpty ? "" : (suffix == "°" || suffix == "%" ? suffix : " " + suffix)
        f.positiveSuffix = unit
        f.negativeSuffix = unit
        formatter = f
        super.init(frame: .zero)

        field.bezelStyle = .roundedBezel
        field.font = Pane.label
        field.alignment = .right
        field.formatter = formatter
        field.delegate = self
        field.target = self
        field.action = #selector(commit(_:))
        // Tab and a click elsewhere write the field as Return does.
        field.cell?.sendsActionOnEndEditing = true
        stepper.minValue = Double(range.lowerBound)
        stepper.maxValue = Double(range.upperBound)
        stepper.increment = Double(step)
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(stepped(_:))
        for v in [field, stepper] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor),
            field.widthAnchor.constraint(equalToConstant: width),
            field.topAnchor.constraint(equalTo: topAnchor),
            field.bottomAnchor.constraint(equalTo: bottomAnchor),
            stepper.leadingAnchor.constraint(equalTo: field.trailingAnchor, constant: stepperGap),
            stepper.trailingAnchor.constraint(equalTo: trailingAnchor),
            stepper.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: Pane.control),
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isEnabled = true {
        didSet {
            field.isEnabled = isEnabled
            stepper.isEnabled = isEnabled && shownExpression == nil
            // a stepper draws its arrows as they were when its value was last set, so one switched back on is given
            // its value again
            let v = stepper.doubleValue
            stepper.doubleValue = v == stepper.maxValue ? stepper.minValue : stepper.maxValue
            stepper.doubleValue = v
        }
    }

    func refresh() {
        if let text = expression() {
            // A formula is shown as written, in the field's own color, with nothing to step.
            field.textColor = .controlTextColor
            if stepper.isEnabled { stepper.isEnabled = false }
            guard text != shownExpression else { return }
            shownExpression = text
            shown = nil
            field.formatter = nil
            // A formula reads from its start, and one wider than the field ends in an ellipsis and is read whole
            // in its tooltip or by clicking in.
            field.alignment = .left
            field.lineBreakMode = .byTruncatingTail
            field.cell?.truncatesLastVisibleLine = true
            field.toolTip = text
            if let editor = field.currentEditor() {
                editor.string = text
                editor.selectAll(nil)
            } else {
                field.stringValue = text
            }
            return
        }
        if shownExpression != nil {
            shownExpression = nil
            shown = nil
            field.formatter = formatter
            field.alignment = .right
            field.toolTip = nil
            stepper.isEnabled = isEnabled
        }
        let v = get()
        stepper.doubleValue = Double(v)
        field.textColor = isDefault() ? .placeholderTextColor : .controlTextColor
        // a field being typed in keeps its text, unless the value is changed from elsewhere (an undo, the file
        // changed on disk); the field writes its own changes
        guard v != shown else { return }
        shown = v
        if let editor = field.currentEditor() {
            editor.string = formatter.string(from: NSNumber(value: Double(v))) ?? ""
            editor.selectAll(nil)
        } else {
            field.objectValue = NSNumber(value: Double(v))
        }
    }

    private func clamp(_ v: CGFloat) -> CGFloat { min(max(v, range.lowerBound), range.upperBound) }

    @objc private func commit(_ field: NSTextField) {
        // A formula, or anything typed over one, is written as text: what it reads as is the file's to say.
        if let text = typedText {
            typedText = nil
            emptied = false
            let was = shownExpression
            guard text.trimmingCharacters(in: .whitespaces) != was?.trimmingCharacters(in: .whitespaces) else { return }
            shownExpression = nil
            shown = nil
            commitExpression?(text)
            refresh()
            return
        }
        // An emptied field is no number: where an empty field means something it is taken, and either way the
        // field then shows what the file says.
        if emptied {
            emptied = false
            shown = nil
            cleared?()
            shown = nil
            refresh()
            return
        }
        let v = clamp(CGFloat(field.doubleValue))
        // Leaving a field as it was writes nothing: a value the file does not say stays unsaid.
        guard v != shown else {
            field.objectValue = NSNumber(value: Double(v))
            return
        }
        shown = v
        set(v)
        field.objectValue = NSNumber(value: Double(v))
    }

    /// Shows a value set from beside the field (its slider), as the field's own.
    func show(_ v: CGFloat) {
        shown = v
        stepper.doubleValue = Double(v)
        field.objectValue = NSNumber(value: Double(v))
    }

    /// Whether the text being left is empty, which the lenient formatter would read as zero.
    private var emptied = false

    func control(_ control: NSControl, textShouldEndEditing fieldEditor: NSText) -> Bool {
        let text = fieldEditor.string.trimmingCharacters(in: .whitespaces)
        emptied = text.isEmpty
        typedText = !emptied && (shownExpression != nil || text.hasPrefix("=")) ? fieldEditor.string : nil
        return true
    }

    /// Text starting with `=` is no number, and is taken as typed, for `commit` to write as a formula.
    func control(_ control: NSControl, didFailToFormatString string: String, errorDescription error: String?) -> Bool {
        string.trimmingCharacters(in: .whitespaces).hasPrefix("=")
    }

    @objc private func stepped(_ stepper: NSStepper) {
        let v = clamp(CGFloat(stepper.doubleValue))
        shown = v
        set(v)
        let text = formatter.string(from: NSNumber(value: Double(v))) ?? ""
        if let editor = field.currentEditor() { editor.string = text } else { field.objectValue = NSNumber(value: Double(v)) }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        let direction: CGFloat
        var steps: CGFloat = 1
        switch selector {
        case #selector(NSResponder.moveUp(_:)): direction = 1
        case #selector(NSResponder.moveDown(_:)): direction = -1
        case #selector(NSResponder.moveUpAndModifySelection(_:)): direction = 1; steps = 10
        case #selector(NSResponder.moveDownAndModifySelection(_:)): direction = -1; steps = 10
        default: return false
        }
        // A formula has nothing to step.
        guard shownExpression == nil else { return false }
        let typed = formatter.number(from: textView.string).map { CGFloat($0.doubleValue) }
        let v = clamp((typed ?? get()) + direction * steps * step)
        shown = v
        set(v)
        textView.string = formatter.string(from: NSNumber(value: Double(v))) ?? ""
        textView.selectAll(nil)
        return true
    }
}

/// A segmented control that stays the width it is given, in equal segments.
final class Segments: NSSegmentedControl, Refreshing {
    private let get: () -> Int
    private let set: (Int) -> Void

    init(_ labels: [String], get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        segmentCount = labels.count
        for (i, l) in labels.enumerated() { setLabel(l, forSegment: i) }
        trackingMode = .selectOne
        segmentDistribution = .fillEqually
        target = self
        action = #selector(changed(_:))
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) {
        if (0..<segmentCount).contains(selectedSegment) { set(selectedSegment) }
    }

    func refresh() { selectedSegment = get() }
}

/// A pop-up of choices at the pane's width. A nil title is a rule between choices,
/// and a choice is counted without the rules.
final class Choices: NSPopUpButton, Refreshing {
    private let get: () -> Int
    private let set: (Int) -> Void
    /// Whether the choice shown is one the file does not say, the engine's default: it is shown faded.
    var isDefault: () -> Bool = { false }

    init(_ titles: [String?], width: CGFloat = Pane.content, get: @escaping () -> Int, set: @escaping (Int) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero, pullsDown: false)
        font = Pane.label
        var n = 0
        for title in titles {
            guard let title else {
                menu?.addItem(.separator())
                continue
            }
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.tag = n
            menu?.addItem(item)
            n += 1
        }
        target = self
        action = #selector(chose(_:))
        sized(self, width, nil)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Choosing what is already shown changes nothing.
    @objc private func chose(_ sender: Any?) {
        let tag = selectedTag()
        if tag != get() { set(tag) }
    }

    func refresh() {
        selectItem(withTag: get())
        alphaValue = isDefault() ? 0.55 : 1
    }
}

/// A field of text: a word, a time, a name. It writes what it holds on Return, Tab or leaving, and only when that is
/// not what it last showed; an empty field shows `placeholder`, which is how a value the file does not say is shown.
final class TextEntry: NSTextField, Refreshing {
    private let get: () -> String
    private let hint: () -> String
    private let set: (String) -> Void
    /// The text the field last showed, which tells a change made elsewhere from one being typed.
    private var shown: String?

    init(width: CGFloat, get: @escaping () -> String, placeholder: @escaping () -> String = { "" }, set: @escaping (String) -> Void) {
        self.get = get
        self.hint = placeholder
        self.set = set
        super.init(frame: .zero)
        bezelStyle = .roundedBezel
        font = Pane.label
        lineBreakMode = .byTruncatingTail
        cell?.usesSingleLineMode = true
        cell?.isScrollable = true
        cell?.sendsActionOnEndEditing = true
        target = self
        action = #selector(commit(_:))
        sized(self, width, Pane.control)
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
        placeholderString = hint()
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

/// Plain text that says something of the scene, read again on every refresh.
final class LiveLabel: NSTextField, Refreshing {
    private let get: () -> String

    init(font: NSFont = Pane.label, color: NSColor = .labelColor, get: @escaping () -> String) {
        self.get = get
        super.init(frame: .zero)
        isEditable = false
        isSelectable = false
        isBordered = false
        drawsBackground = false
        self.font = font
        textColor = color
        lineBreakMode = .byTruncatingMiddle
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func refresh() {
        let s = get()
        if stringValue != s { stringValue = s }
        toolTip = s
    }
}

/// Views side by side from the leading edge, a gap apart, on a row of the pane's width.
final class Beside: NSView {
    init(_ views: [NSView], gap: CGFloat, height: CGFloat) {
        super.init(frame: .zero)
        var edge = leadingAnchor
        for (i, v) in views.enumerated() {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: edge, constant: i == 0 ? 0 : gap),
                v.topAnchor.constraint(equalTo: topAnchor),
            ])
            edge = v.trailingAnchor
        }
        sized(self, Pane.content, height)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// A line of small type that wraps at the pane's width: why a pane's controls are grayed, what a pane is showing.
@MainActor func paneNote(_ s: String) -> NSTextField {
    let l = NSTextField(wrappingLabelWithString: s)
    l.font = Pane.caption
    l.textColor = .secondaryLabelColor
    l.isSelectable = false
    l.preferredMaxLayoutWidth = Pane.content
    return sized(l, Pane.content, nil)
}

/// Grays every control in `view`, the way a pane that cannot write shows what it holds.
@MainActor func dim(_ view: NSView) {
    (view as? Enabling)?.isEnabled = false
    view.subviews.forEach(dim)
}

/// Every control in `view` shows what it reads again.
@MainActor func refreshAll(in view: NSView) {
    (view as? Refreshing)?.refresh()
    view.subviews.forEach(refreshAll)
}

/// A color well at Keynote's size: the swatch opens the palette, the wheel the panel. It holds an opaque color, since
/// a scene's color has no alpha.
final class ColorWell: NSColorWell, Refreshing {
    private let get: () -> NSColor
    private let set: (NSColor) -> Void

    init(width: CGFloat = Pane.well.width, style: NSColorWell.Style = .expanded, get: @escaping () -> NSColor, set: @escaping (NSColor) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: NSRect(origin: .zero, size: CGSize(width: width, height: Pane.well.height)))
        colorWellStyle = style
        target = self
        action = #selector(changed(_:))
        sized(self, width, Pane.well.height)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) {
        guard let c = color.usingColorSpace(.sRGB) else { return }
        set(c.withAlphaComponent(1))
    }

    func refresh() {
        let c = get()
        if color != c { color = c }
    }
}

/// One of Keynote's two flip buttons: 37 by 24, lit while it is on.
final class FlipButton: NSButton, Refreshing {
    private let get: () -> Bool
    private let set: (Bool) -> Void

    init(symbol: String, help: String, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
        self.get = get
        self.set = set
        super.init(frame: .zero)
        setButtonType(.pushOnPushOff)
        bezelStyle = .push
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: help)
        imagePosition = .imageOnly
        toolTip = help
        target = self
        action = #selector(toggled(_:))
        sized(self, 37, Pane.control)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func toggled(_ sender: Any?) { set(state == .on) }

    func refresh() { state = get() ? .on : .off }
}


/// The top rail's hairline: its whole 1 pt frame filled in the separator's color, as the Editor Header draws its own,
/// so the rail's line stands on the same device pixels in every column. A separator `NSBox` draws its line half a
/// point off its frame, a pixel away from the header's on a Retina screen.
final class RailRule: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        bounds.fill()
    }
}
