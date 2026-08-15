import SwiftUI
import Carbon

enum NavigationItem: String, CaseIterable, Identifiable {
    case quickLookup = "Quick Lookup"
    case readingHistory = "Reading History"
    case savedWords = "Saved Words"
    case learningStats = "Learning Stats"
    case sources = "Sources"
    case settings = "Settings"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .quickLookup: "magnifyingglass"
        case .readingHistory: "clock.arrow.circlepath"
        case .savedWords: "star"
        case .learningStats: "chart.bar.xaxis"
        case .sources: "rectangle.stack"
        case .settings: "gearshape"
        }
    }
}

enum SpeechAccent: String, CaseIterable, Identifiable, Codable {
    case us = "en-US"
    case uk = "en-GB"
    case au = "en-AU"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .us: "美式英語 (US)"
        case .uk: "英式英語 (UK)"
        case .au: "澳洲英語 (AU)"
        }
    }
}

enum DictionarySourceKind: String, CaseIterable, Identifiable, Codable {
    case system = "system"
    case ecdict = "ecdict"
    case imported = "imported"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: "macOS 系統內建字典 (譯典通 / 牛津)"
        case .ecdict: "ECDICT 本機離線詞庫"
        case .imported: "使用者匯入字典"
        }
    }
}

struct DailyLearningRecord: Codable, Equatable, Identifiable {
    var id: String { dateString }
    var dateString: String // YYYY-MM-DD
    var lookupCount: Int
    var wordsSaved: Int
    var reviewsCompleted: Int

    static func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case english
    case traditionalChinese

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .english: "English"
        case .traditionalChinese: "繁體中文"
        }
    }
}

struct AppShortcut: Identifiable, Codable, Equatable {
    let keyCode: UInt32
    let modifiersRaw: UInt
    let characters: String

    var id: String { "\(keyCode)-\(modifiersRaw)-\(characters)" }

    var label: String {
        let modifiers = NSEvent.ModifierFlags(rawValue: modifiersRaw)
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("⌃") }
        if modifiers.contains(.option) { parts.append("⌥") }
        if modifiers.contains(.shift) { parts.append("⇧") }
        if modifiers.contains(.command) { parts.append("⌘") }
        parts.append(Self.displayName(for: keyCode, characters: characters))
        return parts.joined()
    }

    var key: KeyEquivalent {
        guard let character = characters.lowercased().first else { return " " }
        return KeyEquivalent(character)
    }

    var modifiers: SwiftUI.EventModifiers {
        let flags = NSEvent.ModifierFlags(rawValue: modifiersRaw)
        var result: SwiftUI.EventModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        return result
    }

    var carbonKeyCode: UInt32 { keyCode }

    var carbonModifiers: UInt32 {
        let flags = NSEvent.ModifierFlags(rawValue: modifiersRaw)
        var result = UInt32(0)
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        return result
    }

    static let commandOptionSpace = AppShortcut(keyCode: 49, modifiers: [.command, .option], characters: " ")
    static let controlOptionSpace = AppShortcut(keyCode: 49, modifiers: [.control, .option], characters: " ")
    static let controlOptionO = AppShortcut(keyCode: 31, modifiers: [.control, .option], characters: "o")
    static let commandL = AppShortcut(keyCode: 37, modifiers: [.command], characters: "l")
    static let commandShiftS = AppShortcut(keyCode: 1, modifiers: [.command, .shift], characters: "s")
    static let commandShiftTwo = AppShortcut(keyCode: 19, modifiers: [.command, .shift], characters: "2")
    static let commandR = AppShortcut(keyCode: 15, modifiers: [.command], characters: "r")

    init(keyCode: UInt32, modifiers: NSEvent.ModifierFlags, characters: String) {
        self.keyCode = keyCode
        self.modifiersRaw = modifiers.intersection([.command, .shift, .option, .control]).rawValue
        self.characters = characters
    }

    init(from decoder: Decoder) throws {
        if let legacy = try? decoder.singleValueContainer().decode(String.self) {
            self = Self.legacyShortcut(named: legacy)
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        keyCode = try container.decode(UInt32.self, forKey: .keyCode)
        modifiersRaw = try container.decode(UInt.self, forKey: .modifiersRaw)
        characters = try container.decode(String.self, forKey: .characters)
    }

    private static func legacyShortcut(named name: String) -> AppShortcut {
        switch name {
        case "commandOptionSpace": .commandOptionSpace
        case "controlOptionSpace": .controlOptionSpace
        case "controlOptionO": .controlOptionO
        case "commandShiftS": .commandShiftS
        case "commandShiftTwo": .commandShiftTwo
        case "commandR": .commandR
        default: .commandL
        }
    }

    private static func displayName(for keyCode: UInt32, characters: String) -> String {
        if keyCode == 49 { return "Space" }
        if keyCode == 53 { return "Esc" }
        if keyCode == 36 { return "Return" }
        if keyCode == 48 { return "Tab" }
        if keyCode == 123 { return "←" }
        if keyCode == 124 { return "→" }
        if keyCode == 125 { return "↓" }
        if keyCode == 126 { return "↑" }
        let trimmed = characters.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "#\(keyCode)" : trimmed.uppercased()
    }
}

