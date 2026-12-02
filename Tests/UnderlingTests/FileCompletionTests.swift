import AppKit
@testable import Underling
import XCTest

/// `@` and a file: the index over a host's folders, what it leaves out, the ranking, the listings and the provider.
final class FileCompletionTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("file-completion-\(UUID().uuidString)")
        let files = ["props/lamp.toml", "props/lamp-post.toml", "notes/lamplighter.md", "lamp.png", "deep/a/b/c/clamp.txt",
                     ".env", ".env.local", "key.pem", ".ssh/id_rsa", ".aws/credentials", "build/out.txt", ".git/HEAD",
                     "x.log", "keep.log", "notes/draft.md", "draft.md"]
        for file in files { try write(file, "x") }
        try write(".gitignore", "build/\n*.log\n!keep.log\n")
        try write("notes/.gitignore", "/draft.md\n")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(_ path: String, _ text: String, in base: URL? = nil) throws {
        let url = (base ?? folder).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private var root: UnderlingFileRoot { UnderlingFileRoot(url: folder, label: "scene") }

    func testTheIndexLeavesOutSecretsGitAndWhatIsIgnored() {
        let paths = Set(UnderlingFileIndex.walk([root]).map(\.relative))
        for secret in [".env", ".env.local", "key.pem", ".ssh", ".ssh/id_rsa", ".aws/credentials"] {
            XCTAssertFalse(paths.contains(secret), secret)
        }
        XCTAssertFalse(paths.contains { $0.hasPrefix(".git/") || $0 == ".git" })
        XCTAssertFalse(paths.contains { $0.hasPrefix("build") })
        XCTAssertFalse(paths.contains("x.log"))
        XCTAssertFalse(paths.contains("notes/draft.md"))
        XCTAssertTrue(paths.contains("keep.log"))
        XCTAssertTrue(paths.contains("draft.md"))
        XCTAssertTrue(paths.contains("deep/a/b/c/clamp.txt"))
        XCTAssertTrue(paths.contains("props"))
    }

    func testIgnoreLinesAsGitReadsThem() {
        let ignore = UnderlingIgnore("# a comment\n\nlogs/\n/top.txt\ndocs/*.md\n**/cache\na/**/b\n*.o\n!keep.o\nf?le\n[ab]c\n")
        XCTAssertEqual(ignore.ignores("logs", isFolder: true), true)
        XCTAssertNil(ignore.ignores("logs", isFolder: false))
        XCTAssertEqual(ignore.ignores("top.txt", isFolder: false), true)
        XCTAssertNil(ignore.ignores("x/top.txt", isFolder: false))
        XCTAssertEqual(ignore.ignores("docs/a.md", isFolder: false), true)
        XCTAssertNil(ignore.ignores("docs/x/a.md", isFolder: false))
        XCTAssertEqual(ignore.ignores("x/y/cache", isFolder: true), true)
        XCTAssertEqual(ignore.ignores("cache", isFolder: true), true)
        XCTAssertEqual(ignore.ignores("a/b", isFolder: true), true)
        XCTAssertEqual(ignore.ignores("a/x/y/b", isFolder: true), true)
        XCTAssertEqual(ignore.ignores("deep/m.o", isFolder: false), true)
        XCTAssertEqual(ignore.ignores("keep.o", isFolder: false), false)
        XCTAssertEqual(ignore.ignores("file", isFolder: false), true)
        XCTAssertEqual(ignore.ignores("bc", isFolder: false), true)
        XCTAssertNil(ignore.ignores("cc", isFolder: false))
    }

    func testRankingANameQuery() {
        let entries = UnderlingFileIndex.walk([root])
        let ranked = UnderlingFileRanking.rank(entries, roots: [root], query: "lamp")
        XCTAssertLessThanOrEqual(ranked.count, UnderlingFileRanking.rows)
        let order = ranked.map(\.entry.relative)
        XCTAssertEqual(order.first, "lamp.png")
        let clamp = try? XCTUnwrap(order.firstIndex(of: "deep/a/b/c/clamp.txt"))
        for name in ["lamp.png", "props/lamp.toml", "props/lamp-post.toml", "notes/lamplighter.md"] {
            let at = order.firstIndex(of: name)
            XCTAssertNotNil(at, name)
            if let at, let clamp { XCTAssertLessThan(at, clamp, name) }
        }
        // Ties are broken by the shorter path.
        XCTAssertLessThan(order.firstIndex(of: "props/lamp.toml")!, order.firstIndex(of: "props/lamp-post.toml")!)
        let post = ranked.first { $0.entry.relative == "props/lamp-post.toml" }
        XCTAssertEqual(post?.nameMarks, [NSRange(location: 0, length: 4)])
        let pst = UnderlingFileRanking.rank(entries, roots: [root], query: "pst")
        let match = pst.first { $0.entry.relative == "props/lamp-post.toml" }
        XCTAssertEqual(match?.nameMarks, [NSRange(location: 5, length: 1), NSRange(location: 7, length: 2)])
    }

    func testEveryNameMatchRanksAboveAPathMatch() {
        let entries = UnderlingFileIndex.walk([root])
        let ranked = UnderlingFileRanking.rank(entries, roots: [root], query: "deep")
        XCTAssertEqual(ranked.first?.entry.relative, "deep")
        XCTAssertFalse(ranked.first?.nameMarks.isEmpty ?? true)
        let below = ranked.dropFirst()
        XCTAssertFalse(below.isEmpty)
        XCTAssertTrue(below.allSatisfy { $0.nameMarks.isEmpty && !$0.pathMarks.isEmpty })
    }

    func testAQueryWithASlashIsMatchedAgainstThePath() {
        let entries = UnderlingFileIndex.walk([root])
        let ranked = UnderlingFileRanking.rank(entries, roots: [root], query: "props/lp")
        XCTAssertEqual(Set(ranked.map(\.entry.relative)), ["props/lamp.toml", "props/lamp-post.toml"])
        XCTAssertTrue(ranked.allSatisfy { $0.nameMarks.isEmpty && !$0.pathMarks.isEmpty })
    }

    func testTrailingPunctuationIsTheSentences() {
        XCTAssertEqual(UnderlingFileRanking.query("lamp."), "lamp")
        XCTAssertEqual(UnderlingFileRanking.query("lamp),"), "lamp")
        let provider = UnderlingFileCompletion(roots: [root])
        let text = "see @lamp."
        let token = provider.token(in: text, caret: (text as NSString).length)
        XCTAssertEqual(token?.query, "lamp")
        XCTAssertEqual(token?.range, NSRange(location: 4, length: 5))
        // No token where `@` follows a word, or inside a link.
        XCTAssertNil(provider.token(in: "me@lamp", caret: 7))
        let link = UnderlingLinks.text(for: folder.appendingPathComponent("lamp.png"))
        XCTAssertNil(provider.token(in: link, caret: (link as NSString).length))
    }

    func testAnEmptyQueryListsEachRootsTopLevelFoldersFirst() throws {
        let second = folder.appendingPathComponent("deep")
        let roots = [root, UnderlingFileRoot(url: second, label: "library")]
        let entries = UnderlingFileIndex.walk(roots)
        let ranked = UnderlingFileRanking.rank(entries, roots: roots, query: "")
        let top = ranked.map(\.entry.relative)
        XCTAssertTrue(top.allSatisfy { !$0.contains("/") })
        XCTAssertEqual(top.prefix(3), ["deep", "notes", "props"])
        XCTAssertFalse(top.contains { $0.hasPrefix(".") })
    }

    func testAListingOfAFolder() throws {
        let props = UnderlingFileListing.list(folder.path + "/props/la")
        XCTAssertEqual(Set(props.children.map { $0.url.lastPathComponent }), ["lamp.toml", "lamp-post.toml"])
        XCTAssertEqual(props.folder, folder.path + "/props/")
        let hidden = UnderlingFileListing.list(folder.path + "/.e")
        XCTAssertTrue(hidden.children.allSatisfy { !UnderlingFileIndex.isSecret(name: $0.url.lastPathComponent, relative: $0.url.path) })
        XCTAssertFalse(hidden.children.contains { $0.url.lastPathComponent.hasPrefix(".env") })
        let home = UnderlingFileListing.list("~/")
        XCTAssertFalse(home.children.isEmpty)
        XCTAssertTrue(home.children.allSatisfy { !$0.url.lastPathComponent.hasPrefix(".") })
        XCTAssertTrue(UnderlingFileListing.list("/no/such/folder/x").children.isEmpty)
    }

    private func walked(_ provider: UnderlingFileCompletion) {
        let landed = expectation(description: "walk")
        provider.onChange = { landed.fulfill() }
        provider.index.refresh()
        wait(for: [landed], timeout: 10)
        provider.onChange = nil
    }

    func testTabGoesIntoAFolderAndReturnLinksAFile() throws {
        let provider = UnderlingFileCompletion(roots: [root])
        walked(provider)
        let text = "see @pro"
        let items = try XCTUnwrap(provider.ranked(for: "pro"))
        let props = try XCTUnwrap(items.first { $0.name == "props" })
        let into = try XCTUnwrap(provider.acceptance(of: props, replacing: NSRange(location: 4, length: 4), in: text,
                                                     descending: true))
        XCTAssertTrue(into.keepsOpen)
        XCTAssertEqual(into.edit.replacement, "@props/")
        XCTAssertEqual(into.edit.caret, 11)
        let files = try XCTUnwrap(provider.ranked(for: "props/lamp.toml"))
        let lamp = try XCTUnwrap(files.first { $0.name == "props/lamp.toml" })
        let linked = try XCTUnwrap(provider.acceptance(of: lamp, replacing: NSRange(location: 4, length: 16),
                                                       in: "see @props/lamp.toml", descending: false))
        XCTAssertFalse(linked.keepsOpen)
        let path = folder.appendingPathComponent("props/lamp.toml")
        XCTAssertEqual(linked.edit.replacement, UnderlingLinks.text(for: path) + " ")
        // Tab on a file links it as Return does.
        let tabbed = try XCTUnwrap(provider.acceptance(of: lamp, replacing: NSRange(location: 4, length: 16),
                                                       in: "see @props/lamp.toml", descending: true))
        XCTAssertEqual(tabbed.edit, linked.edit)
    }

    func testAFolderWithWhitespaceIsLinkedOnTab() throws {
        try write("my notes/a.md", "x")
        let provider = UnderlingFileCompletion(roots: [root])
        walked(provider)
        let items = try XCTUnwrap(provider.ranked(for: "my"))
        let notes = try XCTUnwrap(items.first { $0.name == "my notes" })
        let accepted = try XCTUnwrap(provider.acceptance(of: notes, replacing: NSRange(location: 0, length: 3), in: "@my",
                                                         descending: true))
        XCTAssertFalse(accepted.keepsOpen)
        XCTAssertEqual(accepted.edit.replacement, UnderlingLinks.text(for: folder.appendingPathComponent("my notes")) + " ")
    }

    func testTwoRootsThatShareAFolderIndexItOnce() {
        let roots = [root, UnderlingFileRoot(url: folder.appendingPathComponent("props"), label: "props")]
        let entries = UnderlingFileIndex.walk(roots)
        XCTAssertEqual(entries.filter { $0.name == "lamp.toml" }.count, 1)
        XCTAssertTrue(entries.allSatisfy { $0.root == 0 })
    }

    func testTwoRootsWithTheSamePathAreToldApart() throws {
        let library = FileManager.default.temporaryDirectory.appendingPathComponent("file-library-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: library) }
        try write("props/lamp.toml", "y", in: library)
        let provider = UnderlingFileCompletion(roots: [root, UnderlingFileRoot(url: library, label: "Library")])
        walked(provider)
        let items = try XCTUnwrap(provider.ranked(for: "lamp.toml")).filter { $0.name == "props/lamp.toml" }
        XCTAssertEqual(Set(items.map(\.detail)), ["scene/props", "Library/props"])
        for item in items {
            let accepted = try XCTUnwrap(provider.acceptance(of: item, replacing: NSRange(location: 0, length: 10),
                                                             in: "@lamp.toml", descending: false))
            let base = item.detail.hasPrefix("Library") ? library : folder!
            XCTAssertEqual(accepted.edit.replacement, UnderlingLinks.text(for: base.appendingPathComponent("props/lamp.toml")) + " ")
        }
    }

    func testBeforeAnyWalkAnEmptyQueryListsTheTopLevelReadDirectly() throws {
        let provider = UnderlingFileCompletion(roots: [root])
        XCTAssertFalse(provider.index.hasWalked)
        let items = try XCTUnwrap(provider.ranked(for: ""))
        XCTAssertEqual(items.prefix(3).map(\.name), ["deep", "notes", "props"])
        // The root's own `.gitignore` applies, and a secret is never listed.
        XCTAssertFalse(items.contains { $0.name == "build" || $0.name == "x.log" || $0.name.hasPrefix(".") })
        XCTAssertEqual(try XCTUnwrap(provider.ranked(for: "lamp")), [])
    }

    func testMarksLandInTheRowsNameAndFolder() throws {
        let provider = UnderlingFileCompletion(roots: [root])
        walked(provider)
        let items = try XCTUnwrap(provider.ranked(for: "props/lp"))
        let lamp = try XCTUnwrap(items.first { $0.name == "props/lamp.toml" })
        XCTAssertEqual(lamp.title, "lamp.toml")
        XCTAssertEqual(lamp.detail, "scene/props")
        // "props/" is matched in the folder, "l" and "p" in the name.
        XCTAssertEqual(lamp.detailMarks, [NSRange(location: 6, length: 5)])
        XCTAssertEqual(lamp.marks, [NSRange(location: 0, length: 1), NSRange(location: 3, length: 1)])
    }

    func testThePreviewIsTheFilesIcon() throws {
        let provider = UnderlingFileCompletion(roots: [root])
        let items = try XCTUnwrap(provider.ranked(for: ""))
        let frames = provider.previewFrames(for: items[0], side: 16, scale: 2)
        XCTAssertEqual(frames.count, 1)
    }
}
