import XCTest
@testable import LexiLens

final class ContextExplanationHotkeyTests: XCTestCase {
    func testNilFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize(nil), "e")
    }

    func testBlankFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("   "), "e")
    }

    func testUppercaseIsLowercased() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("E"), "e")
    }

    func testTakesFirstAsciiLetter() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("1a"), "a")
        XCTAssertEqual(ContextExplanationHotkey.normalize("xyz"), "x")
    }

    func testNonLetterFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("123"), "e")
    }
}