enum L10n {
    static func nav(_ item: NavigationItem, _ language: AppLanguage) -> String {
        switch language {
        case .english:
            item.rawValue
        case .traditionalChinese:
            switch item {
            case .quickLookup: "快速查詢"
            case .readingHistory: "閱讀紀錄"
            case .savedWords: "已存單字"
            case .learningStats: "學習統計"
            case .sources: "來源"
            case .settings: "設定"
            }
        }
    }

    static func text(_ key: Key, _ language: AppLanguage) -> String {
        switch (key, language) {
        case (.searchPlaceholder, .english): "Search word, phrase, or pasted paragraph"
        case (.searchPlaceholder, .traditionalChinese): "搜尋單字、片語，或貼上一段文字"
        case (.runMockLookup, .english): "Run mock lookup"
        case (.runMockLookup, .traditionalChinese): "執行模擬查詢"
        case (.playPronunciation, .english): "Play pronunciation"
        case (.playPronunciation, .traditionalChinese): "播放發音"
        case (.share, .english): "Share"
        case (.share, .traditionalChinese): "分享"
        case (.browserHelperActive, .english): "Browser helper active"
        case (.browserHelperActive, .traditionalChinese): "瀏覽器輔助已啟用"
        case (.browserHelperDescription, .english): "Selection popovers are enabled for Safari and Chrome reading sessions."
        case (.browserHelperDescription, .traditionalChinese): "Safari 和 Chrome 閱讀時可顯示選取文字浮窗。"
        case (.saved, .english): "Saved"
        case (.saved, .traditionalChinese): "已儲存"
        case (.saveWord, .english): "Save word"
        case (.saveWord, .traditionalChinese): "儲存單字"
        case (.quickTranslation, .english): "Quick Translation"
        case (.quickTranslation, .traditionalChinese): "快速翻譯"
        case (.meaningInArticle, .english): "Meaning In This Article"
        case (.meaningInArticle, .traditionalChinese): "本文語境含義"
        case (.examples, .english): "Examples"
        case (.examples, .traditionalChinese): "例句"
        case (.readingHistoryTitle, .english): "Reading History"
        case (.readingHistoryTitle, .traditionalChinese): "閱讀紀錄"
        case (.readingHistorySubtitle, .english): "Recent selections saved by the app on this Mac."
        case (.readingHistorySubtitle, .traditionalChinese): "此 Mac 上由 App 保存的近期查詢。"
        case (.clearHistory, .english): "Clear History"
        case (.clearHistory, .traditionalChinese): "清除紀錄"
        case (.savedWordsTitle, .english): "Saved Words"
        case (.savedWordsTitle, .traditionalChinese): "已存單字"
        case (.savedWordsSubtitle, .english): "Vocabulary deck backed by the current saved state."
        case (.savedWordsSubtitle, .traditionalChinese): "依目前儲存狀態建立的單字卡。"
        case (.noSavedWords, .english): "No saved words yet"
        case (.noSavedWords, .traditionalChinese): "尚未儲存單字"
        case (.saveLookupHint, .english): "Save a lookup from Quick Lookup to populate this deck."
        case (.saveLookupHint, .traditionalChinese): "在快速查詢中儲存詞條後，這裡會顯示單字卡。"
        case (.settingsTitle, .english): "Settings"
        case (.settingsTitle, .traditionalChinese): "設定"
        case (.settingsSubtitle, .english): "Controls for language, API, privacy, and browser helper preferences."
        case (.settingsSubtitle, .traditionalChinese): "管理語言、API、隱私與瀏覽器輔助偏好。"
        case (.interfaceLanguage, .english): "Interface Language"
        case (.interfaceLanguage, .traditionalChinese): "介面語言"
        case (.lookup, .english): "Lookup"
        case (.lookup, .traditionalChinese): "查詢"
        case (.useLocalDictionaryFirst, .english): "Use local dictionary first"
        case (.useLocalDictionaryFirst, .traditionalChinese): "優先使用本機字典"
        case (.useLocalDictionaryFirstSubtitle, .english): "Prefer offline SQLite results before context-aware fallback."
        case (.useLocalDictionaryFirstSubtitle, .traditionalChinese): "先使用離線 SQLite 結果，再 fallback 到語境解釋。"
        case (.explainSelectedContext, .english): "Explain selected webpage context"
        case (.explainSelectedContext, .traditionalChinese): "解釋網頁選取文字的語境"
        case (.explainSelectedContextSubtitle, .english): "Include surrounding sentence when browser helper sends a selection."
        case (.explainSelectedContextSubtitle, .traditionalChinese): "瀏覽器輔助傳送選取文字時，包含前後文句子。"
        case (.privacy, .english): "Privacy"
        case (.privacy, .traditionalChinese): "隱私"
        case (.saveReadingHistory, .english): "Save reading history"
        case (.saveReadingHistory, .traditionalChinese): "儲存閱讀紀錄"
        case (.saveReadingHistorySubtitle, .english): "Store recent static lookups in the app history pane."
        case (.saveReadingHistorySubtitle, .traditionalChinese): "在 App 的歷史面板保存近期查詢。"
        case (.shareDiagnostics, .english): "Share anonymous diagnostics"
        case (.shareDiagnostics, .traditionalChinese): "分享匿名診斷資訊"
        case (.shareDiagnosticsSubtitle, .english): "Placeholder setting for a future telemetry decision."
        case (.shareDiagnosticsSubtitle, .traditionalChinese): "保留給未來遙測決策的設定。"
        case (.sourcesTitle, .english): "Sources"
        case (.sourcesTitle, .traditionalChinese): "來源"
        case (.sourcesSubtitle, .english): "Lookup providers planned for the local and context-aware engine."
        case (.sourcesSubtitle, .traditionalChinese): "本機與語境查詢引擎規劃使用的來源。"
        case (.localDictionary, .english): "Local dictionary"
        case (.localDictionary, .traditionalChinese): "本機字典"
        case (.localDictionarySubtitle, .english): "SQLite + FTS, instant lookup"
        case (.localDictionarySubtitle, .traditionalChinese): "SQLite + FTS，即時查詢"
        case (.aiContext, .english): "AI context"
        case (.aiContext, .traditionalChinese): "AI 語境"
        case (.aiContextSubtitle, .english): "Explains meaning inside the selected webpage"
        case (.aiContextSubtitle, .traditionalChinese): "解釋選取文字在網頁中的含義"
        case (.browserHelper, .english): "Browser helper"
        case (.browserHelper, .traditionalChinese): "瀏覽器輔助"
        case (.browserHelperSubtitle, .english): "Static Safari and Chrome selection popover preview"
        case (.browserHelperSubtitle, .traditionalChinese): "Safari 和 Chrome 選取浮窗靜態預覽"
        case (.preferred, .english): "Preferred"
        case (.preferred, .traditionalChinese): "優先"
        case (.available, .english): "Available"
        case (.available, .traditionalChinese): "可用"
        case (.enabled, .english): "Enabled"
        case (.enabled, .traditionalChinese): "已啟用"
        case (.paused, .english): "Paused"
        case (.paused, .traditionalChinese): "已暫停"
        case (.prototype, .english): "Prototype"
        case (.prototype, .traditionalChinese): "原型"
        case (.browserSelectionPopover, .english): "Browser Selection Popover"
        case (.browserSelectionPopover, .traditionalChinese): "瀏覽器選取浮窗"
        case (.currentLookup, .english): "Current Lookup"
        case (.currentLookup, .traditionalChinese): "目前查詢"
        case (.recentLookups, .english): "Recent Lookups"
        case (.recentLookups, .traditionalChinese): "近期查詢"
        case (.savedDeck, .english): "Saved Deck"
        case (.savedDeck, .traditionalChinese): "已存單字卡"
        case (.sessionTab, .english): "Session"
        case (.sessionTab, .traditionalChinese): "本次"
        case (.deckTab, .english): "Deck"
        case (.deckTab, .traditionalChinese): "單字卡"
        case (.lookingUp, .english): "Looking up"
        case (.lookingUp, .traditionalChinese): "查詢中"
        case (.checkingSources, .english): "Checking local mock sources and context hints."
        case (.checkingSources, .traditionalChinese): "正在檢查本機模擬來源與語境提示。"
        case (.noResult, .english): "No result found"
        case (.noResult, .traditionalChinese): "找不到結果"
        case (.noResultSubtitle, .english): "This prototype only knows the sample lookup deck for now."
        case (.noResultSubtitle, .traditionalChinese): "目前原型只支援範例查詢資料。"
        case (.trySampleLookup, .english): "Try one of the sample lookups below."
        case (.trySampleLookup, .traditionalChinese): "可以改試下方其中一個範例查詢。"
        case (.dictionaryImport, .english): "Dictionary Import"
        case (.dictionaryImport, .traditionalChinese): "字典匯入"
        case (.importDictionary, .english): "Import Dictionary File"
        case (.importDictionary, .traditionalChinese): "匯入字典檔"
        case (.importDictionarySubtitle, .english): "Choose LexiLens JSON, ECDICT .csv, or CC-CEDICT .u8/.txt and merge it into local SQLite."
        case (.importDictionarySubtitle, .traditionalChinese): "選擇 LexiLens JSON、ECDICT .csv，或 CC-CEDICT .u8/.txt，合併到本機 SQLite。"
        case (.resetDictionary, .english): "Reset Local Dictionary"
        case (.resetDictionary, .traditionalChinese): "重設本機字典"
        }
    }

