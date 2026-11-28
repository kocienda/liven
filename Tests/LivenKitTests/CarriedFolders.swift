import XCTest
@testable import LivenKit

extension XCTestCase {
    /// Skips a test about one manner's own rules where its carried folder is gone, as it is when
    /// `StyleFolder.rootVariable` names a copy of the carried styles with that folder taken out.
    func requireCarried(_ names: String...) throws {
        for name in names {
            try XCTSkipUnless(StyleFolder.carried.contains { $0.name == name }, "the carried `\(name)` folder is gone")
        }
    }
}
