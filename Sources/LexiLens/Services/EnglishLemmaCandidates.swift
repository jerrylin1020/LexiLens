import Foundation

enum EnglishLemmaCandidates {
    private static let irregularForms: [String: [String]] = [
        "better": ["good", "well"],
        "best": ["good", "well"],
        "worse": ["bad"],
        "worst": ["bad"],
        "children": ["child"],
        "people": ["person"],
        "men": ["man"],
        "women": ["woman"],
        "teeth": ["tooth"],
        "feet": ["foot"],
        "mice": ["mouse"],
        "geese": ["goose"],
        "went": ["go"],
        "gone": ["go"],
        "did": ["do"],
        "done": ["do"],
        "was": ["be"],
        "were": ["be"],
        "been": ["be"],
        "had": ["have"],
        "has": ["have"],
        "made": ["make"],
        "took": ["take"],
        "taken": ["take"],
        "gave": ["give"],
        "given": ["give"],
        "saw": ["see"],
        "seen": ["see"],
        "bought": ["buy"],
        "brought": ["bring"],
        "thought": ["think"],
        "taught": ["teach"],
        "ran": ["run"],
        "ate": ["eat"],
        "eaten": ["eat"],
        "wrote": ["write"],
        "written": ["write"],
        "spoke": ["speak"],
        "spoken": ["speak"]
    ]

    static func candidates(for query: String) -> [String] {
        let normalized = normalize(query)
        guard normalized.count >= 3, normalized.rangeOfCharacter(from: CharacterSet.letters.inverted) == nil else {
            return []
        }

        var candidates: [String] = []
        var seen = Set<String>()

        func append(_ value: String) {
            let candidate = normalize(value)
            guard candidate != normalized, candidate.count >= 2, !seen.contains(candidate) else { return }
            seen.insert(candidate)
            candidates.append(candidate)
        }

        irregularForms[normalized]?.forEach(append)

        if normalized.hasSuffix("ies"), normalized.count > 4 {
            append(String(normalized.dropLast(3)) + "y")
        }

        if normalized.hasSuffix("ves"), normalized.count > 4 {
            append(String(normalized.dropLast(3)) + "f")
            append(String(normalized.dropLast(3)) + "fe")
        }

        if normalized.hasSuffix("ing"), normalized.count > 5 {
            let stem = String(normalized.dropLast(3))
            append(stem)
            if !stem.hasSuffix("y") {
                append(stem + "e")
            }
            append(removeDoubledFinalConsonant(stem))
        }

        if normalized.hasSuffix("ied"), normalized.count > 4 {
            append(String(normalized.dropLast(3)) + "y")
        }

        if normalized.hasSuffix("ed"), normalized.count > 4 {
            let stem = String(normalized.dropLast(2))
            append(stem)
            append(stem + "e")
            append(removeDoubledFinalConsonant(stem))
        }

        if normalized.hasSuffix("er"), normalized.count > 4 {
            let stem = String(normalized.dropLast(2))
            append(stem)
            append(stem + "e")
            append(removeDoubledFinalConsonant(stem))
        }

        if normalized.hasSuffix("est"), normalized.count > 5 {
            let stem = String(normalized.dropLast(3))
            append(stem)
            append(stem + "e")
            append(removeDoubledFinalConsonant(stem))
        }

        if normalized.hasSuffix("es"), normalized.count > 4 {
            append(String(normalized.dropLast(2)))
        }

        if normalized.hasSuffix("s"), normalized.count > 3, !normalized.hasSuffix("ss") {
            append(String(normalized.dropLast()))
        }

        return candidates
    }

    private static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }

    private static func removeDoubledFinalConsonant(_ value: String) -> String {
        guard value.count >= 2 else { return value }
        let characters = Array(value)
        guard characters[characters.count - 1] == characters[characters.count - 2] else { return value }
        return String(characters.dropLast())
    }
}
