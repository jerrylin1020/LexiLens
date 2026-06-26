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

    func testSM2SpacedRepetitionAlgorithm() {
        let suiteName = "SavedWordsTests-SM2-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        let saved = store.savedEntries[0]

        // 1. Initial State Check: Fresh items are due for review immediately
        XCTAssertTrue(store.isDueForReview(for: saved.id), "Fresh item should be due for review")
        let initialMeta = store.savedMetadata(for: saved.id)
        XCTAssertEqual(initialMeta.repetitions, 0)
        XCTAssertEqual(initialMeta.interval, 0)
        XCTAssertEqual(initialMeta.easeFactor, 2.5)
        XCTAssertEqual(initialMeta.nextReviewDate, Date.distantPast)

        // 2. Grade Again (quality = 1): Should reset repetitions to 0, interval to 1, reviewState to .review
        store.recordSM2Review(for: saved.id, quality: 1)
        let metaAgain = store.savedMetadata(for: saved.id)
        XCTAssertEqual(metaAgain.repetitions, 0)
        XCTAssertEqual(metaAgain.interval, 1)
        XCTAssertEqual(metaAgain.reviewState, .review)
        
        let calendar = Calendar.current
        let expectedDate = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        XCTAssertEqual(calendar.startOfDay(for: metaAgain.nextReviewDate), calendar.startOfDay(for: expectedDate))
        XCTAssertFalse(store.isDueForReview(for: saved.id), "Scheduled for tomorrow, should not be due today")

        // 3. Grade Easy (quality = 5): Repetitions = 1, interval = 1, reviewState = .familiar
        store.recordSM2Review(for: saved.id, quality: 5)
        let metaEasy1 = store.savedMetadata(for: saved.id)
        XCTAssertEqual(metaEasy1.repetitions, 1)
        XCTAssertEqual(metaEasy1.interval, 1)
        XCTAssertEqual(metaEasy1.reviewState, .familiar)

        // 4. Grade Easy again (quality = 5): Repetitions = 2, interval = 6
        store.recordSM2Review(for: saved.id, quality: 5)
        let metaEasy2 = store.savedMetadata(for: saved.id)
        XCTAssertEqual(metaEasy2.repetitions, 2)
        XCTAssertEqual(metaEasy2.interval, 6)

        // 5. Grade Easy again (quality = 5): Repetitions = 3, interval = ceil(6 * easeFactor)
        let previousEF = metaEasy2.easeFactor
        let expectedNextInterval = Int(ceil(6.0 * previousEF))
        store.recordSM2Review(for: saved.id, quality: 5)
        let metaEasy3 = store.savedMetadata(for: saved.id)
        XCTAssertEqual(metaEasy3.repetitions, 3)
        XCTAssertEqual(metaEasy3.interval, expectedNextInterval)
        XCTAssertGreaterThan(metaEasy3.easeFactor, previousEF, "Ease factor should increase after high quality grade")
    }

    func testSavedWordMetadataCompatibility() throws {
        // Prepare legacy JSON representation of SavedWordMetadata (only tag, savedAt, reviewState)
        let legacyJSON = """
        {
            "tag": "LegacyTag",
            "savedAt": "2026-06-25T15:10:30Z",
            "reviewState": "new"
        }
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        let decoded = try decoder.decode(SavedWordMetadata.self, from: legacyJSON)
        
        // Assert new fields fallback to safe defaults
        XCTAssertEqual(decoded.tag, "LegacyTag")
        XCTAssertEqual(decoded.reviewState, .new)
        XCTAssertEqual(decoded.repetitions, 0)
        XCTAssertEqual(decoded.interval, 0)
        XCTAssertEqual(decoded.easeFactor, 2.5)
        XCTAssertEqual(decoded.nextReviewDate, Date.distantPast)
    }
}
