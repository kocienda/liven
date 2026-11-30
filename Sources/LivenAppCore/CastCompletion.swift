// `@` in the prompt: the cast's names, offered as the user types, each under its part with its kind and its note and
// a picture of it as the Cast panel draws it, and a known name drawn as a chip. The cast is read from its folders as
// the entry asks, so a member added or renamed meanwhile is offered as it stands; what a sent prompt makes of each
// `@name` is `CastList.named(in:)`.
import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The `@` provider over a scene's cast, Shared's and the cast members Liven carries.
public final class CastCompletion: UnderlingCompletionProvider {
    /// The scene whose folder is This Scene; nil for a window with no scene, which offers Shared alone.
    public let scene: URL?
    public let library: Library?
    /// The style a cast member's picture is drawn in, and where styles are looked up, as the Cast panel draws them.
    public let style: String?
    public let styles: URL?

    public init(scene: URL?, library: Library?, style: String? = nil, styles: URL? = nil) {
        self.scene = scene
        self.library = library
        self.style = style
        self.styles = styles
    }

    public var trigger: Character { "@" }
    public var sections: [String] { [CastList.Entry.Part.scene.title, CastList.Entry.Part.shared.title, CastList.Entry.Part.builtIn.title] }

    /// The cast as it stands now, each name once: This Scene's member where both parts have one.
    func entries() -> [CastList.Entry] {
        var seen = Set<String>()
        return CastList.read(scene: scene, library: library).entries.filter { seen.insert($0.name).inserted }
    }

    /// One item a member, under its part, with its kind and its note.
    public func items() -> [UnderlingCompletionItem] {
        entries().map { UnderlingCompletionItem(name: $0.name, detail: Self.detail($0), section: $0.part.title) }
    }

    static func detail(_ entry: CastList.Entry) -> String {
        entry.note.map { "\(entry.kind.word) · \($0)" } ?? entry.kind.word
    }

    public func knows(_ name: String) -> Bool { entries().contains { $0.name == name } }

    /// A member's name is its file's, so a letter of any case, a digit, a hyphen, an underscore or a dot may stand in
    /// it; a space may not, since the word ends there.
    public func isNameCharacter(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x2E
    }

    /// One frame: the member's picture as the Cast panel draws it, fitted whole into the square.
    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let entry = entries().first(where: { $0.name == item.name }), let file = entry.file else { return [] }
        let picture: CGImage?
        switch entry.kind {
        case .castMember: picture = LibraryPictures.castMember(file, style: style, styles: styles)
        case .picture: picture = LibraryPictures.picture(file)
        case .font: picture = LibraryPictures.font(file)
        }
        guard let picture, let square = Self.square(picture, pixels: Int((side * scale).rounded())) else { return [] }
        return [square]
    }

    /// `image` drawn whole at the middle of a clear square of `pixels` a side, as large as fits.
    static func square(_ image: CGImage, pixels: Int) -> CGImage? {
        guard pixels > 0, image.width > 0, image.height > 0,
              let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let scale = min(Double(pixels) / Double(image.width), Double(pixels) / Double(image.height))
        let w = Double(image.width) * scale, h = Double(image.height) * scale
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (Double(pixels) - w) / 2, y: (Double(pixels) - h) / 2, width: w, height: h))
        return context.makeImage()
    }
}
