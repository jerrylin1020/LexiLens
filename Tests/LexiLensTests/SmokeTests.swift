import XCTest
@testable import LexiLens

final class SmokeTests: XCTestCase {
    func testTargetCompilesAndImports() {
        XCTAssertEqual(2 + 2, 4)
    }
}
