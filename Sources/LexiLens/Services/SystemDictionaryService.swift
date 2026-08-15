import Foundation
@preconcurrency import CoreServices

@_silgen_name("DCSCopyAvailableDictionaries")
private func DCSCopyAvailableDictionaries() -> Unmanaged<CFSet>?

@_silgen_name("DCSDictionaryGetName")
private func DCSDictionaryGetName(_ dictionary: DCSDictionary) -> Unmanaged<CFString>?

final class SystemDictionaryService: @unchecked Sendable {
    static let shared = SystemDictionaryService()

    private let prioritizedDictionaries: [(name: String, dict: DCSDictionary)]

    init() {
        guard let unmanagedDicts = DCSCopyAvailableDictionaries() else {
            self.prioritizedDictionaries = []
            return
        }

        let dictSet = unmanagedDicts.takeRetainedValue() as Set<NSObject>
        var loaded: [(name: String, dict: DCSDictionary)] = []

        for item in dictSet {
            let dict = item as! DCSDictionary
            let name = DCSDictionaryGetName(dict)?.takeRetainedValue() as String? ?? ""
            if !name.isEmpty {
                loaded.append((name: name, dict: dict))
            }
        }

        // Sort dictionaries by priority for English-Chinese learners
        self.prioritizedDictionaries = loaded.sorted { a, b in
            Self.priorityScore(for: a.name) > Self.priorityScore(for: b.name)
        }
    }

    private static func priorityScore(for name: String) -> Int {
        // Exclude foreign language dictionaries that happen to have "Oxford" or other terms in name
        let excludedLanguages = [
            "Malayalam", "Telugu", "Hindi", "Urdu", "Russian", "Greek", "Kazakh",
            "Arabic", "Thai", "Assamese", "Marathi", "Gujarati", "Punjabi", "Nepali",
            "Kannada", "Odia", "Sanskrit", "Tamil", "Bengali", "Turkish", "Spanish",
            "French", "German", "Italian", "Portuguese", "Polish", "Indonesian",
            "Malay", "Dansk", "Norsk", "Hebrew", "Vietnamese", "Japanese", "Korean",
            "Dizionario", "Diccionari", "Dicionário", "Ordbog", "Slovník", "Lạc Việt"
        ]
        for lang in excludedLanguages {
            if name.localizedCaseInsensitiveContains(lang) {
                return -1
            }
        }

        // High priority: Traditional Chinese / English bilingual dictionaries
        if name.contains("譯典通") || name.contains("Dr.eye") { return 100 }
        if name.contains("Traditional Chinese") && name.contains("English") { return 95 }
        if name.contains("牛津英漢") || name.contains("牛津英汉") || name.contains("Oxford Chinese") { return 90 }
        if name.contains("漢英") || name.contains("英漢") || name.contains("英汉") || name.contains("汉英") { return 85 }

        // Medium priority: Prestigious English monolingual dictionaries
        if name == "New Oxford American Dictionary" { return 70 }
        if name == "Oxford Dictionary of English" { return 65 }
        if name.contains("Oxford American Writer’s Thesaurus") || name.contains("Oxford Thesaurus of English") { return 55 }
        if name.contains("五南") || name.contains("國語") || name.contains("規範詞典") { return 40 }

        // Lower priority: Wikipedia
        if name.contains("維基百科") || name.contains("Wikipedia") { return 10 }
        return -1
    }

    var availableDictionaryNames: [String] {
        prioritizedDictionaries.map(\.name)
    }

    func lookup(_ query: String) -> LookupEntry? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Generate prioritized candidate variations to ensure inflections, plurals,
        // capitalizations, and verb forms reliably hit macOS dictionary
        var candidates: [String] = [trimmed]
        let lower = trimmed.lowercased()
        if lower != trimmed {
            candidates.append(lower)
        }
        let cap = trimmed.capitalized
        if cap != trimmed && cap != lower {
            candidates.append(cap)
        }

        for lemma in EnglishLemmaCandidates.candidates(for: trimmed) {
            if !candidates.contains(lemma) {
                candidates.append(lemma)
            }
        }

        for candidate in candidates {
            for item in prioritizedDictionaries {
                if let defRef = DCSCopyTextDefinition(item.dict, candidate as CFString, CFRangeMake(0, candidate.utf16.count)) {
                    let rawText = defRef.takeRetainedValue() as String
                    if let entry = parse(rawText: rawText, query: trimmed, sourceName: item.name) {
                        return entry
                    }
                }
            }
        }

