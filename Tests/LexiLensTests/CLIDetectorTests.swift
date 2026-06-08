import XCTest
@testable import LexiLens

final class CLIDetectorTests: XCTestCase {
    func testFindsBinaryInCommonLocation() {
        let detector = CLIDetector(
            searchDirectories: ["/opt/homebrew/bin", "/usr/local/bin"],
            fileExists: { $0 == "/opt/homebrew/bin/claude" }
        )
        XCTAssertEqual(detector.locate(.claudeCode), "/opt/homebrew/bin/claude")
    }

    func testReturnsNilWhenAbsent() {
        let detector = CLIDetector(
            searchDirectories: ["/usr/local/bin"],
            fileExists: { _ in false }
        )
        XCTAssertNil(detector.locate(.gemini))
    }

    func testAvailableKindsReflectsPresentBinaries() {
        let detector = CLIDetector(
            searchDirectories: ["/opt/homebrew/bin"],
            fileExists: { $0 == "/opt/homebrew/bin/codex" }
        )
        XCTAssertEqual(detector.availableKinds(), [.codex])
    }
}
