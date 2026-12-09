import XCTest
@testable import LivenKit

/// Two loads of one movie give the same movie: the same sources in the same order, the same notes, the same length,
/// and at every `every`th frame the same layout and the same picture.
func assertSame(_ one: Scene, _ other: Scene, _ name: String, every: Int = 12, file: StaticString = #filePath, line: UInt = #line) throws {
    XCTAssertEqual(one.env.sources, other.env.sources, "\(name): sources", file: file, line: line)
    XCTAssertEqual(one.rigNotes, other.rigNotes, "\(name): rig notes", file: file, line: line)
    XCTAssertEqual(one.namingNotes, other.namingNotes, "\(name): naming notes", file: file, line: line)
    XCTAssertEqual(one.stagingNotes, other.stagingNotes, "\(name): staging notes", file: file, line: line)
    XCTAssertEqual(one.frames, other.frames, "\(name): frames", file: file, line: line)
    let fps = one.env.fps
    for f in stride(from: 0, to: one.frames, by: every) {
        let t = Double(f) / fps
        let a = one.layout(at: t), b = other.layout(at: t)
        XCTAssertEqual(a.items.count, b.items.count, "\(name): frame \(f)", file: file, line: line)
        for (x, y) in zip(a.items, b.items) {
            XCTAssertEqual(x.address, y.address, "\(name): frame \(f)", file: file, line: line)
            XCTAssertEqual(x.outline, y.outline, "\(name): frame \(f)", file: file, line: line)
            XCTAssertEqual(x.drawn, y.drawn, "\(name): frame \(f)", file: file, line: line)
        }
        let ia = try XCTUnwrap(one.image(at: t, panels: []).dataProvider?.data) as Data
        let ib = try XCTUnwrap(other.image(at: t, panels: []).dataProvider?.data) as Data
        XCTAssertEqual(ia, ib, "\(name): frame \(f)", file: file, line: line)
    }
}
