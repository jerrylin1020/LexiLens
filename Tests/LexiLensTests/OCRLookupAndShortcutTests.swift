import XCTest
@testable import LexiLens

@MainActor
final class OCRLookupAndShortcutTests: XCTestCase {
    func testOCRShortcutDefaultsAndPersistence() {
        let suiteName = "OCRShortcutTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        XCTAssertEqual(store.ocrLookupShortcut, .controlOptionO)

        store.ocrLookupShortcut = .commandShiftTwo
        XCTAssertEqual(store.ocrLookupShortcut, .commandShiftTwo)

        // Re-instantiate from same defaults to verify persistence
        let reloadedStore = LexiLensStore(defaults: defaults)
        XCTAssertEqual(reloadedStore.ocrLookupShortcut, .commandShiftTwo)
    }

    func testAppShortcutCarbonModifiers() {
        let shortcut = AppShortcut.controlOptionO
        XCTAssertEqual(shortcut.characters, "o")
        XCTAssertTrue(shortcut.carbonModifiers > 0)
    }

    func testContextExplanationEnhancedPrompt() {
        let prompt = ContextExplanationService.buildPrompt(word: "serendipity", sentence: "Finding this cafe was pure serendipity.")
        XCTAssertTrue(prompt.contains("serendipity"))
        XCTAssertTrue(prompt.contains("Finding this cafe was pure serendipity."))
        XCTAssertTrue(prompt.contains("語境釋義"))
        XCTAssertTrue(prompt.contains("實用例句"))
    }
}
