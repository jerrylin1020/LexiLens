import Foundation
import SwiftUI
import AppKit

enum LookupPhase: Equatable {
    case result(LookupMatch)
    case loading(String)
    case notFound(String)

    var match: LookupMatch? {
        if case let .result(match) = self {
            return match
        }
        return nil
    }

    var entry: LookupEntry? {
        match?.entry
    }
}

enum DictionaryWorkPhase: Equatable {
    case idle
    case importing(String)
    case resetting

    var isWorking: Bool {
        self != .idle
    }

    var message: String {
        switch self {
        case .idle:
            ""
        case let .importing(fileName):
            "Importing \(fileName)..."
        case .resetting:
            "Resetting local dictionary..."
        }
    }
}

struct ImportedDictionary: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let format: String
    let entryCount: Int
    let importedAt: Date
}

struct SavedWordMetadata: Codable, Equatable {
    var tag: String
    var savedAt: Date
    var reviewState: SavedWordReviewState
    
    // Spaced Repetition (SM-2) fields
    var repetitions: Int
    var interval: Int // in days
    var easeFactor: Double
    var nextReviewDate: Date

    private enum CodingKeys: String, CodingKey {
        case tag, savedAt, reviewState, repetitions, interval, easeFactor, nextReviewDate
    }

    static func fresh() -> SavedWordMetadata {
        SavedWordMetadata(
            tag: "",
            savedAt: Date(),
            reviewState: .new,
            repetitions: 0,
            interval: 0,
            easeFactor: 2.5,
            nextReviewDate: Date.distantPast
        )
    }

    init(
        tag: String,
        savedAt: Date,
        reviewState: SavedWordReviewState,
        repetitions: Int = 0,
        interval: Int = 0,
        easeFactor: Double = 2.5,
        nextReviewDate: Date = Date.distantPast
    ) {
        self.tag = tag
        self.savedAt = savedAt
        self.reviewState = reviewState
        self.repetitions = repetitions
        self.interval = interval
        self.easeFactor = easeFactor
        self.nextReviewDate = nextReviewDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tag = try container.decodeIfPresent(String.self, forKey: .tag) ?? ""
        savedAt = try container.decodeIfPresent(Date.self, forKey: .savedAt) ?? Date()
        reviewState = try container.decodeIfPresent(SavedWordReviewState.self, forKey: .reviewState) ?? .new
        
        repetitions = try container.decodeIfPresent(Int.self, forKey: .repetitions) ?? 0
        interval = try container.decodeIfPresent(Int.self, forKey: .interval) ?? 0
        easeFactor = try container.decodeIfPresent(Double.self, forKey: .easeFactor) ?? 2.5
        nextReviewDate = try container.decodeIfPresent(Date.self, forKey: .nextReviewDate) ?? Date.distantPast
    }
}

enum SavedWordReviewState: String, Codable, Equatable {
    case new
    case review
    case familiar
}

enum WebSelectionTriggerMode: String, CaseIterable, Identifiable, Codable {
    case automatic
    case controlKey

    var id: String { rawValue }

    var traditionalChineseTitle: String {
        switch self {
        case .automatic: "選取後自動顯示"
        case .controlKey: "按住 Ctrl 才顯示"
        }
    }

    var englishTitle: String {
        switch self {
        case .automatic: "Show after selection"
        case .controlKey: "Require Ctrl key"
        }
    }
}

enum AppThemeMode: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch (self, language) {
        case (.system, .traditionalChinese): return "跟隨系統"
        case (.system, .english): return "System"
        case (.light, .traditionalChinese): return "淺色模式"
        case (.light, .english): return "Light"
        case (.dark, .traditionalChinese): return "深色模式"
        case (.dark, .english): return "Dark"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.righthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum LexiLensPreferences {
    static let webSelectionTriggerModeKey = "LexiLensWebSelectionTriggerMode"
    static let contextExplanationEnabledKey = "LexiLensContextExplanationEnabled"
    static let selectedCLIProviderKey = "LexiLensSelectedCLIProvider"
    static let contextExplanationHotkeyKey = "LexiLensContextExplanationHotkey"
    static let autoPronounceOnLookupKey = "LexiLensAutoPronounceOnLookup"
    static let flashcardClozeModeKey = "LexiLensFlashcardClozeMode"
    static let flashcardAutoPronounceKey = "LexiLensFlashcardAutoPronounce"
}

@MainActor
final class LexiLensStore: ObservableObject {
    @Published var selectedLookupID: String {
        didSet { persist() }
    }

    @Published var historyLookupIDs: [String] {
        didSet { persist() }
    }

    @Published var savedLookupIDs: Set<String> {
        didSet { persist() }
    }

    @Published private(set) var savedWordMetadata: [String: SavedWordMetadata] {
        didSet { persist() }
    }

    @Published var useLocalDictionaryFirst: Bool {
        didSet { persist() }
    }

    @Published var explainSelectedContext: Bool {
        didSet {
            persist()
            defaults.set(explainSelectedContext, forKey: LexiLensPreferences.contextExplanationEnabledKey)
        }
    }

