import XCTest
@testable import LexiLens

final class SystemDictionaryServiceTests: XCTestCase {
    func testAvailableDictionariesLoaded() {
        let service = SystemDictionaryService.shared
        let names = service.availableDictionaryNames
        XCTAssertFalse(names.isEmpty, "macOS should provide available system dictionaries")
    }

    func testSystemDictionaryParserWithMockRawText() {
        let service = SystemDictionaryService.shared
        let rawText = """
        serendipity | 美 ˌsɛrǝnˈdɪpǝtɪ | | 英 ˌsеrǝnˈdipǝti | n.
        1 意外發現珍奇（或稱心）事物的本領
        2 意外發現的東西
        ▸ Finding that antique was pure serendipity. 找到那件古董純屬意外收穫。
        """

        let entry = service.parse(rawText: rawText, query: "serendipity", sourceName: "譯典通英漢雙向字典")
        XCTAssertNotNil(entry)
        guard let entry else { return }

        XCTAssertEqual(entry.query, "serendipity")
        XCTAssertTrue(entry.phonetic.contains("sɛrǝnˈdɪpǝtɪ"))
        XCTAssertEqual(entry.partOfSpeech, "n")
        XCTAssertTrue(entry.translation.contains("意外發現"))
        XCTAssertTrue(entry.sourceLabel.contains("macOS"))
        XCTAssertFalse(entry.examples.isEmpty)
        XCTAssertEqual(entry.examples.first?.english, "Finding that antique was pure serendipity.")
        XCTAssertEqual(entry.examples.first?.chinese, "找到那件古董純屬意外收穫。")
    }

    func testSystemDictionaryRealLookup() {
        let service = SystemDictionaryService.shared
        if let entry = service.lookup("apple") {
            XCTAssertEqual(entry.query.lowercased(), "apple")
            XCTAssertFalse(entry.definition.isEmpty)
        }
    }

    func testSystemDictionaryLemmaLookups() {
        let service = SystemDictionaryService.shared
        for word in ["outages", "pays", "studies", "better", "Apple"] {
            if let entry = service.lookup(word) {
                XCTAssertEqual(entry.query.lowercased(), word.lowercased())
                XCTAssertFalse(entry.definition.isEmpty)
                XCTAssertTrue(entry.sourceLabel.contains("macOS"))
            }
        }
    }

    func testIndexedLookupServicePrioritizesSystemDictionary() async {
        let service = IndexedLookupService()
        let result = await service.lookup("serendipity")

        switch result {
        case let .found(match):
            XCTAssertEqual(match.requestedQuery, "serendipity")
            XCTAssertFalse(match.entry.definition.isEmpty)
        case .notFound:
            XCTFail("Expected serendipity to be found in system dictionary or fallback")
        }
    }

    func testDefinitionParserWithComplexSenses() {
        let text = """
        vt. (past changed, pp changed, present changing) 1 (使) 改變；更改；使變化 [ (+from ... to ...) ] ▸ On second thoughts he changed his mind.進一步考慮後，他改變了主意。 2 換；交換，互換 ▸ We changed seats.我們換了座位。
        vi. 1 改變；更改 ▸ Leaves change from green to brown.樹葉變褐色。
        片語 change of pace 改變活動 ▸ Tom read a comic book for a change of pace.湯姆看漫畫調劑。
        同義 alter, modify, transform
        """

        let result = DefinitionParser.parse(definition: text, query: "change")
        XCTAssertFalse(result.sections.isEmpty)
        XCTAssertEqual(result.sections.count, 2)
        XCTAssertTrue(result.sections[0].posBadge.contains("vt"))
        XCTAssertEqual(result.sections[0].senses.count, 2)
        XCTAssertEqual(result.sections[0].senses[0].number, 1)
        XCTAssertEqual(result.sections[0].senses[0].examples.count, 1)
        XCTAssertEqual(result.sections[0].senses[1].number, 2)
        XCTAssertEqual(result.sections[1].senses[0].number, 1)
        XCTAssertFalse(result.phrases.isEmpty)
        XCTAssertEqual(result.phrases.first?.phrase, "change of pace")
        XCTAssertFalse(result.synonyms.isEmpty)
    }

    func testSimplifiedToTraditionalConversionInParser() {
        let service = SystemDictionaryService.shared
        let simplifiedRawText = """
        study | ˈstʌdi | n.
        1 学习；研究；调查
        2 学科；论文
        """

        let entry = service.parse(rawText: simplifiedRawText, query: "study", sourceName: "牛津英汉汉英词典")
        XCTAssertNotNil(entry)
        guard let entry else { return }

        XCTAssertTrue(entry.translation.contains("學習"))
        XCTAssertTrue(entry.definition.contains("學習；研究；調查"))
        XCTAssertTrue(entry.definition.contains("學科；論文"))
    }

    func testEnglishLemmaCandidatesRules() {
        let pluralCandidates = EnglishLemmaCandidates.candidates(for: "studies")
        XCTAssertTrue(pluralCandidates.contains("study"))

        let ingCandidates = EnglishLemmaCandidates.candidates(for: "running")
        XCTAssertTrue(ingCandidates.contains("run"))

        let edCandidates = EnglishLemmaCandidates.candidates(for: "changed")
        XCTAssertTrue(edCandidates.contains("change"))

        let irregularCandidates = EnglishLemmaCandidates.candidates(for: "went")
        XCTAssertTrue(irregularCandidates.contains("go"))

        let betterCandidates = EnglishLemmaCandidates.candidates(for: "better")
        XCTAssertTrue(betterCandidates.contains("good") || betterCandidates.contains("well"))
    }

    func testPhraseAndIdiomLookup() {
        let service = SystemDictionaryService.shared
        // Test real phrase lookup in Oxford dictionary
        if let match = service.lookup("look forward to") {
            XCTAssertEqual(match.query.lowercased(), "look forward to")
            XCTAssertFalse(match.translation.isEmpty)
        }
    }
}