    enum Key {
        case searchPlaceholder, runMockLookup, playPronunciation, share
        case browserHelperActive, browserHelperDescription
        case saved, saveWord, quickTranslation, meaningInArticle, examples
        case readingHistoryTitle, readingHistorySubtitle, clearHistory
        case savedWordsTitle, savedWordsSubtitle, noSavedWords, saveLookupHint
        case settingsTitle, settingsSubtitle, interfaceLanguage
        case lookup, useLocalDictionaryFirst, useLocalDictionaryFirstSubtitle
        case explainSelectedContext, explainSelectedContextSubtitle
        case privacy, saveReadingHistory, saveReadingHistorySubtitle
        case shareDiagnostics, shareDiagnosticsSubtitle
        case sourcesTitle, sourcesSubtitle, localDictionary, localDictionarySubtitle
        case aiContext, aiContextSubtitle, browserHelper, browserHelperSubtitle
        case preferred, available, enabled, paused, prototype, browserSelectionPopover
        case currentLookup, recentLookups, savedDeck
        case sessionTab, deckTab
        case lookingUp, checkingSources, noResult, noResultSubtitle, trySampleLookup
        case dictionaryImport, importDictionary, importDictionarySubtitle
        case resetDictionary
    }
}

struct LookupExample: Identifiable, Equatable {
    let id = UUID()
    let english: String
    let chinese: String
}

