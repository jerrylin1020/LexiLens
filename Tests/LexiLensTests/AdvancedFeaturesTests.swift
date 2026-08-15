import Foundation
import XCTest
@testable import LexiLens

@MainActor
final class AdvancedFeaturesTests: XCTestCase {

    func testAnkiTSVGeneration() {
        let entry = LookupEntry(
            id: "yield",
            query: "yield",
            phonetic: "/jiːld/",
            partOfSpeech: "verb",
            translation: "產生；屈服",
            definition: "verb. 產生；產出。\nnoun. 產量；收益。",
            contextMeaning: "to produce or provide",
            examples: [
                LookupExample(english: "The apple trees yield plenty of fruit.", chinese: "這些蘋果樹結了很多果實。")
            ],
            sourceBadges: [],
            sourceLabel: "Local"
        )

        let metadata: [String: SavedWordMetadata] = [
            "yield": SavedWordMetadata(tag: "finance", savedAt: Date(), reviewState: .review, repetitions: 2, interval: 6, easeFactor: 2.6, nextReviewDate: Date())
        ]

        let data = AnkiExportService.generateAnkiTSV(entries: [entry], metadata: metadata)
        guard let text = String(data: data, encoding: .utf8) else {
            XCTFail("Failed to decode TSV UTF-8")
            return
        }

        XCTAssertTrue(text.contains("#separator:tab"))
        XCTAssertTrue(text.contains("#html:true"))
        XCTAssertTrue(text.contains("yield"))
        XCTAssertTrue(text.contains("產生；屈服"))
        XCTAssertTrue(text.contains("/jiːld/"))
        XCTAssertTrue(text.contains("finance"))
    }

    func testNavigationStackBackAndForward() {
        let suiteName = "NavigationStackTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        let initialID = store.selectedLookupID

        // Initial state
        XCTAssertFalse(store.canGoBack)
        XCTAssertFalse(store.canGoForward)

        // Navigate to moat
        store.selectLookup("moat")
        XCTAssertTrue(store.canGoBack)
        XCTAssertFalse(store.canGoForward)
        XCTAssertEqual(store.selectedLookupID, "moat")

        // Navigate to runway
        store.selectLookup("runway")
        XCTAssertTrue(store.canGoBack)
        XCTAssertFalse(store.canGoForward)
        XCTAssertEqual(store.selectedLookupID, "runway")

        // Go Back to moat
        store.goBack()
        XCTAssertEqual(store.selectedLookupID, "moat")
        XCTAssertTrue(store.canGoBack)
        XCTAssertTrue(store.canGoForward)

        // Go Back to initial
        store.goBack()
        XCTAssertEqual(store.selectedLookupID, initialID)
        XCTAssertFalse(store.canGoBack)
        XCTAssertTrue(store.canGoForward)

        // Go Forward to moat
        store.goForward()
        XCTAssertEqual(store.selectedLookupID, "moat")
        XCTAssertTrue(store.canGoBack)
        XCTAssertTrue(store.canGoForward)
    }

    func testDailyLearningStatsTracking() {
        let suiteName = "DailyLearningStatsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        let today = DailyLearningRecord.todayKey()

        store.recordDailyLookup()
        XCTAssertEqual(store.dailyStats[today]?.lookupCount, 1)

        store.recordDailyLookup()
        store.recordDailySave()
        store.recordDailyReview()

        let record = store.dailyStats[today]
        XCTAssertNotNil(record)
        XCTAssertEqual(record?.lookupCount, 2)
        XCTAssertEqual(record?.wordsSaved, 1)
        XCTAssertEqual(record?.reviewsCompleted, 1)
    }

    func testSpeechAccentAndDictionaryOrder() {
        let suiteName = "SettingsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)

        XCTAssertEqual(store.speechAccent, SpeechAccent.us)
        store.speechAccent = .uk
        XCTAssertEqual(store.speechAccent.rawValue, "en-GB")

        XCTAssertEqual(store.dictionaryOrder, [DictionarySourceKind.system, DictionarySourceKind.ecdict, DictionarySourceKind.imported])
        store.dictionaryOrder = [.ecdict, .system, .imported]
        XCTAssertEqual(store.dictionaryOrder.first, DictionarySourceKind.ecdict)
    }

    func testThemeModeSwitching() {
        let suiteName = "ThemeModeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = LexiLensStore(defaults: defaults)
        XCTAssertEqual(store.themeMode, .system)
        XCTAssertNil(store.themeMode.colorScheme)

        store.themeMode = .dark
        XCTAssertEqual(store.themeMode, .dark)
        XCTAssertEqual(store.themeMode.colorScheme, .dark)

        // Test reload from snapshot persistence
        let reloadedStore = LexiLensStore(defaults: defaults)
        XCTAssertEqual(reloadedStore.themeMode, .dark)

        reloadedStore.themeMode = .light
        XCTAssertEqual(reloadedStore.themeMode, .light)
        XCTAssertEqual(reloadedStore.themeMode.colorScheme, .light)
    }
}
