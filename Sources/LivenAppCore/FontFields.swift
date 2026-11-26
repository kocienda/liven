// What the inspector's Font section reads and writes for a text shape, with no window: the families it offers under
// This Scene, Shared, Built In and On This Mac, a family's typefaces by style name, the face a chosen family writes,
// what a written `font` shows as, and what the size field and the case and align segments write. The file holds one
// PostScript name in `font`, as it always did; the section only shows what that name means.

import CoreText
import Foundation
import LivenKit

public enum FontFields {
    /// One family of faces found in one place.
    public struct Family {
        public let name: String
        public let place: FontCatalog.Place
        /// Its faces in the order the catalog found them.
        public let faces: [FontCatalog.Face]
    }

    /// Families under a heading.
    public struct Section {
        public let heading: String
        public let families: [Family]
    }

    /// The family pop-up's first item, which takes `font` away so the style's face stands.
    public static let styleFace = "Style's Face"

    /// The heading a place's families are listed under.
    public static func heading(_ place: FontCatalog.Place) -> String {
        switch place {
        case .scene: return Cast.internalPart
        case .library: return Cast.externalPart
        case .builtIn: return Cast.builtInPart
        case .mac: return "On This Mac"
        }
    }

    /// The built-in faces and the Mac's, listed once: they do not change while the app runs.
    private static let installed: [FontCatalog.Face] = FontCatalog().faces

    /// The families a scene may name, under This Scene, Shared, Built In and On This Mac, a place with none left out.
    /// A face the scene's folder or the library's carries is not listed again as built in or under the Mac.
    public static func sections(_ catalog: FontCatalog?) -> [Section] {
        let carried = catalog?.carried ?? []
        let have = Set(carried.map { $0.name.lowercased() })
        let all = carried + installed.filter { !have.contains($0.name.lowercased()) }
        return FontCatalog.Place.allCases.compactMap { place in
            var order: [String] = []
            var faces: [String: [FontCatalog.Face]] = [:]
            for face in all where face.place == place {
                let key = face.family.lowercased()
                if faces[key] == nil { order.append(key) }
                faces[key, default: []].append(face)
            }
            let families = order.map { Family(name: faces[$0]![0].family, place: place, faces: faces[$0]!) }
            return families.isEmpty ? nil : Section(heading: heading(place), families: families)
        }
    }

    /// The face choosing a family writes: its regular, or its first where it has none, which is the face
    /// `FontCatalog.face(named:)` gives for the family's name.
    public static func face(of family: Family) -> FontCatalog.Face {
        family.faces.first { $0.style == "Regular" } ?? family.faces[0]
    }

    /// A family's faces as the typeface pop-up lists them: lightest first, upright before slanted, then by style
    /// name.
    public static func typefaces(of family: Family) -> [FontCatalog.Face] {
        func traits(_ face: FontCatalog.Face) -> (Double, Double) {
            let t = CTFontCopyTraits(face.font(12) as CTFont) as? [CFString: Any] ?? [:]
            return ((t[kCTFontWeightTrait] as? NSNumber)?.doubleValue ?? 0, abs((t[kCTFontSlantTrait] as? NSNumber)?.doubleValue ?? 0))
        }
        let keyed = family.faces.map { ($0, traits($0)) }
        return keyed.sorted { a, b in
            if a.1.0 != b.1.0 { return a.1.0 < b.1.0 }
            if (a.1.1 > 0) != (b.1.1 > 0) { return a.1.1 == 0 }
            return a.0.style.localizedStandardCompare(b.0.style) == .orderedAscending
        }.map(\.0)
    }

    /// What a written `font` shows as in the section.
    public struct Shown {
        /// The family it names, as the sections list it; nil for the style's face, or a name the sections hold no
        /// family for.
        public let family: Family?
        /// The name as the file writes it; nil where the file writes none and the style's face stands.
        public let written: String?
        /// Whether the name is one the catalog cannot place: a face this Mac and the scene's folders lack. It is
        /// shown as written, with a caution mark.
        public let unplaced: Bool
        /// The typeface pop-up's faces: the family's, or none.
        public let typefaces: [FontCatalog.Face]
        /// The face of those the name is; nil where none is.
        public let typeface: Int?
    }

