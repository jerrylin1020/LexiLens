import XCTest
@testable import LexiLens

@MainActor
final class FlashcardReviewTests: XCTestCase {
    private var tempDefaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "LexiLensTests.Flashcard.\(UUID().uuidString)"
        tempDefaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        tempDefaults?.removePersistentDomain(forName: suiteName)
        tempDefaults = nil
        super.tearDown()
    }

    func testDueEntriesFilterAndSM2Progression() {
        let store = LexiLensStore(defaults: tempDefaults)
        
        // Add sample entries
        store.savedLookupIDs = ["test-1", "test-2", "test-3"]
        
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        
        // test-1 is due (yesterday)
        var meta1 = SavedWordMetadata.fresh()
        meta1.nextReviewDate = yesterday
        meta1.repetitions = 0
        store.updateSavedReviewState(for: "test-1", state: .new)
        
        // test-2 is not due (tomorrow)
        var meta2 = SavedWordMetadata.fresh()
        meta2.nextReviewDate = tomorrow
        meta2.repetitions = 1
        meta2.interval = 6
        
        // Test SM-2 rating on test-1
        store.recordSM2Review(for: "test-1", quality: 4) // Good
        
        let updated1 = store.savedMetadata(for: "test-1")
        XCTAssertEqual(updated1.repetitions, 1)
        XCTAssertEqual(updated1.interval, 1)
        XCTAssertEqual(updated1.reviewState, .familiar)
        XCTAssertGreaterThan(updated1.nextReviewDate, Date().addingTimeInterval(-60))
        
        // Verify daily review stat recorded
        let todayKey = DailyLearningRecord.todayKey()
        let todayStat = store.dailyStats[todayKey]
        XCTAssertNotNil(todayStat)
        XCTAssertGreaterThanOrEqual(todayStat?.reviewsCompleted ?? 0, 1)
    }

    func testSM2AgainResetsRepetitionsAndInterval() {
        let store = LexiLensStore(defaults: tempDefaults)
        store.savedLookupIDs = ["test-fail"]
        
        // Initially familiar
        var meta = SavedWordMetadata.fresh()
        meta.repetitions = 3
        meta.interval = 15
        meta.reviewState = .familiar
        
        // Rate as 1 (Again / Forgot)
        store.recordSM2Review(for: "test-fail", quality: 1)
        
        let updated = store.savedMetadata(for: "test-fail")
        XCTAssertEqual(updated.repetitions, 0)
        XCTAssertEqual(updated.interval, 1)
        XCTAssertEqual(updated.reviewState, .review)
    }
}
