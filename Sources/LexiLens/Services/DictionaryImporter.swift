import Foundation

struct DictionaryImporter {
    func entries(from url: URL) throws -> [LookupEntry] {
        let data = try Data(contentsOf: url)
        if let rows = try? JSONDecoder().decode([ImportedDictionaryEntry].self, from: data) {
            return rows.map(\.lookupEntry)
        }

        guard let text = String(data: data, encoding: .utf8) else {
            throw DictionaryImportError.unsupportedEncoding
        }

        let csvEntries = parseECDICTCSV(text)
        if !csvEntries.isEmpty {
            return csvEntries
        }

        let cedictEntries = parseCEDICT(text)
        guard !cedictEntries.isEmpty else {
            throw DictionaryImportError.noEntries(formatHint(from: text))
        }
        return cedictEntries
    }

    private func parseECDICTCSV(_ text: String) -> [LookupEntry] {
        var lines = text.split(whereSeparator: \.isNewline).map(String.init)
        guard !lines.isEmpty else { return [] }

        let header = parseCSVLine(lines.removeFirst())
        let normalizedHeader = header.map(normalizeHeader)
        guard let wordIndex = normalizedHeader.firstIndex(of: "word") else { return [] }

        let phoneticIndex = normalizedHeader.firstIndex(of: "phonetic")
        let translationIndex = normalizedHeader.firstIndex(of: "translation")
        let definitionIndex = normalizedHeader.firstIndex(of: "definition")

        return lines.compactMap { line in
            let row = parseCSVLine(line)
            guard wordIndex < row.count else { return nil }
            let word = row[wordIndex].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else { return nil }

            let translation = SimplifiedToTraditionalConverter.convert(
                value(in: row, at: translationIndex).ifEmpty("No Chinese translation")
            )
            let definition = value(in: row, at: definitionIndex).ifEmpty(translation)

            return LookupEntry(
                id: "ecdict-\(stableID(for: word.lowercased()))",
                query: word,
                phonetic: value(in: row, at: phoneticIndex),
                partOfSpeech: "",
                translation: translation,
                definition: definition,
                contextMeaning: "",
                examples: [],
                sourceBadges: [SourceBadge(title: "ECDICT CSV")],
                sourceLabel: "ECDICT"
            )
        }
    }

    private func value(in row: [String], at index: Int?) -> String {
        guard let index, index < row.count else { return "" }
        return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func normalizeHeader(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func formatHint(from text: String) -> String {
        if let firstLine = text.split(whereSeparator: \.isNewline).first {
            let preview = firstLine.prefix(120)
            return "First line: \(preview)"
        }
        return "The file appears to be empty."
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var row: [String] = []
        var field = ""
        var isQuoted = false
        var iterator = line.makeIterator()

        while let character = iterator.next() {
            if character == "\"" {
                if isQuoted, let next = iterator.next() {
                    if next == "\"" {
                        field.append("\"")
                    } else {
                        isQuoted = false
                        handleCSVLineCharacter(next, row: &row, field: &field, isQuoted: &isQuoted)
                    }
                } else {
                    isQuoted.toggle()
                }
            } else {
                handleCSVLineCharacter(character, row: &row, field: &field, isQuoted: &isQuoted)
            }
        }

        row.append(field)
        return row
    }

    private func handleCSVLineCharacter(
        _ character: Character,
        row: inout [String],
        field: inout String,
        isQuoted: inout Bool
    ) {
        if character == ",", !isQuoted {
            row.append(field)
            field = ""
        } else if character != "\r" {
            field.append(character)
        }
    }

    private func parseCEDICT(_ text: String) -> [LookupEntry] {
        text
            .split(whereSeparator: \.isNewline)
            .compactMap { parseCEDICTLine(String($0)) }
    }

    private func parseCEDICTLine(_ line: String) -> LookupEntry? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { return nil }

        let pattern = #"^(\S+)\s+(\S+)\s+\[{1,2}([^\]]+)\]{1,2}\s+/(.+)/$"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
            match.numberOfRanges == 5
        else {
            return nil
        }

        let traditional = substring(trimmed, match.range(at: 1))
        let simplified = substring(trimmed, match.range(at: 2))
        let pinyin = substring(trimmed, match.range(at: 3))
        let definition = substring(trimmed, match.range(at: 4))
            .split(separator: "/")
            .map { String($0) }
            .joined(separator: "; ")

        guard !traditional.isEmpty, !definition.isEmpty else { return nil }

        let sourceTitle = traditional == simplified ? "CC-CEDICT" : "CC-CEDICT Trad/Simp"
        return LookupEntry(
            id: "cc-cedict-\(stableID(for: "\(traditional)-\(simplified)-\(pinyin)"))",
            query: traditional,
            phonetic: pinyin,
            partOfSpeech: "",
            translation: traditional,
            definition: definition,
            contextMeaning: "",
            examples: [],
            sourceBadges: [SourceBadge(title: sourceTitle)],
            sourceLabel: sourceTitle
        )
    }

    private func substring(_ text: String, _ range: NSRange) -> String {
        guard let range = Range(range, in: text) else { return "" }
        return String(text[range])
    }

    private func stableID(for value: String) -> String {
        value.unicodeScalars
            .map { String(format: "%04x", $0.value) }
            .joined(separator: "-")
    }
}

enum DictionaryImportError: LocalizedError {
    case unsupportedEncoding
    case noEntries(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedEncoding:
            "The selected file is not valid UTF-8 text."
        case let .noEntries(hint):
            "No JSON, ECDICT CSV, or CC-CEDICT entries were found. \(hint)"
        }
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}

private struct ImportedDictionaryEntry: Decodable {
    let id: String
    let query: String
    let phonetic: String?
    let partOfSpeech: String?
    let traditionalChinese: String
    let englishDefinition: String
    let contextMeaning: String?
    let sourceLabel: String?
    let examples: [ImportedExample]?
    let sources: [String]?

    var lookupEntry: LookupEntry {
        LookupEntry(
            id: id,
            query: query,
            phonetic: phonetic ?? "",
            partOfSpeech: partOfSpeech ?? "",
            translation: traditionalChinese,
            definition: englishDefinition,
            contextMeaning: contextMeaning ?? "",
            examples: (examples ?? []).map {
                LookupExample(english: $0.english, chinese: $0.traditionalChinese)
            },
            sourceBadges: (sources ?? [sourceLabel ?? "Imported JSON"]).map(SourceBadge.init(title:)),
            sourceLabel: sourceLabel ?? "Imported JSON"
        )
    }
}

private struct ImportedExample: Decodable {
    let english: String
    let traditionalChinese: String
}