    @Published var saveReadingHistory: Bool {
        didSet { persist() }
    }

    @Published var shareDiagnostics: Bool {
        didSet { persist() }
    }

    @Published var language: AppLanguage {
        didSet { persist() }
    }

    @Published var quickLookupShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var saveWordShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var resetDictionaryShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var menuBarLookupShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var selectedTextLookupShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var ocrLookupShortcut: AppShortcut {
        didSet { persist() }
    }

    @Published var webSelectionTriggerMode: WebSelectionTriggerMode {
        didSet {
            persist()
            defaults.set(webSelectionTriggerMode.rawValue, forKey: LexiLensPreferences.webSelectionTriggerModeKey)
        }
    }

    @Published var selectedCLIProvider: CLIProviderKind? {
        didSet {
            persist()
            defaults.set(selectedCLIProvider?.rawValue, forKey: LexiLensPreferences.selectedCLIProviderKey)
        }
    }

    @Published var contextExplanationHotkey: String {
        didSet {
            persist()
            defaults.set(contextExplanationHotkey, forKey: LexiLensPreferences.contextExplanationHotkeyKey)
        }
    }

    @Published var speechAccent: SpeechAccent {
        didSet { persist() }
    }

    @Published var autoPronounceOnLookup: Bool {
        didSet {
            persist()
            defaults.set(autoPronounceOnLookup, forKey: LexiLensPreferences.autoPronounceOnLookupKey)
        }
    }

    @Published var clipboardAutoLookup: Bool {
        didSet {
            persist()
            updateClipboardWatcher()
        }
    }

    @Published var dictionaryOrder: [DictionarySourceKind] {
        didSet {
            persist()
            updateLookupServiceOrder()
        }
    }

    @Published var themeMode: AppThemeMode {
        didSet {
            persist()
            applyAppearance()
        }
    }

    @Published private(set) var dailyStats: [String: DailyLearningRecord] {
        didSet { persist() }
    }

    @Published private(set) var navigationStack: [String] = []
    @Published private(set) var navigationIndex: Int = -1

    @Published private(set) var importedDictionaries: [ImportedDictionary] {
        didSet { persist() }
    }

    @Published private(set) var lookupPhase: LookupPhase
    @Published private(set) var submittedQuery: String
    @Published private(set) var importStatus: String?
    @Published private(set) var lookupSuggestions: [LookupEntry] = []
    @Published private(set) var highlightedSuggestionID: String?
    @Published private(set) var dictionaryWorkPhase: DictionaryWorkPhase = .idle
    @Published var menuBarQuery: String = ""
    @Published var menuBarMessage: String?
    @Published private(set) var lastChromeExtensionPingAt: Date?
    @Published private(set) var lastChromeExtensionVersion: String?

    private let defaults: UserDefaults
    private var lookupService: LookupService
    private let key = "LexiLensStore.v1"
    private var lookupTask: Task<Void, Never>?
    private var suggestionTask: Task<Void, Never>?
    private var dictionaryWorkTask: Task<Void, Never>?
    private var entriesByID: [String: LookupEntry]

    var selectedLookup: LookupEntry {
        lookupPhase.entry ?? entriesByID[selectedLookupID] ?? SampleData.lookupEntries[0]
    }

    var historyEntries: [LookupEntry] {
        historyLookupIDs.compactMap { entriesByID[$0] }
    }

    var savedEntries: [LookupEntry] {
        savedLookupIDs.compactMap { entriesByID[$0] }.sorted {
            savedMetadata(for: $0.id).savedAt > savedMetadata(for: $1.id).savedAt
        }
    }

