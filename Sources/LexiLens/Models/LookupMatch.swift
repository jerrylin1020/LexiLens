import Foundation

enum LookupMatchType: String, Encodable, Equatable, Sendable {
    case exact
    case lemma
    case fuzzy
}

struct LookupMatch: Equatable, Sendable {
    let requestedQuery: String
    let entry: LookupEntry
    let matchType: LookupMatchType

    var matchedQuery: String {
        entry.query
    }

    var showsMatchedQueryNotice: Bool {
        matchType != .exact && Self.normalized(requestedQuery) != Self.normalized(matchedQuery)
    }

    static func exact(entry: LookupEntry) -> LookupMatch {
        LookupMatch(requestedQuery: entry.query, entry: entry, matchType: .exact)
    }

    static func normalized(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }
}
