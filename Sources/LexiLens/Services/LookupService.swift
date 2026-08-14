import Foundation

protocol LookupService: Sendable {
    func lookup(_ query: String) async -> LookupResult
    func suggestions(matching query: String, limit: Int) async -> [LookupEntry]
}

enum LookupResult: Equatable {
    case found(LookupMatch)
    case notFound(String)
}

struct MockLookupService: LookupService {
    private let delay: Duration

    init(delay: Duration = .milliseconds(280)) {
        self.delay = delay
    }

    func lookup(_ query: String) async -> LookupResult {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else {
            return .notFound(query)
        }

        try? await Task.sleep(for: delay)

        if let exact = SampleData.lookupEntries.first(where: { $0.query.lowercased() == normalized }) {
            return .found(LookupMatch(requestedQuery: query, entry: exact, matchType: .exact))
        }

        if let partial = SampleData.lookupEntries.first(where: {
            $0.query.lowercased().contains(normalized) || normalized.contains($0.query.lowercased())
        }) {
            return .found(LookupMatch(requestedQuery: query, entry: partial, matchType: .fuzzy))
        }

        return .notFound(query)
    }

    func suggestions(matching query: String, limit: Int = 8) async -> [LookupEntry] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return [] }

        try? await Task.sleep(for: .milliseconds(80))
        return SampleData.lookupEntries
            .filter { $0.query.lowercased().hasPrefix(normalized) }
            .prefix(limit)
            .map { $0 }
    }
}

struct IndexedLookupService: LookupService {
    private let index: DictionaryIndex
    private let delay: Duration

    init(index: DictionaryIndex = Self.defaultIndex(), delay: Duration = .milliseconds(180)) {
        self.index = index
        self.delay = delay
    }

    func lookup(_ query: String) async -> LookupResult {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else {
            return .notFound(query)
        }

        // 1. Primary: macOS System Built-in Dictionary (譯典通, New Oxford, etc.)
        if let systemEntry = SystemDictionaryService.shared.lookup(normalized) {
            return .found(LookupMatch(requestedQuery: query, entry: systemEntry, matchType: .exact))
        }

        try? await Task.sleep(for: delay)

        // 2. Fallback: SQLite local index (ECDICT, CC-CEDICT, custom JSON)
        if let match = index.match(matching: normalized) {
            return .found(match)
        }

        return .notFound(query)
    }

    func suggestions(matching query: String, limit: Int = 8) async -> [LookupEntry] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return [] }

        try? await Task.sleep(for: .milliseconds(60))
        return index.suggestions(matching: normalized, limit: limit)
    }

    private static func defaultIndex() -> DictionaryIndex {
        do {
            return try SQLiteDictionaryIndex()
        } catch {
            return InMemoryDictionaryIndex.seeded()
        }
    }
}
