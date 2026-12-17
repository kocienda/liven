import Foundation

/// What the user is shown at their raw look of a cage-grid aim, the first stop of a step that generates a first form:
/// for every declared view, the traced contours laid on its still where `views.spec` places them, every curve and not
/// only the edges the check holds, the curves set aside drawn in red; the curves set aside with their reasons; how many
/// of the cage's coordinates read no contour, that is, were typed by eye; and what the check cannot hold. None of it
/// waits on the check passing: the user looks before any mending loop.
extension CageGridMethod {
    /// A declared view's overlay, beside its still.
    public func overlay(_ view: String) -> String { "\(stills)/\(view)-traced.png" }

    /// Where each view's contour origin and unit fall on its still, from `views.spec`'s `view` lines.
    func placings() -> [String: (origin: (x: Double, y: Double), unit: (x: Double, y: Double))] {
        let spec = (try? String(contentsOfFile: viewsSpec, encoding: .utf8)) ?? ""
        var out: [String: (origin: (x: Double, y: Double), unit: (x: Double, y: Double))] = [:]
        for raw in spec.components(separatedBy: "\n") {
            let words = raw.split(separator: " ").map(String.init)
            let numbers = words.dropFirst(2).compactMap(Double.init)
            guard words.first == "view", words.count == 6, numbers.count == 4 else { continue }
            out[words[1]] = ((numbers[0], numbers[1]), (numbers[2], numbers[3]))
        }
        return out
    }

    /// The curves `contours.spec` sets aside, `<view>/<curve>` to the reason written.
    public func setAside() -> [(view: String, curve: String, why: String)] {
        let spec = (try? String(contentsOfFile: contoursSpec, encoding: .utf8)) ?? ""
        return spec.components(separatedBy: "\n").compactMap { raw in
            let words = raw.trimmingCharacters(in: .whitespaces).split(separator: " ").map(String.init)
            guard words.first == "unused", words.count >= 4 else { return nil }
            return (words[1], words[2], words[3...].joined(separator: " "))
        }
    }

    /// Draws each declared view's overlay from its still and its contour file, and says what it could not draw.
    @discardableResult
    public func drawOverlays() -> [String] {
        let placings = placings()
        let aside = Set(setAside().map { "\($0.view)/\($0.curve)" })
        var notes: [String] = []
        for view in subject.views {
            guard let placing = placings[view] else {
                notes.append("\(view): \(viewsSpec) has no `view \(view) …` line, so its contours cannot be laid on its still")
                continue
            }
            guard let picture = Picture(path: still(view)) else {
                notes.append("\(view): no still \(still(view))")
                continue
            }
            let path = "\(contours)/\(view).txt"
            guard let text = try? String(contentsOfFile: path, encoding: .utf8), let file = try? ContourFile(text: text, file: path) else {
                notes.append("\(view): no contour file \(path)")
                continue
            }
            var read: [(x: Double, y: Double)] = [], unused: [(x: Double, y: Double)] = []
            for curve in file.curves {
                let placed = curve.points.map { (x: placing.origin.x + $0.x * placing.unit.x, y: placing.origin.y + $0.y * placing.unit.y) }
                if aside.contains("\(view)/\(curve.name)") { unused += placed } else { read += placed }
            }
            picture.write(marking: [(read, (255, 235, 0)), (unused, (230, 40, 40))], to: overlay(view))
        }
        return notes
    }

    /// The cage's coordinates, and how many of them read no contour list, directly or through the member's `let` and
    /// `fn` lines; of those, how many are plain numbers.
    public func typedByEye() -> (coordinates: Int, byEye: Int, numbers: Int) {
        let contourSpec = (try? String(contentsOfFile: contoursSpec, encoding: .utf8)) ?? ""
        let lists = contourSpec.components(separatedBy: "\n").compactMap { raw -> String? in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("unused ") else { return nil }
            return try? ListSpec(line: line, place: contoursSpec).name
        }
        var definitions: [(name: String, body: String)] = []
        let memberText = (try? String(contentsOfFile: member, encoding: .utf8)) ?? ""
        for raw in memberText.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            for head in ["let ", "fn "] where line.hasPrefix(head) {
                let rest = line.dropFirst(head.count)
                let name = rest.prefix { $0.isLetter || $0.isNumber || $0 == "_" }
                if !name.isEmpty { definitions.append((String(name), String(rest.dropFirst(name.count)))) }
            }
        }
        var reading = Set(lists)
        var grew = true
        while grew {
            grew = false
            for definition in definitions where !reading.contains(definition.name) {
                if reading.contains(where: { ContourCheck.names($0, in: definition.body) }) {
                    reading.insert(definition.name)
                    grew = true
                }
            }
        }
        var coordinates = 0, byEye = 0, numbers = 0
        let cage = (try? String(contentsOfFile: cageSpec, encoding: .utf8)) ?? ""
        for raw in cage.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("row ") else { continue }
            for point in line.dropFirst(4).split(separator: "|") {
                for coordinate in point.split(separator: ";").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                    coordinates += 1
                    if reading.contains(where: { ContourCheck.names($0, in: coordinate) }) { continue }
                    byEye += 1
                    if Double(coordinate) != nil { numbers += 1 }
                }
            }
        }
        return (coordinates, byEye, numbers)
    }

    public func rawShowing() -> [String] {
        var out: [String] = []
        let drawn = subject.views.filter { FileManager.default.fileExists(atPath: overlay($0)) }
        if !drawn.isEmpty {
            out.append("the traced contours on each still, where \(viewsSpec) places them, the curves set aside in red: " + drawn.map(overlay).joined(separator: ", "))
        }
        for view in subject.views where !drawn.contains(view) {
            out.append("\(view): no overlay \(overlay(view)); `just parts sheet \(subject.name)` draws it, given a `view \(view) …` line in \(viewsSpec)")
        }
        let aside = setAside()
        out.append(aside.isEmpty ? "curves set aside: none" : "curves set aside: " + aside.map { "\($0.view) \($0.curve) (\($0.why))" }.joined(separator: "; "))
        let typed = typedByEye()
        out.append("coordinates typed by eye: \(typed.byEye) of the cage's \(typed.coordinates) read no contour list, \(typed.numbers) of them plain numbers")
        out.append("what the check cannot hold: " + cannotCheck.joined(separator: "; "))
        return out
    }
}
