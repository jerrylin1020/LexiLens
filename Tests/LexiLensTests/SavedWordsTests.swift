import Foundation
import XCTest
@testable import LexiLens

@MainActor
final class SavedWordsTests: XCTestCase {
    func testSavedWordTagsFilterAndExportCSV() {
        let suiteName = "SavedWordsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        let saved = store.savedEntries[0]

        store.updateSavedTag(for: saved.id, tag: "Finance")
        store.updateSavedReviewState(for: saved.id, state: .review)

        XCTAssertEqual(store.savedMetadata(for: saved.id).tag, "Finance")
        XCTAssertEqual(store.savedMetadata(for: saved.id).reviewState, .review)
        XCTAssertEqual(store.savedWordTags, ["Finance"])
        XCTAssertEqual(store.filteredSavedEntries(searchText: saved.query, tag: "Finance").map(\.id), [saved.id])
        XCTAssertTrue(store.filteredSavedEntries(searchText: "missing-query", tag: "Finance").isEmpty)

        let csv = String(decoding: store.savedWordsCSVData(), as: UTF8.self)
        XCTAssertTrue(csv.contains("word,translation,definition,phonetic,source,tag,review_state,saved_at"))
        XCTAssertTrue(csv.contains(saved.query))
        XCTAssertTrue(csv.contains("Finance"))
        XCTAssertTrue(csv.contains("review"))
    }
}