    init(defaults: UserDefaults = .standard, lookupService: LookupService = IndexedLookupService()) {
        self.defaults = defaults
        self.lookupService = lookupService
        self.entriesByID = Dictionary(uniqueKeysWithValues: SampleData.lookupEntries.map { ($0.id, $0) })

        if
            let data = defaults.data(forKey: key),
            let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data)
        {
            selectedLookupID = snapshot.selectedLookupID
            historyLookupIDs = snapshot.historyLookupIDs
            savedLookupIDs = Set(snapshot.savedLookupIDs)
            savedWordMetadata = snapshot.savedWordMetadata
            useLocalDictionaryFirst = snapshot.useLocalDictionaryFirst
            explainSelectedContext = snapshot.explainSelectedContext
            saveReadingHistory = snapshot.saveReadingHistory
            shareDiagnostics = snapshot.shareDiagnostics
            language = snapshot.language
            quickLookupShortcut = snapshot.quickLookupShortcut
            saveWordShortcut = snapshot.saveWordShortcut
            resetDictionaryShortcut = snapshot.resetDictionaryShortcut
            menuBarLookupShortcut = snapshot.menuBarLookupShortcut
            selectedTextLookupShortcut = snapshot.selectedTextLookupShortcut
            ocrLookupShortcut = snapshot.ocrLookupShortcut
            webSelectionTriggerMode = snapshot.webSelectionTriggerMode
            selectedCLIProvider = snapshot.selectedCLIProvider
            contextExplanationHotkey = snapshot.contextExplanationHotkey
            importedDictionaries = snapshot.importedDictionaries
            speechAccent = snapshot.speechAccent ?? .us
            autoPronounceOnLookup = snapshot.autoPronounceOnLookup ?? defaults.bool(forKey: LexiLensPreferences.autoPronounceOnLookupKey)
            clipboardAutoLookup = snapshot.clipboardAutoLookup ?? false
            dictionaryOrder = snapshot.dictionaryOrder ?? [.system, .ecdict, .imported]
            dailyStats = snapshot.dailyStats ?? [:]
            themeMode = snapshot.themeMode ?? .system
            let initialEntry = Self.entry(for: snapshot.selectedLookupID) ?? SampleData.lookupEntries[0]
            lookupPhase = .result(.exact(entry: initialEntry))
            submittedQuery = initialEntry.query
            importStatus = nil
            navigationStack = [initialEntry.query]
            navigationIndex = 0
        } else {
            selectedLookupID = SampleData.lookupEntries[0].id
            historyLookupIDs = SampleData.lookupEntries.map(\.id)
            savedLookupIDs = [SampleData.lookupEntries[0].id]
            savedWordMetadata = [SampleData.lookupEntries[0].id: .fresh()]
            useLocalDictionaryFirst = true
            explainSelectedContext = true
            saveReadingHistory = true
            shareDiagnostics = false
            language = .english
            quickLookupShortcut = .commandL
            saveWordShortcut = .commandShiftS
            resetDictionaryShortcut = .commandR
            menuBarLookupShortcut = .commandOptionSpace
            selectedTextLookupShortcut = .controlOptionSpace
            ocrLookupShortcut = .controlOptionO
            webSelectionTriggerMode = defaults.string(forKey: LexiLensPreferences.webSelectionTriggerModeKey)
                .flatMap(WebSelectionTriggerMode.init(rawValue:)) ?? .automatic
            selectedCLIProvider = defaults.string(forKey: LexiLensPreferences.selectedCLIProviderKey)
                .flatMap(CLIProviderKind.init(rawValue:))
            contextExplanationHotkey = ContextExplanationHotkey.normalize(defaults.string(forKey: LexiLensPreferences.contextExplanationHotkeyKey))
            importedDictionaries = []
            speechAccent = .us
            autoPronounceOnLookup = defaults.bool(forKey: LexiLensPreferences.autoPronounceOnLookupKey)
            clipboardAutoLookup = false
            dictionaryOrder = [.system, .ecdict, .imported]
            dailyStats = [:]
            themeMode = .system
            lookupPhase = .result(.exact(entry: SampleData.lookupEntries[0]))
            submittedQuery = SampleData.lookupEntries[0].query
            importStatus = nil
            navigationStack = [SampleData.lookupEntries[0].query]
            navigationIndex = 0
        }

        defaults.set(webSelectionTriggerMode.rawValue, forKey: LexiLensPreferences.webSelectionTriggerModeKey)
        defaults.set(explainSelectedContext, forKey: LexiLensPreferences.contextExplanationEnabledKey)
        defaults.set(selectedCLIProvider?.rawValue, forKey: LexiLensPreferences.selectedCLIProviderKey)
        defaults.set(contextExplanationHotkey, forKey: LexiLensPreferences.contextExplanationHotkeyKey)

        if historyLookupIDs.isEmpty {
            historyLookupIDs = [selectedLookupID]
        }

        reconcileSavedMetadata()
        rehydratePersistedLookups()
        updateClipboardWatcher()
        updateLookupServiceOrder()
        applyAppearance()
    }

    var canGoBack: Bool {
        navigationIndex > 0
    }

    var canGoForward: Bool {
        navigationIndex >= 0 && navigationIndex < navigationStack.count - 1
    }

    func goBack() {
        guard canGoBack else { return }
        navigationIndex -= 1
        let query = navigationStack[navigationIndex]
        if let entry = entriesByID.values.first(where: { $0.query.lowercased() == query.lowercased() }) {
            selectedLookupID = entry.id
            submittedQuery = entry.query
            lookupPhase = .result(.exact(entry: entry))
        } else {
            submittedQuery = query
        }
        NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
        performLookup(query, recordNavigation: false)
    }

    func goForward() {
        guard canGoForward else { return }
        navigationIndex += 1
        let query = navigationStack[navigationIndex]
        if let entry = entriesByID.values.first(where: { $0.query.lowercased() == query.lowercased() }) {
            selectedLookupID = entry.id
            submittedQuery = entry.query
            lookupPhase = .result(.exact(entry: entry))
        } else {
            submittedQuery = query
        }
        NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
        performLookup(query, recordNavigation: false)
    }

    func updateClipboardWatcher() {
        if clipboardAutoLookup {
            ClipboardWatcherService.shared.start { [weak self] word in
                Task { @MainActor in
                    guard let self else { return }
                    self.performLookup(word)
                }
            }
        } else {
            ClipboardWatcherService.shared.stop()
        }
    }