    /// What `font` shows as: the family and the face it names, found as the engine finds them. A name the catalog
    /// cannot place shows as written, with an empty typeface list.
    public static func shown(_ font: Any?, in sections: [Section], catalog: FontCatalog?) -> Shown {
        guard let name = (font as? String)?.trimmingCharacters(in: .whitespaces), !name.isEmpty else {
            return Shown(family: nil, written: nil, unplaced: false, typefaces: [], typeface: nil)
        }
        guard let face = (catalog ?? FontCatalog()).face(named: name) else {
            return Shown(family: nil, written: name, unplaced: true, typefaces: [], typeface: nil)
        }
        let family = sections.lazy.flatMap(\.families).first {
            $0.place == face.place && $0.name.caseInsensitiveCompare(face.family) == .orderedSame
        }
        guard let family else { return Shown(family: nil, written: name, unplaced: false, typefaces: [], typeface: nil) }
        let faces = typefaces(of: family)
        return Shown(family: family, written: name, unplaced: false, typefaces: faces,
                     typeface: faces.firstIndex { $0.name.caseInsensitiveCompare(face.name) == .orderedSame })
    }

    /// What a press writes: nothing, the key taken away, or a word.
    public enum Write: Equatable {
        case nothing, remove, word(String)
    }

    /// The case segments, as the file writes them and as they read.
    public static let cases = ["upper", "lower", "title"]
    public static let caseLabels = ["AA", "aa", "Aa"]

    /// The case segment lit for what the file writes; -1 for none.
    public static func caseSegment(_ written: Any?) -> Int {
        (written as? String).flatMap { cases.firstIndex(of: $0) } ?? -1
    }

    /// What a press on a case segment writes: its word, or, pressed while it is lit, the key taken away.
    public static func casePressed(_ segment: Int, now written: Any?) -> Write {
        guard cases.indices.contains(segment) else { return .nothing }
        return caseSegment(written) == segment ? .remove : .word(cases[segment])
    }

    /// The align segments, left to right as they read.
    public static let aligns = ["left", "center", "right"]

    /// The align segment lit: the file's word, else the engine's `center`.
    public static func alignSegment(_ written: Any?) -> Int {
        aligns.firstIndex(of: (written as? String) ?? "center") ?? 1
    }

    /// What a press on an align segment writes: nothing where it is the one lit, else its word.
    public static func alignPressed(_ segment: Int, now written: Any?) -> Write {
        guard aligns.indices.contains(segment), alignSegment(written) != segment else { return .nothing }
        return .word(aligns[segment])
    }

    /// The size field: the text's size is its box's height, since its letters are as tall as the box. Nil while it
    /// is in motion, or held where the panes write nothing.
    public static func size(of shape: SceneFile.Address, in layout: SceneLayout, file: SceneFile) -> Double? {
        switch Measuring.reading(of: shape, in: layout, file: file)?.size {
        case .pair(_, let h)?, .one(_, let h)?: return h
        default: return nil
        }
    }

    /// A size typed: the box's height set as Arrange's Size sets it. A size written as one number is a width whose
    /// height the letters give, so that width is scaled to reach the height asked for.
    public static func setSize(_ value: Double, of shape: SceneFile.Address, in layout: SceneLayout) -> Edit {
        Edit(Measuring.Measure.height.name, needs: [shape]) { file in
            if let why = Measuring.held(shape, in: layout) { throw Placing.Refusal(message: why) }
            switch Measuring.reading(of: shape, in: layout, file: file)?.size {
            case .pair?:
                try Measuring.set(.height, to: value, of: shape, in: layout).make(&file)
            case .one(let w, let h)? where h > 0:
                try Measuring.set(.width, to: w * value / h, of: shape, in: layout).make(&file)
            default:
                return
            }
        }
    }
}
