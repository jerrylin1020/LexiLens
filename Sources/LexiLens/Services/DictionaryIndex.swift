import Foundation

protocol DictionaryIndex: Sendable {
    func entry(matching query: String) -> LookupEntry?
    func suggestions(matching query: String, limit: Int) -> [LookupEntry]
}

struct InMemoryDictionaryIndex: DictionaryIndex {
    private let entries: [LookupEntry]

    init(entries: [LookupEntry]) {
        self.entries = entries
    }

    static func seeded() -> InMemoryDictionaryIndex {
        InMemoryDictionaryIndex(entries: SampleData.lookupEntries)
    }

    func entry(matching query: String) -> LookupEntry? {
        let normalized = normalize(query)
        guard !normalized.isEmpty else { return nil }

        if let exact = entries.first(where: { normalize($0.query) == normalized }) {
            return exact
        }

        for candidate in EnglishLemmaCandidates.candidates(for: normalized) {
            if let lemmaMatch = entries.first(where: { normalize($0.query) == candidate }) {
                return lemmaMatch
            }
        }

        return entries.first {
            let candidate = normalize($0.query)
            return candidate.contains(normalized) || normalized.contains(candidate)
        }
    }

    func suggestions(matching query: String, limit: Int = 8) -> [LookupEntry] {
        let normalized = normalize(query)
        guard !normalized.isEmpty else { return [] }

        return entries
            .filter { normalize($0.query).hasPrefix(normalized) }
            .prefix(limit)
            .map { $0 }
    }

    private func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }
}