    func updateLookupServiceOrder() {
        if var indexed = lookupService as? IndexedLookupService {
            indexed.sourceOrder = dictionaryOrder
            lookupService = indexed
        }
    }

    func recordDailyLookup() {
        let key = DailyLearningRecord.todayKey()
        var record = dailyStats[key] ?? DailyLearningRecord(dateString: key, lookupCount: 0, wordsSaved: 0, reviewsCompleted: 0)
        record.lookupCount += 1
        dailyStats[key] = record
    }

    func recordDailySave() {
        let key = DailyLearningRecord.todayKey()
        var record = dailyStats[key] ?? DailyLearningRecord(dateString: key, lookupCount: 0, wordsSaved: 0, reviewsCompleted: 0)
        record.wordsSaved += 1
        dailyStats[key] = record
    }

    func recordDailyReview() {
        let key = DailyLearningRecord.todayKey()
        var record = dailyStats[key] ?? DailyLearningRecord(dateString: key, lookupCount: 0, wordsSaved: 0, reviewsCompleted: 0)
        record.reviewsCompleted += 1
        dailyStats[key] = record
    }

    func selectLookup(_ id: String, recordHistory: Bool = true) {
        guard let selected = entriesByID[id] else { return }
        selectedLookupID = id
        submittedQuery = selected.query
        lookupPhase = .result(.exact(entry: selected))

        let currentQuery = (navigationIndex >= 0 && navigationIndex < navigationStack.count) ? navigationStack[navigationIndex] : ""
        if currentQuery.lowercased() != selected.query.lowercased() {
            if navigationIndex >= 0 && navigationIndex < navigationStack.count - 1 {
                navigationStack = Array(navigationStack.prefix(navigationIndex + 1))
            }
            navigationStack.append(selected.query)
            navigationIndex = navigationStack.count - 1
        }

        guard recordHistory, saveReadingHistory else { return }
        historyLookupIDs.removeAll { $0 == id }
        historyLookupIDs.insert(id, at: 0)
        historyLookupIDs = Array(historyLookupIDs.prefix(12))
    }

    func clearSuggestions() {
        suggestionTask?.cancel()
        lookupSuggestions = []
        highlightedSuggestionID = nil
    }

    func performLookup(_ text: String, recordNavigation: Bool = true) {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return }

        clearSuggestions()

        if recordNavigation {
            let currentQuery = (navigationIndex >= 0 && navigationIndex < navigationStack.count) ? navigationStack[navigationIndex] : ""
            if currentQuery.lowercased() != normalized {
                if navigationIndex >= 0 && navigationIndex < navigationStack.count - 1 {
                    navigationStack = Array(navigationStack.prefix(navigationIndex + 1))
                }
                navigationStack.append(text.trimmingCharacters(in: .whitespacesAndNewlines))
                navigationIndex = navigationStack.count - 1
            }
        }

        recordDailyLookup()

        lookupTask?.cancel()
        submittedQuery = text.trimmingCharacters(in: .whitespacesAndNewlines)
        lookupPhase = .loading(submittedQuery)

