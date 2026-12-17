import Foundation
@testable import LivenKit
import XCTest

/// A load asked from a dispatch worker, whose stack is half a megabyte, runs on a stack of `Cores.stackSize`: the
/// Cast panel draws its members on such a queue, and a member whose parts nest dozens deep (the skull's muscles
/// hang in one chain) read its poses up through every one and ran the worker's stack out.
final class DeepLoadTests: XCTestCase {
    /// A member of `depth` parts, each in the one before, with a disc in the last.
    private func chain(_ depth: Int) throws -> URL {
        var text = "about = \"a chain of parts\"\n\n[group.p0]\njoint = [0, 0]\n\n"
        for k in 1..<depth { text += "[group.p\(k)]\nin = \"p\(k - 1)\"\njoint = [1, 0]\n\n" }
        text += "[[shape]]\nkind = \"disc\"\nin = \"p\(depth - 1)\"\nat = [0, 0]\nsize = 40\ncolor = \"teal\"\n"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("deep-load-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("chain.toml")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testCastMemberOfDeepPartsLoadsOnADispatchQueue() throws {
        let url = try chain(120)
        var result: Result<Scene, Error>?
        let done = DispatchSemaphore(value: 0)
        DispatchQueue(label: "deep-load", qos: .utility).async {
            XCTAssertLessThan(pthread_get_stacksize_np(pthread_self()), Cores.stackSize)
            result = Result { try loadDrawing(castMember: url) }
            done.signal()
        }
        done.wait()
        let scene = try XCTUnwrap(result).get()
        XCTAssertNotNil(try scene.surface(at: 0))
    }

    func testDeepTakesThisThreadsSwitchesAcross() throws {
        var seen: (workers: Int, keeping: Bool)?
        let done = DispatchSemaphore(value: 0)
        DispatchQueue(label: "deep-switches").async {
            Cores.splitting(workers: 3) {
                FrameKeeping.withheld {
                    seen = try? Cores.deep { (Cores.workers, FrameKeeping.isOn) }
                }
            }
            done.signal()
        }
        done.wait()
        XCTAssertEqual(seen?.workers, 3)
        XCTAssertEqual(seen?.keeping, false)
    }
}