struct LookupEntry: Identifiable, Equatable {
    let id: String
    let query: String
    let phonetic: String
    let partOfSpeech: String
    let translation: String
    let definition: String
    let contextMeaning: String
    let examples: [LookupExample]
    let sourceBadges: [SourceBadge]
    let sourceLabel: String

    init(
        id: String,
        query: String,
        phonetic: String,
        partOfSpeech: String,
        translation: String,
        definition: String,
        contextMeaning: String,
        examples: [LookupExample],
        sourceBadges: [SourceBadge],
        sourceLabel: String
    ) {
        self.id = id
        self.query = DisplayText.normalize(query)
        self.phonetic = DisplayText.normalize(phonetic)
        self.partOfSpeech = DisplayText.normalize(partOfSpeech)
        self.translation = DisplayText.normalize(translation)
        self.definition = DisplayText.normalize(definition)
        self.contextMeaning = DisplayText.normalize(contextMeaning)
        self.examples = examples.map {
            LookupExample(
                english: DisplayText.normalize($0.english),
                chinese: DisplayText.normalize($0.chinese)
            )
        }
        self.sourceBadges = sourceBadges
        self.sourceLabel = DisplayText.normalize(sourceLabel)
    }
}

enum DisplayText {
    static func normalize(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\r\\n", with: "\n")
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\r", with: "\n")
            .replacingOccurrences(of: "\\t", with: " ")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct DeckItem: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
}

struct SourceBadge: Identifiable, Equatable {
    let id = UUID()
    let title: String
}

enum SampleData {
    static let compoundExamples = [
        LookupExample(
            english: "Compound interest rewards investors who stay invested for decades.",
            chinese: "複利會回報那些長期留在市場中的投資者。"
        ),
        LookupExample(
            english: "Small returns can become meaningful when compound interest has enough time.",
            chinese: "只要時間夠長，小幅報酬也能透過複利變得可觀。"
        )
    ]

