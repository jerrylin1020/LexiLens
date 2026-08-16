import AppKit
import Foundation
import Network

final class LocalLookupHTTPServer {
    private let port: NWEndpoint.Port = 17625
    private var listener: NWListener?
    private weak var store: LexiLensStore?

    func start(store: LexiLensStore? = nil) {
        if let store {
            self.store = store
        }
        guard listener == nil else { return }

        do {
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            let listener = try NWListener(using: parameters, on: port)
            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection)
            }
            listener.start(queue: .global(qos: .userInitiated))
            self.listener = listener
        } catch {
            NSLog("LexiLens local lookup server failed to start: \(error.localizedDescription)")
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInitiated))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self else {
                connection.cancel()
                return
            }

            let response = self.response(for: data)
            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func response(for data: Data?) -> Data {
        guard
            let data,
            let request = String(data: data, encoding: .utf8),
            let requestLine = request.components(separatedBy: "\r\n").first
        else {
            return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Invalid request"))
        }

        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET" else {
            return httpResponse(status: "405 Method Not Allowed", body: ErrorResponse(error: "Only GET is supported"))
        }

        let rawPath = String(parts[1])
        guard let components = URLComponents(string: "http://127.0.0.1\(rawPath)") else {
            return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Invalid URL"))
        }

        if rawPath.hasPrefix("/health") {
            return httpResponse(status: "200 OK", body: HealthResponse(ok: true, service: "LexiLens", version: "0.1.0"))
        }

        if rawPath.hasPrefix("/config") {
            let mode = UserDefaults.standard.string(forKey: LexiLensPreferences.webSelectionTriggerModeKey)
                .flatMap(WebSelectionTriggerMode.init(rawValue:)) ?? .automatic
            let explanationEnabled = UserDefaults.standard.object(forKey: LexiLensPreferences.contextExplanationEnabledKey) as? Bool ?? true
            let hotkey = ContextExplanationHotkey.normalize(
                UserDefaults.standard.string(forKey: LexiLensPreferences.contextExplanationHotkeyKey)
            )
            let autoPronounce = UserDefaults.standard.bool(forKey: LexiLensPreferences.autoPronounceOnLookupKey)
            return httpResponse(status: "200 OK", body: ConfigResponse(
                webSelectionTriggerMode: mode.rawValue,
                contextExplanationEnabled: explanationEnabled,
                contextExplanationHotkey: hotkey,
                autoPronounceOnLookup: autoPronounce
            ))
        }

        if rawPath.hasPrefix("/extension-ping") {
            let version = components.queryItems?.first(where: { $0.name == "version" })?.value
            return extensionPingResponse(version: version)
        }

        if rawPath.hasPrefix("/suggestions") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return suggestionsResponse(for: text)
        }

        if rawPath.hasPrefix("/save") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return saveResponse(for: text)
        }

        if rawPath.hasPrefix("/unsave") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return unsaveResponse(for: text)
        }

        if rawPath.hasPrefix("/speak") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return speakResponse(for: text)
        }

        if rawPath.hasPrefix("/open") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return openResponse(for: text)
        }

        if rawPath.hasPrefix("/sync") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return syncResponse(for: text)
        }

        if rawPath.hasPrefix("/explain") {
            let word = components.queryItems?.first(where: { $0.name == "word" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let sentence = components.queryItems?.first(where: { $0.name == "sentence" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let word, !word.isEmpty, let sentence, !sentence.isEmpty else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing word or sentence"))
            }
            return explainResponse(word: word, sentence: sentence)
        }

        if rawPath.hasPrefix("/translate-fast") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return fastTranslateResponse(for: text)
        }

        if rawPath.hasPrefix("/translate") {
            guard let text = queryText(from: components) else {
                return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
            }
            return translateResponse(for: text)
        }

        guard rawPath.hasPrefix("/lookup") else {
            return httpResponse(status: "404 Not Found", body: ErrorResponse(error: "Unknown endpoint"))
        }

        guard let text = queryText(from: components) else {
            return httpResponse(status: "400 Bad Request", body: ErrorResponse(error: "Missing text"))
        }

        return lookupResponse(for: text)
    }

    private func queryText(from components: URLComponents) -> String? {
        let text = components.queryItems?.first(where: { $0.name == "text" })?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text?.isEmpty == false ? text : nil
    }

    private func lookupResponse(for text: String) -> Data {
        syncMenuBarLookup(for: text)

        // 1. Primary: macOS System Built-in Dictionary
        if let systemEntry = SystemDictionaryService.shared.lookup(text) {
            let match = LookupMatch(requestedQuery: text, entry: systemEntry, matchType: .exact)
            let saved = isSavedLookup(id: systemEntry.id)
            return httpResponse(status: "200 OK", body: LookupResponse(match: match, saved: saved))
        }

        // 2. Fallback: Local SQLite Index
        do {
            let index = try SQLiteDictionaryIndex()
            guard let match = index.match(matching: text) else {
                return httpResponse(status: "404 Not Found", body: LookupResponse.notFound(query: text))
            }

            let saved = isSavedLookup(id: match.entry.id)
            return httpResponse(status: "200 OK", body: LookupResponse(match: match, saved: saved))
        } catch {
            return httpResponse(status: "500 Internal Server Error", body: ErrorResponse(error: error.localizedDescription))
        }
    }

    private func isSavedLookup(id: String) -> Bool {
        guard let store else { return false }

        let semaphore = DispatchSemaphore(value: 0)
        var saved = false
        Task { @MainActor in
            saved = store.savedLookupIDs.contains(id)
            semaphore.signal()
        }

        _ = semaphore.wait(timeout: .now() + 1)
        return saved
    }

    private func extensionPingResponse(version: String?) -> Data {
        guard let store else {
            return httpResponse(status: "503 Service Unavailable", body: ExtensionPingResponse(ok: false))
        }

        Task { @MainActor in
            store.markChromeExtensionPing(version: version)
        }

        return httpResponse(status: "200 OK", body: ExtensionPingResponse(ok: true))
    }

    private func suggestionsResponse(for text: String) -> Data {
        do {
            let index = try SQLiteDictionaryIndex()
            let suggestions = index.suggestions(matching: text, limit: 6).map(SuggestionResponse.init(entry:))
            return httpResponse(status: "200 OK", body: SuggestionsResponse(query: text, suggestions: suggestions))
        } catch {
            return httpResponse(status: "500 Internal Server Error", body: ErrorResponse(error: error.localizedDescription))
        }
    }

    private func saveResponse(for text: String) -> Data {
        guard let store else {
            return httpResponse(status: "503 Service Unavailable", body: SaveResponse(saved: false, query: text))
        }

        let semaphore = DispatchSemaphore(value: 0)
        var saved = false
        Task { @MainActor in
            saved = await store.saveLookupText(text)
            semaphore.signal()
        }

        _ = semaphore.wait(timeout: .now() + 3)
        return httpResponse(status: saved ? "200 OK" : "404 Not Found", body: SaveResponse(saved: saved, query: text))
    }

    private func unsaveResponse(for text: String) -> Data {
        guard let store else {
            return httpResponse(status: "503 Service Unavailable", body: SaveResponse(saved: true, query: text))
        }

        let semaphore = DispatchSemaphore(value: 0)
        var removed = false
        Task { @MainActor in
            removed = await store.removeSavedText(text)
            semaphore.signal()
        }

        _ = semaphore.wait(timeout: .now() + 3)
        return httpResponse(status: removed ? "200 OK" : "404 Not Found", body: SaveResponse(saved: !removed, query: text))
    }

    private func speakResponse(for text: String) -> Data {
        Task { @MainActor in
            store?.playPronunciation(for: text)
        }
        return httpResponse(status: "200 OK", body: SpeakResponse(spoken: true, query: text))
    }

    private func openResponse(for text: String) -> Data {
        guard let store else {
            return httpResponse(status: "503 Service Unavailable", body: OpenResponse(opened: false, query: text))
        }

        Task { @MainActor in
            NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
            store.menuBarQuery = text
            store.menuBarMessage = nil
            store.performLookup(text)
            Self.focusMainWindow()
        }

        return httpResponse(status: "200 OK", body: OpenResponse(opened: true, query: text))
    }

    private func syncResponse(for text: String) -> Data {
        guard store != nil else {
            return httpResponse(status: "503 Service Unavailable", body: SyncResponse(synced: false, query: text))
        }

        syncMenuBarLookup(for: text)

        return httpResponse(status: "200 OK", body: SyncResponse(synced: true, query: text))
    }

    private func explainResponse(word: String, sentence: String) -> Data {
        guard
            let raw = UserDefaults.standard.string(forKey: LexiLensPreferences.selectedCLIProviderKey),
            let kind = CLIProviderKind(rawValue: raw),
            let path = CLIDetector().locate(kind)
        else {
            return httpResponse(status: "200 OK", body: ExplainResponse(status: "unavailable", explanation: nil))
        }

        let provider: CLIProvider
        switch kind {
        case .antigravity: provider = AntigravityProvider()
        case .claudeCode: provider = ClaudeCodeProvider()
        case .codex: provider = CodexProvider()
        }

        let service = ContextExplanationService(
            provider: provider,
            runner: SubprocessRunner(),
            executablePath: path
        )

        let semaphore = DispatchSemaphore(value: 0)
        // Default to .timedOut: if the 25s semaphore wait elapses without the
        // Task signalling, the explanation genuinely didn't return in time.
        var result: ContextExplanationResult = .timedOut
        Task {
            result = await service.explain(word: word, sentence: sentence)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 45)

        switch result {
        case .explained(let text):
            return httpResponse(status: "200 OK", body: ExplainResponse(status: "explained", explanation: text))
        case .timedOut:
            return httpResponse(status: "200 OK", body: ExplainResponse(status: "timedOut", explanation: nil))
        case .failed:
            return httpResponse(status: "200 OK", body: ExplainResponse(status: "failed", explanation: nil))
        case .unavailable:
            return httpResponse(status: "200 OK", body: ExplainResponse(status: "unavailable", explanation: nil))
        }
    }

    private func fastTranslateResponse(for text: String) -> Data {
        let semaphore = DispatchSemaphore(value: 0)
        var translated: String?
        Task {
            translated = await InstantTranslationService.shared.translate(passage: text)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 3)

        if let translated {
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "translated", provider: "即時快譯", translation: translated))
        } else {
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "failed", provider: "即時快譯", translation: nil))
        }
    }

    private func translateResponse(for text: String) -> Data {
        guard
            let raw = UserDefaults.standard.string(forKey: LexiLensPreferences.selectedCLIProviderKey),
            let kind = CLIProviderKind(rawValue: raw),
            let path = CLIDetector().locate(kind)
        else {
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "unavailable", provider: nil, translation: nil))
        }

        let provider: CLIProvider
        switch kind {
        case .antigravity: provider = AntigravityProvider()
        case .claudeCode: provider = ClaudeCodeProvider()
        case .codex: provider = CodexProvider()
        }

        let service = ContextExplanationService(
            provider: provider,
            runner: SubprocessRunner(),
            executablePath: path
        )

        let semaphore = DispatchSemaphore(value: 0)
        var result: ContextExplanationResult = .timedOut
        Task {
            result = await service.translate(passage: text)
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 45)

        switch result {
        case .explained(let translatedText):
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "translated", provider: kind.displayName, translation: translatedText))
        case .timedOut:
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "timedOut", provider: kind.displayName, translation: nil))
        case .failed:
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "failed", provider: kind.displayName, translation: nil))
        case .unavailable:
            return httpResponse(status: "200 OK", body: TranslateResponse(status: "unavailable", provider: nil, translation: nil))
        }
    }

    private func syncMenuBarLookup(for text: String) {
        guard let store else { return }
        Task { @MainActor in
            store.menuBarQuery = text
            store.menuBarMessage = nil
            store.performLookup(text)
        }
    }

    @MainActor
    private static func focusMainWindow() {
        NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
        let mainWindow = NSApp.windows.first { window in
            window.title == "LexiLens" || String(describing: type(of: window)).contains("SwiftUI")
        }
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func httpResponse<T: Encodable>(status: String, body: T) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let payload = (try? encoder.encode(body)) ?? Data(#"{"error":"Encoding failed"}"#.utf8)
        let header = """
        HTTP/1.1 \(status)\r
        Content-Type: application/json; charset=utf-8\r
        Access-Control-Allow-Origin: *\r
        Cache-Control: no-store\r
        Content-Length: \(payload.count)\r
        Connection: close\r
        \r

        """

        var response = Data(header.utf8)
        response.append(payload)
        return response
    }
}

