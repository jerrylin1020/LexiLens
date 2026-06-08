import XCTest
@testable import LexiLens

final class CLIOutputCleanerTests: XCTestCase {
    func testStripsANSIEscapeCodes() {
        let raw = "\u{1B}[1m\u{1B}[32mmoat 在這裡是護城河\u{1B}[0m"
        XCTAssertEqual(CLIOutputCleaner.clean(raw), "moat 在這裡是護城河")
    }

    func testTrimsSurroundingWhitespaceAndBlankLines() {
        let raw = "\n\n  這裡指的是長期競爭優勢。  \n\n"
        XCTAssertEqual(CLIOutputCleaner.clean(raw), "這裡指的是長期競爭優勢。")
    }

    func testCollapsesEmptyToEmpty() {
        XCTAssertEqual(CLIOutputCleaner.clean("\u{1B}[0m\n  \n"), "")
    }
}