        lookupTask = Task {
            let result = await lookupService.lookup(text)
            guard !Task.isCancelled else { return }

            switch result {
            case let .found(match):
                cache(match.entry)
                applyLookupMatch(match)
            case let .notFound(query):
                lookupPhase = .notFound(query)
            }
        }
    }

    func markChromeExtensionPing(version: String?) {
        lastChromeExtensionPingAt = Date()
        guard let version = version?.trimmingCharacters(in: .whitespacesAndNewlines), !version.isEmpty else { return }
        if let current = lastChromeExtensionVersion {
            if version.compare(current, options: .numeric) != .orderedAscending {
                lastChromeExtensionVersion = version
            }
        } else {
            lastChromeExtensionVersion = version
        }
    }

    func saveLookupText(_ text: String) async -> Bool {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return false }

        switch await lookupService.lookup(normalized) {
        case let .found(match):
            cache(match.entry)
            savedLookupIDs.insert(match.entry.id)
            ensureSavedMetadata(for: match.entry.id)
            applyLookupMatch(match)
            return true
        case .notFound:
            return false
        }
    }

    func handleDeepLink(_ url: URL) {
        guard
            url.scheme?.lowercased() == "lexilens",
            url.host?.lowercased() == "lookup",
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else {
            return
        }

        let text = components.queryItems?
            .first(where: { $0.name == "text" })?
            .value?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let text, !text.isEmpty else { return }
        menuBarQuery = text
        menuBarMessage = nil
        performLookup(text)
    }

    func updateSuggestions(for text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        suggestionTask?.cancel()

        guard query.count >= 1 else {
            lookupSuggestions = []
            return
        }

        if query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).lowercased()
            == selectedLookup.query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).lowercased()
        {
            lookupSuggestions = []
            return
        }

        suggestionTask = Task {
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }

            let suggestions = await lookupService.suggestions(matching: query, limit: 8)
            guard !Task.isCancelled else { return }

            suggestions.forEach(cache)
            lookupSuggestions = suggestions
            highlightedSuggestionID = nil
        }
    }

    func selectSuggestion(_ entry: LookupEntry) {
        cache(entry)
        lookupSuggestions = []
        highlightedSuggestionID = nil
        performLookup(entry.query)
    }

    func moveSuggestionSelection(delta: Int) {
        guard !lookupSuggestions.isEmpty else { return }
        let currentIndex = highlightedSuggestionID.flatMap { id in
            lookupSuggestions.firstIndex { $0.id == id }
        } ?? (delta > 0 ? -1 : lookupSuggestions.count)
        let nextIndex = min(max(currentIndex + delta, 0), lookupSuggestions.count - 1)
        highlightedSuggestionID = lookupSuggestions[nextIndex].id
    }

    @discardableResult
    func selectHighlightedSuggestion() -> Bool {
        guard
            let highlightedSuggestionID,
            let suggestion = lookupSuggestions.first(where: { $0.id == highlightedSuggestionID })
        else {
            return false
        }
        selectSuggestion(suggestion)
        return true
    }

    func toggleSelectedLookupSaved() {
        toggleSaved(selectedLookupID)
    }

    func playPronunciation(for text: String? = nil) {
        PronunciationService.shared.speak(text ?? selectedLookup.query, accent: speechAccent)
    }

    func toggleSaved(_ id: String) {
        guard entriesByID[id] != nil else { return }
        if savedLookupIDs.contains(id) {
            savedLookupIDs.remove(id)
            savedWordMetadata.removeValue(forKey: id)
        } else {
            savedLookupIDs.insert(id)
            ensureSavedMetadata(for: id)
            recordDailySave()
        }
    }

    func removeSaved(_ id: String) {
        savedLookupIDs.remove(id)
        savedWordMetadata.removeValue(forKey: id)
    }

    func removeSavedText(_ text: String) async -> Bool {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return false }

        switch await lookupService.lookup(normalized) {
        case let .found(match):
            cache(match.entry)
            savedLookupIDs.remove(match.entry.id)
            savedWordMetadata.removeValue(forKey: match.entry.id)
            return true
        case .notFound:
            return false
        }
    }

    func clearHistory() {
        historyLookupIDs = [selectedLookupID]
    }

    func setImportStatus(_ message: String) {
        importStatus = message
    }

    func savedMetadata(for id: String) -> SavedWordMetadata {
        savedWordMetadata[id] ?? .fresh()
    }

    func updateSavedTag(for id: String, tag: String) {
        guard savedLookupIDs.contains(id) else { return }
        var metadata = savedMetadata(for: id)
        metadata.tag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        savedWordMetadata[id] = metadata
    }

    func updateSavedReviewState(for id: String, state: SavedWordReviewState) {
        guard savedLookupIDs.contains(id) else { return }
        var metadata = savedMetadata(for: id)
        metadata.reviewState = state
        savedWordMetadata[id] = metadata
    }

    func isDueForReview(for id: String) -> Bool {
        let metadata = savedMetadata(for: id)
        let calendar = Calendar.current
        let reviewDay = calendar.startOfDay(for: metadata.nextReviewDate)
        let today = calendar.startOfDay(for: Date())
        return reviewDay <= today
    }

    func recordSM2Review(for id: String, quality: Int) {
        guard savedLookupIDs.contains(id) else { return }
        var metadata = savedMetadata(for: id)

        let q = Double(quality)
        if quality >= 3 {
            if metadata.repetitions == 0 {
                metadata.interval = 1
            } else if metadata.repetitions == 1 {
                metadata.interval = 6
            } else {
                metadata.interval = Int(ceil(Double(metadata.interval) * metadata.easeFactor))
            }
            metadata.repetitions += 1
            metadata.reviewState = .familiar
        } else {
            metadata.repetitions = 0
            metadata.interval = 1
            metadata.reviewState = .review
        }

        metadata.easeFactor = metadata.easeFactor + (0.1 - (5.0 - q) * (0.08 + (5.0 - q) * 0.02))
        if metadata.easeFactor < 1.3 {
            metadata.easeFactor = 1.3
        }

        let calendar = Calendar.current
        metadata.nextReviewDate = calendar.date(byAdding: .day, value: metadata.interval, to: calendar.startOfDay(for: Date())) ?? Date()

        savedWordMetadata[id] = metadata
        recordDailyReview()
        persist()
    }

    func filteredSavedEntries(searchText: String, tag: String?) -> [LookupEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let selectedTag = tag?.trimmingCharacters(in: .whitespacesAndNewlines)

        return savedEntries.filter { entry in
            let metadata = savedMetadata(for: entry.id)
            let matchesSearch = query.isEmpty
                || entry.query.lowercased().contains(query)
                || entry.translation.lowercased().contains(query)
                || entry.definition.lowercased().contains(query)
            let matchesTag = selectedTag?.isEmpty != false || metadata.tag == selectedTag
            return matchesSearch && matchesTag
        }
    }

    var savedWordTags: [String] {
        savedLookupIDs
            .compactMap { id in
                let tag = savedMetadata(for: id).tag
                return tag.isEmpty ? nil : tag
            }
            .uniqued()
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func savedWordsCSVData() -> Data {
        let header = ["word", "translation", "definition", "phonetic", "source", "tag", "review_state", "saved_at"]
        let rows = savedEntries.map { entry in
            let metadata = savedMetadata(for: entry.id)
            return [
                entry.query,
                entry.translation,
                entry.definition,
                entry.phonetic,
                entry.sourceLabel,
                metadata.tag,
                metadata.reviewState.rawValue,
                Self.csvDateFormatter.string(from: metadata.savedAt)
            ]
        }
        let text = ([header] + rows)
            .map { $0.map(Self.csvEscape).joined(separator: ",") }
            .joined(separator: "\n")
            + "\n"
        return Data(text.utf8)
    }

    func importDictionary(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        let fileName = url.lastPathComponent
        importStatus = nil
        dictionaryWorkPhase = .importing(fileName)
        dictionaryWorkTask?.cancel()

        dictionaryWorkTask = Task {
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let entries = try await Task.detached(priority: .userInitiated) {
                    try DictionaryImporter().entries(from: url)
                }.value

                guard !entries.isEmpty else {
                    importStatus = "Import failed: no supported entries found in \(fileName)."
                    dictionaryWorkPhase = .idle
                    return
                }

                let index = try await Task.detached(priority: .userInitiated) {
                    let index = try SQLiteDictionaryIndex()
                    try index.importEntries(entries)
                    return index
                }.value

                lookupService = IndexedLookupService(index: index, delay: .milliseconds(80))
                rememberImportedDictionary(fileName: fileName, entries: entries)
                importStatus = "Imported \(entries.count) entries from \(fileName)."
                dictionaryWorkPhase = .idle
            } catch {
                importStatus = "Import failed: \(error.localizedDescription)"
                dictionaryWorkPhase = .idle
            }
        }
    }

    func resetLocalDictionary() {
        importStatus = nil
        dictionaryWorkPhase = .resetting
        dictionaryWorkTask?.cancel()

        dictionaryWorkTask = Task {
            do {
                let index = try await Task.detached(priority: .userInitiated) {
                    let index = try SQLiteDictionaryIndex()
                    try index.resetToSeedEntries()
                    return index
                }.value

                entriesByID = Dictionary(uniqueKeysWithValues: SampleData.lookupEntries.map { ($0.id, $0) })
                importedDictionaries = []
                lookupService = IndexedLookupService(index: index, delay: .milliseconds(80))
                savedLookupIDs = savedLookupIDs.filter(Self.isKnownLookup)
                savedWordMetadata = savedWordMetadata.filter { Self.isKnownLookup($0.key) }
                historyLookupIDs = historyLookupIDs.filter(Self.isKnownLookup)
                if !Self.isKnownLookup(selectedLookupID) {
                    selectLookup(SampleData.lookupEntries[0].id, recordHistory: false)
                }
                if historyLookupIDs.isEmpty {
                    historyLookupIDs = [selectedLookupID]
                }
                importStatus = "Local dictionary reset to built-in seed entries."
                dictionaryWorkPhase = .idle
            } catch {
                importStatus = "Reset failed: \(error.localizedDescription)"
                dictionaryWorkPhase = .idle
            }
        }
    }

    private static func entry(for id: String) -> LookupEntry? {
        SampleData.lookupEntries.first { $0.id == id }
    }

    private func cache(_ entry: LookupEntry) {
        entriesByID[entry.id] = entry
    }

    private func applyLookupMatch(_ match: LookupMatch, recordHistory: Bool = true) {
        selectedLookupID = match.entry.id
        submittedQuery = match.requestedQuery
        lookupPhase = .result(match)

        guard recordHistory, saveReadingHistory else { return }
        historyLookupIDs.removeAll { $0 == match.entry.id }
        historyLookupIDs.insert(match.entry.id, at: 0)
        historyLookupIDs = Array(historyLookupIDs.prefix(12))
    }

    private func rehydratePersistedLookups() {
        let ids = Array(Set(savedLookupIDs).union(historyLookupIDs).union([selectedLookupID]))
            .filter { entriesByID[$0] == nil }
        guard !ids.isEmpty else { return }

        Task {
            let entries = await Task.detached(priority: .userInitiated) {
                (try? SQLiteDictionaryIndex().entries(withIDs: ids)) ?? []
            }.value

            guard !entries.isEmpty else { return }
            entries.forEach(cache)

            if entriesByID[selectedLookupID] == nil, let firstSavedID = savedLookupIDs.first(where: { entriesByID[$0] != nil }) {
                selectLookup(firstSavedID, recordHistory: false)
            } else if let selected = entriesByID[selectedLookupID] {
                submittedQuery = selected.query
                lookupPhase = .result(.exact(entry: selected))
            }
        }
    }

    func applyAppearance() {
        guard NSApp != nil else { return }
        switch themeMode {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func persist() {
        let snapshot = Snapshot(
            selectedLookupID: selectedLookupID,
            historyLookupIDs: historyLookupIDs,
            savedLookupIDs: Array(savedLookupIDs),
            savedWordMetadata: savedWordMetadata,
            useLocalDictionaryFirst: useLocalDictionaryFirst,
            explainSelectedContext: explainSelectedContext,
            saveReadingHistory: saveReadingHistory,
            shareDiagnostics: shareDiagnostics,
            language: language,
            quickLookupShortcut: quickLookupShortcut,
            saveWordShortcut: saveWordShortcut,
            resetDictionaryShortcut: resetDictionaryShortcut,
            menuBarLookupShortcut: menuBarLookupShortcut,
            selectedTextLookupShortcut: selectedTextLookupShortcut,
            ocrLookupShortcut: ocrLookupShortcut,
            webSelectionTriggerMode: webSelectionTriggerMode,
            selectedCLIProvider: selectedCLIProvider,
            contextExplanationHotkey: contextExplanationHotkey,
            importedDictionaries: importedDictionaries,
            speechAccent: speechAccent,
            autoPronounceOnLookup: autoPronounceOnLookup,
            clipboardAutoLookup: clipboardAutoLookup,
            dictionaryOrder: dictionaryOrder,
            dailyStats: dailyStats,
            themeMode: themeMode
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: key)
        }
    }

    private static func isKnownLookup(_ id: String) -> Bool {
        SampleData.lookupEntries.contains { $0.id == id }
    }

    private func reconcileSavedMetadata() {
        savedWordMetadata = savedWordMetadata.filter { savedLookupIDs.contains($0.key) }
        for id in savedLookupIDs where savedWordMetadata[id] == nil {
            savedWordMetadata[id] = .fresh()
        }
    }

    private func ensureSavedMetadata(for id: String) {
        if savedWordMetadata[id] == nil {
            savedWordMetadata[id] = .fresh()
        }
    }

    private static let csvDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static func csvEscape(_ value: String) -> String {
        let normalized = value.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        if normalized.contains(",") || normalized.contains("\"") || normalized.contains("\n") {
            return "\"\(normalized.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return normalized
    }

    private func rememberImportedDictionary(fileName: String, entries: [LookupEntry]) {
        let format = Self.dictionaryFormat(for: fileName, entries: entries)
        let dictionary = ImportedDictionary(
            id: "\(fileName)-\(format)",
            name: fileName,
            format: format,
            entryCount: entries.count,
            importedAt: Date()
        )
        importedDictionaries.removeAll { $0.id == dictionary.id }
        importedDictionaries.insert(dictionary, at: 0)
        importedDictionaries = Array(importedDictionaries.prefix(8))
    }

    private static func dictionaryFormat(for fileName: String, entries: [LookupEntry]) -> String {
        let pathExtension = (fileName as NSString).pathExtension.lowercased()
        if pathExtension == "csv" {
            return entries.first?.sourceLabel.isEmpty == false ? entries.first?.sourceLabel ?? "CSV" : "CSV"
        }
        if pathExtension == "u8" || pathExtension == "txt" {
            return "CC-CEDICT"
        }
        if pathExtension == "json" {
            return "LexiLens JSON"
        }
        return "Dictionary"
    }
}

private struct Snapshot: Codable {
    let selectedLookupID: String
    let historyLookupIDs: [String]
    let savedLookupIDs: [String]
    let savedWordMetadata: [String: SavedWordMetadata]
    let useLocalDictionaryFirst: Bool
    let explainSelectedContext: Bool
    let saveReadingHistory: Bool
    let shareDiagnostics: Bool
    let language: AppLanguage
    let quickLookupShortcut: AppShortcut
    let saveWordShortcut: AppShortcut
    let resetDictionaryShortcut: AppShortcut
    let menuBarLookupShortcut: AppShortcut
    let selectedTextLookupShortcut: AppShortcut
    let ocrLookupShortcut: AppShortcut
    let webSelectionTriggerMode: WebSelectionTriggerMode
    let selectedCLIProvider: CLIProviderKind?
    let contextExplanationHotkey: String
    let importedDictionaries: [ImportedDictionary]
    let speechAccent: SpeechAccent?
    let autoPronounceOnLookup: Bool?
    let clipboardAutoLookup: Bool?
    let dictionaryOrder: [DictionarySourceKind]?
    let dailyStats: [String: DailyLearningRecord]?
    let themeMode: AppThemeMode?

    private enum CodingKeys: String, CodingKey {
        case selectedLookupID
        case historyLookupIDs
        case savedLookupIDs
        case savedWordMetadata
        case useLocalDictionaryFirst
        case explainSelectedContext
        case saveReadingHistory
        case shareDiagnostics
        case language
        case quickLookupShortcut
        case saveWordShortcut
        case resetDictionaryShortcut
        case menuBarLookupShortcut
        case selectedTextLookupShortcut
        case ocrLookupShortcut
        case webSelectionTriggerMode
        case selectedCLIProvider
        case contextExplanationHotkey
        case importedDictionaries
        case speechAccent
        case autoPronounceOnLookup
        case clipboardAutoLookup
        case dictionaryOrder
        case dailyStats
        case themeMode
    }

    init(
        selectedLookupID: String,
        historyLookupIDs: [String],
        savedLookupIDs: [String],
        savedWordMetadata: [String: SavedWordMetadata],
        useLocalDictionaryFirst: Bool,
        explainSelectedContext: Bool,
        saveReadingHistory: Bool,
        shareDiagnostics: Bool,
        language: AppLanguage,
        quickLookupShortcut: AppShortcut,
        saveWordShortcut: AppShortcut,
        resetDictionaryShortcut: AppShortcut,
        menuBarLookupShortcut: AppShortcut,
        selectedTextLookupShortcut: AppShortcut,
        ocrLookupShortcut: AppShortcut,
        webSelectionTriggerMode: WebSelectionTriggerMode,
        selectedCLIProvider: CLIProviderKind?,
        contextExplanationHotkey: String,
        importedDictionaries: [ImportedDictionary],
        speechAccent: SpeechAccent,
        autoPronounceOnLookup: Bool,
        clipboardAutoLookup: Bool,
        dictionaryOrder: [DictionarySourceKind],
        dailyStats: [String: DailyLearningRecord],
        themeMode: AppThemeMode
    ) {
        self.selectedLookupID = selectedLookupID
        self.historyLookupIDs = historyLookupIDs
        self.savedLookupIDs = savedLookupIDs
        self.savedWordMetadata = savedWordMetadata
        self.useLocalDictionaryFirst = useLocalDictionaryFirst
        self.explainSelectedContext = explainSelectedContext
        self.saveReadingHistory = saveReadingHistory
        self.shareDiagnostics = shareDiagnostics
        self.language = language
        self.quickLookupShortcut = quickLookupShortcut
        self.saveWordShortcut = saveWordShortcut
        self.resetDictionaryShortcut = resetDictionaryShortcut
        self.menuBarLookupShortcut = menuBarLookupShortcut
        self.selectedTextLookupShortcut = selectedTextLookupShortcut
        self.ocrLookupShortcut = ocrLookupShortcut
        self.webSelectionTriggerMode = webSelectionTriggerMode
        self.selectedCLIProvider = selectedCLIProvider
        self.contextExplanationHotkey = contextExplanationHotkey
        self.importedDictionaries = importedDictionaries
        self.speechAccent = speechAccent
        self.autoPronounceOnLookup = autoPronounceOnLookup
        self.clipboardAutoLookup = clipboardAutoLookup
        self.dictionaryOrder = dictionaryOrder
        self.dailyStats = dailyStats
        self.themeMode = themeMode
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        selectedLookupID = try container.decode(String.self, forKey: .selectedLookupID)
        historyLookupIDs = try container.decode([String].self, forKey: .historyLookupIDs)
        savedLookupIDs = try container.decode([String].self, forKey: .savedLookupIDs)
        savedWordMetadata = try container.decodeIfPresent([String: SavedWordMetadata].self, forKey: .savedWordMetadata) ?? [:]
        useLocalDictionaryFirst = try container.decode(Bool.self, forKey: .useLocalDictionaryFirst)
        explainSelectedContext = try container.decode(Bool.self, forKey: .explainSelectedContext)
        saveReadingHistory = try container.decode(Bool.self, forKey: .saveReadingHistory)
        shareDiagnostics = try container.decode(Bool.self, forKey: .shareDiagnostics)
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .english
        quickLookupShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .quickLookupShortcut) ?? .commandL
        saveWordShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .saveWordShortcut) ?? .commandShiftS
        resetDictionaryShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .resetDictionaryShortcut) ?? .commandR
        menuBarLookupShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .menuBarLookupShortcut) ?? .commandOptionSpace
        selectedTextLookupShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .selectedTextLookupShortcut) ?? .controlOptionSpace
        ocrLookupShortcut = try container.decodeIfPresent(AppShortcut.self, forKey: .ocrLookupShortcut) ?? .controlOptionO
        webSelectionTriggerMode = try container.decodeIfPresent(WebSelectionTriggerMode.self, forKey: .webSelectionTriggerMode) ?? .automatic
        selectedCLIProvider = try container.decodeIfPresent(CLIProviderKind.self, forKey: .selectedCLIProvider)
        contextExplanationHotkey = try container.decodeIfPresent(String.self, forKey: .contextExplanationHotkey) ?? ContextExplanationHotkey.default
        importedDictionaries = try container.decodeIfPresent([ImportedDictionary].self, forKey: .importedDictionaries) ?? []
        speechAccent = try container.decodeIfPresent(SpeechAccent.self, forKey: .speechAccent)
        autoPronounceOnLookup = try container.decodeIfPresent(Bool.self, forKey: .autoPronounceOnLookup)
        clipboardAutoLookup = try container.decodeIfPresent(Bool.self, forKey: .clipboardAutoLookup)
        dictionaryOrder = try container.decodeIfPresent([DictionarySourceKind].self, forKey: .dictionaryOrder)
        dailyStats = try container.decodeIfPresent([String: DailyLearningRecord].self, forKey: .dailyStats)
        themeMode = try container.decodeIfPresent(AppThemeMode.self, forKey: .themeMode)
    }
}