private struct LookupResponse: Encodable {
    let found: Bool
    let query: String
    let requestedQuery: String
    let matchedQuery: String?
    let matchType: LookupMatchType?
    let translation: String?
    let definition: String?
    let phonetic: String?
    let partOfSpeech: String?
    let sourceLabel: String?
    let saved: Bool

    init(match: LookupMatch, saved: Bool) {
        let entry = match.entry
        found = true
        query = entry.query
        requestedQuery = match.requestedQuery
        matchedQuery = match.matchedQuery
        matchType = match.matchType
        translation = entry.translation
        definition = entry.definition
        phonetic = entry.phonetic
        partOfSpeech = entry.partOfSpeech
        sourceLabel = entry.sourceLabel
        self.saved = saved
    }

    static func notFound(query: String) -> LookupResponse {
        LookupResponse(
            found: false,
            query: query,
            requestedQuery: query,
            matchedQuery: nil,
            matchType: nil,
            translation: nil,
            definition: nil,
            phonetic: nil,
            partOfSpeech: nil,
            sourceLabel: nil,
            saved: false
        )
    }

    private init(
        found: Bool,
        query: String,
        requestedQuery: String,
        matchedQuery: String?,
        matchType: LookupMatchType?,
        translation: String?,
        definition: String?,
        phonetic: String?,
        partOfSpeech: String?,
        sourceLabel: String?,
        saved: Bool
    ) {
        self.found = found
        self.query = query
        self.requestedQuery = requestedQuery
        self.matchedQuery = matchedQuery
        self.matchType = matchType
        self.translation = translation
        self.definition = definition
        self.phonetic = phonetic
        self.partOfSpeech = partOfSpeech
        self.sourceLabel = sourceLabel
        self.saved = saved
    }
}

