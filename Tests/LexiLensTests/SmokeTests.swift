import XCTest
@testable import LexiLens

final class SmokeTests: XCTestCase {
    func testTargetCompilesAndImports() {
        XCTAssertEqual(2 + 2, 4)
    }

    func testSeedLoadingFromJSON() throws {
        guard let jsonURL = Bundle.module.url(
            forResource: "curated_dictionary",
            withExtension: "json",
            subdirectory: "Resources/Dictionary"
        ) else {
            XCTFail("curated_dictionary.json not found in Bundle")
            return
        }

        let importer = DictionaryImporter()
        let entries = try importer.entries(from: jsonURL)
        
        XCTAssertGreaterThanOrEqual(entries.count, 150, "Curated dictionary should contain at least 150 entries")
        
        // Assert some key words exist in the dictionary
        let queries = Set(entries.map { $0.query.lowercased() })
        XCTAssertTrue(queries.contains("arbitrage"), "Should contain arbitrage")
        XCTAssertTrue(queries.contains("concurrency"), "Should contain concurrency")
        XCTAssertTrue(queries.contains("compound interest"), "Should contain compound interest")
        XCTAssertTrue(queries.contains("polymorphism"), "Should contain polymorphism")

        // Assert fields are populated correctly
        if let arbitrageEntry = entries.first(where: { $0.query == "arbitrage" }) {
            XCTAssertFalse(arbitrageEntry.translation.isEmpty, "Translation should not be empty")
            XCTAssertFalse(arbitrageEntry.definition.isEmpty, "Definition should not be empty")
            XCTAssertFalse(arbitrageEntry.contextMeaning.isEmpty, "Context meaning should not be empty")
            XCTAssertEqual(arbitrageEntry.examples.count, 2, "Should have 2 examples")
        } else {
            XCTFail("Could not find arbitrage entry")
        }

        // Verify SQLiteDictionaryIndex seeds successfully using the json
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("LexiLensTestSeeding-\(UUID().uuidString).sqlite")
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }

        let index = try SQLiteDictionaryIndex(databaseURL: tempURL)
        let matched = index.entry(matching: "arbitrage")
        XCTAssertNotNil(matched, "Should find arbitrage from seeded database")
        XCTAssertEqual(matched?.translation, "套利", "Translation should match")
    }
}