    static let sourceBadges = [
        SourceBadge(title: "WordNet"),
        SourceBadge(title: "English to Traditional Chinese"),
        SourceBadge(title: "Finance context")
    ]

    static let lookupEntries = [
        LookupEntry(
            id: "compound-interest",
            query: "compound interest",
            phonetic: "/ˌkɑːm.paʊnd ˈɪn.trəst/",
            partOfSpeech: "noun phrase",
            translation: "複利；利滾利",
            definition: "Interest calculated on both the original amount of money and the interest already earned.",
            contextMeaning: "這裡指的是投資報酬會反覆加入本金，使下一期的收益基礎變大。文章不是在講銀行利息，而是在強調長期持有資產時，成長會逐步加速。",
            examples: compoundExamples,
            sourceBadges: sourceBadges,
            sourceLabel: "Finance context"
        ),
        LookupEntry(
            id: "moat",
            query: "moat",
            phonetic: "/moʊt/",
            partOfSpeech: "noun",
            translation: "護城河；企業長期競爭優勢",
            definition: "A durable advantage that protects a company from competitors.",
            contextMeaning: "在投資文章裡，moat 通常不是實體護城河，而是指品牌、成本、網路效應或技術形成的長期防禦能力。",
            examples: [
                LookupExample(english: "A strong brand can become an economic moat.", chinese: "強大的品牌可以成為經濟護城河。"),
                LookupExample(english: "Investors look for businesses with a widening moat.", chinese: "投資者會尋找護城河持續擴大的企業。")
            ],
            sourceBadges: [
                SourceBadge(title: "WordNet"),
                SourceBadge(title: "Business context"),
                SourceBadge(title: "AI context")
            ],
            sourceLabel: "Business context"
        ),
        LookupEntry(
            id: "runway",
            query: "runway",
            phonetic: "/ˈrʌn.weɪ/",
            partOfSpeech: "noun",
            translation: "資金跑道；可支撐營運的時間",
            definition: "The amount of time a company can keep operating before it runs out of cash.",
            contextMeaning: "這裡的 runway 指新創或公司在不增加收入或融資的情況下，現有現金還能支撐多久。",
            examples: [
                LookupExample(english: "The startup has eighteen months of runway.", chinese: "這間新創還有十八個月的資金跑道。"),
                LookupExample(english: "Lower expenses can extend the company's runway.", chinese: "降低支出可以延長公司的資金跑道。")
            ],
            sourceBadges: [
                SourceBadge(title: "Local dictionary"),
                SourceBadge(title: "Startup context"),
                SourceBadge(title: "AI context")
            ],
            sourceLabel: "Startup context"
        ),
        LookupEntry(
            id: "dilution",
            query: "dilution",
            phonetic: "/daɪˈluː.ʃən/",
            partOfSpeech: "noun",
            translation: "股權稀釋；持股比例下降",
            definition: "A reduction in ownership percentage caused by issuing additional shares.",
            contextMeaning: "在財務或募資文章中，dilution 通常指新股發行後，原股東持有的公司比例變小。",
            examples: [
                LookupExample(english: "The funding round caused modest dilution for early investors.", chinese: "這輪融資讓早期投資者出現輕微股權稀釋。"),
                LookupExample(english: "Share buybacks can offset dilution from stock compensation.", chinese: "股票回購可以抵消股權薪酬造成的稀釋。")
            ],
            sourceBadges: [
                SourceBadge(title: "Finance dictionary"),
                SourceBadge(title: "Equity context"),
                SourceBadge(title: "AI context")
            ],
            sourceLabel: "Equity context"
        )
    ]

    static let recentLookups = lookupEntries.map {
        DeckItem(title: $0.query, subtitle: $0.translation)
    }

    static let savedWords = [
        DeckItem(title: "compound interest", subtitle: "複利；利滾利"),
        DeckItem(title: "reinvested gains", subtitle: "重新投入的收益"),
        DeckItem(title: "time horizon", subtitle: "投資時間跨度")
    ]

    static let sources = [
        DeckItem(title: "Local dictionary", subtitle: "SQLite + FTS, instant lookup"),
        DeckItem(title: "AI context", subtitle: "Explains meaning inside the selected webpage")
    ]
}