private struct ErrorResponse: Encodable {
    let error: String
}

private struct ConfigResponse: Encodable {
    let webSelectionTriggerMode: String
    let contextExplanationEnabled: Bool
    let contextExplanationHotkey: String
    let autoPronounceOnLookup: Bool
}

private struct ExtensionPingResponse: Encodable {
    let ok: Bool
}

private struct HealthResponse: Encodable {
    let ok: Bool
    let service: String
    let version: String
}

private struct SaveResponse: Encodable {
    let saved: Bool
    let query: String
}

private struct SpeakResponse: Encodable {
    let spoken: Bool
    let query: String
}

private struct OpenResponse: Encodable {
    let opened: Bool
    let query: String
}

private struct SyncResponse: Encodable {
    let synced: Bool
    let query: String
}

private struct SuggestionsResponse: Encodable {
    let query: String
    let suggestions: [SuggestionResponse]
}

private struct ExplainResponse: Encodable {
    let status: String      // explained | timedOut | failed | unavailable
    let explanation: String?
}

private struct TranslateResponse: Encodable {
    let status: String      // translated | timedOut | failed | unavailable
    let provider: String?
    let translation: String?
}

private struct SuggestionResponse: Encodable {
    let query: String
    let translation: String
    let sourceLabel: String

    init(entry: LookupEntry) {
        query = entry.query
        translation = entry.translation
        sourceLabel = entry.sourceLabel
    }
}