        return nil
    }

    func parse(rawText: String, query: String, sourceName: String) -> LookupEntry? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var phonetic = ""
        var translation = ""
        var definition = ""
        var partOfSpeech = "word"
        var examples: [LookupExample] = []

        // Extract phonetic (e.g. | 美 ˌsɛrǝnˈdɪpǝtɪ | 英 ˌsеrǝnˈdipǝti | or | ˌserənˈdipədē |)
        if let barRange = trimmed.range(of: #"\|[^|]+\|"#, options: .regularExpression) {
            let match = String(trimmed[barRange])
            phonetic = match.trimmingCharacters(in: CharacterSet(charactersIn: "| ")).replacingOccurrences(of: "\n", with: " ")
        } else if let slashRange = trimmed.range(of: #"/[^/\n]{2,40}/"#, options: .regularExpression) {
            phonetic = String(trimmed[slashRange])
        }

        // Clean up body lines
        let lines = trimmed.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // Find primary definition & translation
        var contentLines: [String] = []
        for line in lines {
            // Extract examples starting with ▸ or •
            if line.hasPrefix("▸") || line.hasPrefix("•") {
                let cleanLine = line.replacingOccurrences(of: "▸", with: "")
                    .replacingOccurrences(of: "•", with: "")
                    .trimmingCharacters(in: .whitespaces)
                let parts = cleanLine.components(separatedBy: ".")
                if parts.count >= 2 {
                    examples.append(LookupExample(english: parts[0] + ".", chinese: parts.dropFirst().joined(separator: ".").trimmingCharacters(in: .whitespaces)))
                } else {
                    examples.append(LookupExample(english: cleanLine, chinese: ""))
                }
            } else {
                contentLines.append(line)
            }
        }

        if contentLines.isEmpty {
            contentLines = [trimmed]
        }

        // Determine Part of Speech
        let posCandidates = ["n.", "v.", "vt.", "vi.", "adj.", "adv.", "ph.", "prep.", "conj.", "pron.", "noun", "verb", "adjective", "adverb", "phrase"]
        for line in contentLines {
            for pos in posCandidates {
                if line.contains(" " + pos + " ") || line.hasPrefix(pos + " ") || line.contains(" " + pos) {
                    partOfSpeech = pos.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    break
                }
            }
            if partOfSpeech != "word" { break }
        }

        // Determine Translation & Definition
        let joinedContent = contentLines.joined(separator: "\n")
        definition = joinedContent

        // Extract clean primary translation
        var rawTranslation = ""
        var candidateTranslationLines: [String] = []
        for line in contentLines {
            var stripped = line.replacingOccurrences(of: #"\|[^|]+\|"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            if stripped.lowercased().hasPrefix(query.lowercased()) {
                stripped = String(stripped.dropFirst(query.count)).trimmingCharacters(in: .whitespaces)
            }
            if !stripped.isEmpty && stripped.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
                candidateTranslationLines.append(stripped)
            }
        }

        if let primary = candidateTranslationLines.first {
            rawTranslation = primary
        } else if let firstMeaningful = contentLines.first(where: { !$0.isEmpty && $0.lowercased() != query.lowercased() }) {
            rawTranslation = firstMeaningful
        } else {
            rawTranslation = contentLines.first ?? trimmed
        }

        translation = Self.cleanSummaryTranslation(rawTranslation, query: query)

        let shortSourceName = sourceName
            .replacingOccurrences(of: "Dictionaries", with: "")
            .replacingOccurrences(of: "Dictionary", with: "")
            .trimmingCharacters(in: .whitespaces)

        let tradTranslation = SimplifiedToTraditionalConverter.convert(translation)
        let tradDefinition = SimplifiedToTraditionalConverter.convert(definition)
        let tradExamples = (examples.isEmpty ? [
            LookupExample(english: "The term \"\(query)\" is widely used in this context.", chinese: "「\(query)」一詞在該語境中被廣泛使用。")
        ] : examples).map {
            LookupExample(english: $0.english, chinese: SimplifiedToTraditionalConverter.convert($0.chinese))
        }

        return LookupEntry(
            id: "system-\(query.lowercased())",
            query: query,
            phonetic: phonetic,
            partOfSpeech: partOfSpeech,
            translation: tradTranslation,
            definition: tradDefinition,
            contextMeaning: "在當前文章中作為 \(partOfSpeech) 使用",
            examples: tradExamples,
            sourceBadges: [
                SourceBadge(title: "macOS 系統字典"),
                SourceBadge(title: shortSourceName)
            ],
            sourceLabel: "macOS \(shortSourceName)"
        )
    }

    private static func cleanSummaryTranslation(_ text: String, query: String) -> String {
        var s = text.replacingOccurrences(of: #"\|[^|]+\|"#, with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\([^)]*(?:past|pp|present|plural)[^)]*\)"#, with: "", options: .regularExpression)
        for pos in ["vt.", "vi.", "n.", "adj.", "adv.", "prep.", "conj.", "pron.", "ph.", "noun", "verb", "adjective"] {
            s = s.replacingOccurrences(of: " \(pos) ", with: " ")
            if s.hasPrefix(pos + " ") { s = String(s.dropFirst(pos.count + 1)) }
        }
        if s.lowercased().hasPrefix(query.lowercased()) {
            s = String(s.dropFirst(query.count)).trimmingCharacters(in: .whitespaces)
        }
        if let exampleIdx = s.range(of: "▸")?.lowerBound {
            s = String(s[..<exampleIdx])
        }
        s = s.replacingOccurrences(of: #"^\d+\s+"#, with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\s+\d+\s+"#, with: "；", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)

        let cleaned = s.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"；+"#, with: "；", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ；;,"))

        if cleaned.count > 80 {
            let prefix = cleaned.prefix(80)
            if let lastSemicolon = prefix.lastIndex(where: { "；;".contains($0) }) {
                return String(prefix[...lastSemicolon])
            }
            return String(prefix) + "…"
        }

        return cleaned.isEmpty ? text : cleaned
    }
}
