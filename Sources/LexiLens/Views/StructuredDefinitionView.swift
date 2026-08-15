import SwiftUI

struct StructuredDefinitionView: View {
    let definition: String
    let query: String
    var onLookupWord: ((String) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let result = DefinitionParser.parse(definition: definition, query: query)

            if result.sections.isEmpty && result.phrases.isEmpty && result.synonyms.isEmpty {
                Text(definition)
                    .font(.system(size: 15))
                    .lineSpacing(6)
                    .foregroundStyle(LexiLensTheme.ink)
            } else {
                // POS Sections
                ForEach(result.sections) { section in
                    POSSectionCard(section: section)
                }

                // Phrases Section
                if !result.phrases.isEmpty {
                    PhrasesSectionCard(phrases: result.phrases, onLookupWord: onLookupWord)
                }

                // Synonyms & Antonyms Section
                if !result.synonyms.isEmpty || !result.antonyms.isEmpty || !result.seeAlso.isEmpty {
                    WordRelationsCard(
                        synonyms: result.synonyms,
                        antonyms: result.antonyms,
                        seeAlso: result.seeAlso,
                        onLookupWord: onLookupWord
                    )
                }

                // Derivatives
                if let derivatives = result.derivatives, !derivatives.isEmpty {
                    DerivativesCard(derivatives: derivatives)
                }
            }
        }
        .textSelection(.enabled)
    }
}

// MARK: - POS Section Card

private struct POSSectionCard: View {
    let section: ParsedPOSSection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: POS and Grammatical Inflections
            HStack(alignment: .center, spacing: 8) {
                Text(section.posBadge)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                if let inflections = section.inflections, !inflections.isEmpty {
                    Text(inflections)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LexiLensTheme.muted)
                }

                Spacer()
            }

            // Senses List
            VStack(alignment: .leading, spacing: 12) {
                ForEach(section.senses) { sense in
                    SenseRowView(sense: sense)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LexiLensTheme.panelSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

// MARK: - Sense Row View

private struct SenseRowView: View {
    let sense: ParsedSense

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                if let num = sense.number {
                    Text("\(num)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 20, height: 20)
                        .background(LexiLensTheme.teal)
                        .clipShape(Circle())
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(sense.meaning)
                        .font(.system(size: 15, weight: .medium))
                        .lineSpacing(4)
                        .foregroundStyle(LexiLensTheme.ink)

                    if let notes = sense.grammarNotes, !notes.isEmpty {
                        Text(notes)
                            .font(.system(size: 12))
                            .foregroundStyle(LexiLensTheme.muted)
                    }
                }
            }

            // Examples
            if !sense.examples.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(sense.examples) { ex in
                        ExampleSnippetView(english: ex.english, chinese: ex.chinese)
                            .padding(.leading, sense.number != nil ? 28 : 8)
                    }
                }
            }
        }
    }
}

// MARK: - Phrases Section Card

private struct PhrasesSectionCard: View {
    let phrases: [ParsedPhraseItem]
    var onLookupWord: ((String) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "text.quote")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.amber)
                Text("常用片語與短語 (Phrases & Idioms)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.ink)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 14) {
                ForEach(phrases) { p in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Button {
                                onLookupWord?(p.phrase)
                            } label: {
                                Text(p.phrase)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(LexiLensTheme.teal)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(LexiLensTheme.tealSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .help("點擊查詢片語")

                            Text(p.meaning)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(LexiLensTheme.ink)

                            Spacer()
                        }

                        if !p.examples.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(p.examples.indices, id: \.self) { idx in
                                    let ex = p.examples[idx]
                                    ExampleSnippetView(english: ex.english, chinese: ex.chinese)
                                        .padding(.leading, 8)
                                }
                            }
                        }
                    }
                    if p.id != phrases.last?.id {
                        Divider()
                            .padding(.vertical, 2)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LexiLensTheme.panelSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

// MARK: - Word Relations (Synonyms & Antonyms) Card

private struct WordRelationsCard: View {
    let synonyms: [String]
    let antonyms: [String]
    let seeAlso: [String]
    var onLookupWord: ((String) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.teal)
                Text("相關詞彙與對照 (Related Words)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.ink)
                Spacer()
            }

            if !synonyms.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("同義詞 (Synonyms)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.teal)

                    FlowLayout(spacing: 6) {
                        ForEach(synonyms, id: \.self) { word in
                            Button {
                                onLookupWord?(word)
                            } label: {
                                Text(word)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(LexiLensTheme.teal)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(LexiLensTheme.tealSoft)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help("點擊查詢「\(word)」")
                        }
                    }
                }
            }

            if !antonyms.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("反義詞 (Antonyms)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.amber)

                    FlowLayout(spacing: 6) {
                        ForEach(antonyms, id: \.self) { word in
                            Button {
                                onLookupWord?(word)
                            } label: {
                                Text(word)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(LexiLensTheme.amber)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(LexiLensTheme.amberSoft)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .help("點擊查詢「\(word)」")
                        }
                    }
                }
            }

            if !seeAlso.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("同義參見 (See Also)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.muted)

                    FlowLayout(spacing: 6) {
                        ForEach(seeAlso, id: \.self) { word in
                            Button {
                                onLookupWord?(word)
                            } label: {
                                Text(word)
                                    .font(.system(size: 12))
                                    .foregroundStyle(LexiLensTheme.ink)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(LexiLensTheme.panel)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(LexiLensTheme.line))
                            }
                            .buttonStyle(.plain)
                            .help("點擊查詢「\(word)」")
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LexiLensTheme.panelSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

// MARK: - Derivatives Card

private struct DerivativesCard: View {
    let derivatives: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("衍生詞")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(LexiLensTheme.amber)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(LexiLensTheme.amberSoft)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

            Text(derivatives)
                .font(.system(size: 13))
                .lineSpacing(4)
                .foregroundStyle(LexiLensTheme.ink)

            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(LexiLensTheme.panelSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

// MARK: - Example Snippet View

private struct ExampleSnippetView: View {
    let english: String
    let chinese: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(LexiLensTheme.teal.opacity(0.6))
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text(english)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.ink)

                if !chinese.isEmpty {
                    Text(chinese)
                        .font(.system(size: 13))
                        .foregroundStyle(LexiLensTheme.muted)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Data Models & Parser

struct ParsedDictionaryResult {
    let sections: [ParsedPOSSection]
    let phrases: [ParsedPhraseItem]
    let synonyms: [String]
    let antonyms: [String]
    let seeAlso: [String]
    let derivatives: String?
}

struct ParsedPOSSection: Identifiable {
    let id = UUID()
    let posBadge: String
    let inflections: String?
    let senses: [ParsedSense]
}

struct ParsedPhraseItem: Identifiable {
    let id = UUID()
    let phrase: String
    let meaning: String
    let examples: [ParsedExample]
}

struct ParsedSense: Identifiable {
    let id = UUID()
    let number: Int?
    let meaning: String
    let grammarNotes: String?
    let examples: [ParsedExample]
}

struct ParsedExample: Identifiable {
    let id = UUID()
    let english: String
    let chinese: String
}

enum DefinitionParser {
    static func parse(definition: String, query: String) -> ParsedDictionaryResult {
        var raw = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            return ParsedDictionaryResult(sections: [], phrases: [], synonyms: [], antonyms: [], seeAlso: [], derivatives: nil)
        }

        // 1. Extract Global Subsections (片語, 衍生, 同義, 反義, 同義參見, 反義參見)
        var rawPhrasesText: String?
        var rawDerivativesText: String?
        var synonymsList: [String] = []
        var antonymsList: [String] = []
        var seeAlsoList: [String] = []

        let keywords = ["反義參見", "同義參見", "反義", "同義", "衍生", "片語"]
        for kw in keywords {
            if let range = raw.range(of: #"(?:\s+|\n)"# + kw + #"\s+"#, options: .regularExpression) {
                let content = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                raw = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)

                switch kw {
                case "片語":
                    rawPhrasesText = content
                case "衍生":
                    rawDerivativesText = content
                case "同義":
                    synonymsList = extractWordList(from: content)
                case "反義":
                    antonymsList = extractWordList(from: content)
                case "同義參見", "反義參見":
                    seeAlsoList.append(contentsOf: extractWordList(from: content))
                default:
                    break
                }
            }
        }

        // 2. Parse Phrases
        var phrases: [ParsedPhraseItem] = []
        if let phrasesText = rawPhrasesText {
            phrases = parsePhrases(phrasesText)
        }

        // 3. Parse POS Sections
        let posRegexPattern = #"(?:\n\s*|\s+|^)(vt\.|vi\.|n\.|adj\.|adv\.|prep\.|conj\.|pron\.|int\.|ph\.|noun|verb|adjective|adverb)\s*"#
        var rawSections: [(pos: String, body: String)] = []

        if let regex = try? NSRegularExpression(pattern: posRegexPattern, options: [.caseInsensitive]) {
            let nsString = raw as NSString
            let matches = regex.matches(in: raw, range: NSRange(location: 0, length: nsString.length))

            if !matches.isEmpty {
                var lastPos = "釋義"
                var lastIndex = 0

                for (idx, match) in matches.enumerated() {
                    let matchRange = match.range(at: 1)
                    let posText = nsString.substring(with: matchRange).trimmingCharacters(in: .whitespaces)

                    if idx > 0 {
                        let bodyRange = NSRange(location: lastIndex, length: match.range.location - lastIndex)
                        let body = nsString.substring(with: bodyRange)
                        rawSections.append((pos: lastPos, body: body))
                    }

                    lastPos = posText
                    lastIndex = match.range.location + match.range.length
                }

                if lastIndex < nsString.length {
                    let bodyRange = NSRange(location: lastIndex, length: nsString.length - lastIndex)
                    let body = nsString.substring(with: bodyRange)
                    rawSections.append((pos: lastPos, body: body))
                }
            }
        }

        if rawSections.isEmpty && !raw.isEmpty {
            rawSections = [(pos: "詳細釋義", body: raw)]
        }

        // 4. Parse each POS Section into Senses and Examples
        var sections: [ParsedPOSSection] = []

        for item in rawSections {
            var body = item.body.trimmingCharacters(in: .whitespacesAndNewlines)

            // Extract inflections like (past changed, pp changed...)
            var inflections: String?
            if let inflRange = body.range(of: #"^\s*\([^)]*(?:past|pp|present|plural)[^)]*\)"#, options: .regularExpression) {
                inflections = String(body[inflRange]).trimmingCharacters(in: CharacterSet(charactersIn: " ()"))
                body = String(body[inflRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            var senses: [ParsedSense] = []
            let senseBlocks = splitNumberedSenses(body)

            for sb in senseBlocks {
                let sense = parseSingleSense(number: sb.num, text: sb.text)
                senses.append(sense)
            }

            if senses.isEmpty && !body.isEmpty {
                senses.append(ParsedSense(number: nil, meaning: body, grammarNotes: nil, examples: []))
            }

            sections.append(ParsedPOSSection(
                posBadge: localizePOS(item.pos),
                inflections: inflections,
                senses: senses
            ))
        }

        return ParsedDictionaryResult(
            sections: sections,
            phrases: phrases,
            synonyms: synonymsList,
            antonyms: antonymsList,
            seeAlso: Array(Set(seeAlsoList)),
            derivatives: rawDerivativesText
        )
    }

    private static func extractWordList(from text: String) -> [String] {
        // Strip POS prefixes and Chinese explanations like "a. 同一的；同樣的 identical, alike"
        var s = text
        if let firstLatin = s.range(of: #"[a-zA-Z]{2,}"#, options: .regularExpression) {
            s = String(s[firstLatin.lowerBound...])
        }

        let words = s.components(separatedBy: CharacterSet(charactersIn: ",;、\n\r\t "))
            .map { $0.trimmingCharacters(in: CharacterSet.alphanumerics.inverted) }
            .filter { $0.count >= 2 && $0.range(of: #"^[a-zA-Z\-]+$"#, options: .regularExpression) != nil }

        return Array(NSOrderedSet(array: words)) as? [String] ?? words
    }

    private static func parsePhrases(_ text: String) -> [ParsedPhraseItem] {
        let segments = text.components(separatedBy: "▸")
        guard !segments.isEmpty else { return [] }

        func splitHeader(_ s: String) -> (phrase: String, meaning: String) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if let firstHan = trimmed.firstIndex(where: { ("\u{4E00}"..."\u{9FA5}").contains($0) }) {
                let phrase = String(trimmed[..<firstHan]).trimmingCharacters(in: .whitespaces)
                let meaning = String(trimmed[firstHan...]).trimmingCharacters(in: .whitespaces)
                return (phrase: phrase.isEmpty ? trimmed : phrase, meaning: meaning)
            }
            return (phrase: trimmed, meaning: "")
        }

        func splitExampleAndNextHeader(_ s: String) -> (english: String, chinese: String, nextHeader: String?) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)

            guard let dotRange = trimmed.range(of: #"[.!?。！？]"#, options: .regularExpression) else {
                return (english: trimmed, chinese: "", nextHeader: nil)
            }

            let eng = String(trimmed[..<dotRange.upperBound]).trimmingCharacters(in: .whitespaces)
            let remainder = String(trimmed[dotRange.upperBound...]).trimmingCharacters(in: .whitespaces)

            var nextPhraseStart: String.Index? = nil
            var seenChinese = false

            for idx in remainder.indices {
                let ch = remainder[idx]
                if ("\u{4E00}"..."\u{9FA5}").contains(ch) {
                    seenChinese = true
                } else if seenChinese && (("a"..."z").contains(ch) || ("A"..."Z").contains(ch)) {
                    let prevIdx = remainder.index(before: idx)
                    if remainder[prevIdx].isWhitespace || "。！？，,；;".contains(remainder[prevIdx]) {
                        nextPhraseStart = idx
                        break
                    }
                }
            }

            if let startIdx = nextPhraseStart {
                let chi = String(remainder[..<startIdx]).trimmingCharacters(in: CharacterSet(charactersIn: " 。！？，,；; \n"))
                let nextHead = String(remainder[startIdx...]).trimmingCharacters(in: .whitespaces)
                return (english: eng, chinese: chi, nextHeader: nextHead)
            } else {
                return (english: eng, chinese: remainder, nextHeader: nil)
            }
        }

        var phrases: [ParsedPhraseItem] = []
        var currentHeader = splitHeader(segments[0])
        var currentExamples: [ParsedExample] = []

        for seg in segments.dropFirst() {
            let (eng, chi, nextHead) = splitExampleAndNextHeader(seg)
            if !eng.isEmpty {
                currentExamples.append(ParsedExample(english: eng, chinese: chi))
            }

            if let nextHead {
                if !currentHeader.phrase.isEmpty {
                    phrases.append(ParsedPhraseItem(phrase: currentHeader.phrase, meaning: currentHeader.meaning, examples: currentExamples))
                }
                currentHeader = splitHeader(nextHead)
                currentExamples = []
            }
        }

        if !currentHeader.phrase.isEmpty || !currentExamples.isEmpty {
            phrases.append(ParsedPhraseItem(phrase: currentHeader.phrase, meaning: currentHeader.meaning, examples: currentExamples))
        }

        return phrases
    }

    private static func localizePOS(_ pos: String) -> String {
        switch pos.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) {
        case "vt": return "vt. 及物動詞"
        case "vi": return "vi. 不及物動詞"
        case "v", "verb": return "v. 動詞"
        case "n", "noun": return "n. 名詞"
        case "adj", "adjective", "a": return "adj. 形容詞"
        case "adv", "adverb", "ad": return "adv. 副詞"
        case "ph", "phrase": return "ph. 片語"
        case "prep": return "prep. 介系詞"
        case "conj": return "conj. 連接詞"
        case "pron": return "pron. 代名詞"
        case "int": return "int. 感嘆詞"
        default: return pos
        }
    }

    private static func splitNumberedSenses(_ text: String) -> [(num: Int?, text: String)] {
        let pattern = #"(?:\s+|\n|^)(\d+)\s+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [(num: nil, text: text)]
        }

        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))

        guard !matches.isEmpty else {
            return [(num: nil, text: text)]
        }

        var list: [(num: Int?, text: String)] = []
        var lastNum: Int? = nil
        var lastIndex = 0

        for (idx, match) in matches.enumerated() {
            let numStr = nsString.substring(with: match.range(at: 1))
            let num = Int(numStr)

            if idx > 0 {
                let range = NSRange(location: lastIndex, length: match.range.location - lastIndex)
                let senseText = nsString.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                if !senseText.isEmpty {
                    list.append((num: lastNum, text: senseText))
                }
            }

            lastNum = num
            lastIndex = match.range.location + match.range.length
        }

        if lastIndex < nsString.length {
            let range = NSRange(location: lastIndex, length: nsString.length - lastIndex)
            let senseText = nsString.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
            if !senseText.isEmpty {
                list.append((num: lastNum, text: senseText))
            }
        }

        return list
    }

    private static func parseSingleSense(number: Int?, text: String) -> ParsedSense {
        var meaning = text
        var examples: [ParsedExample] = []
        var grammarNotes: String?

        // Split out examples denoted by ▸ or •
        let parts = meaning.components(separatedBy: "▸")
        meaning = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)

        for exText in parts.dropFirst() {
            let cleanEx = exText.trimmingCharacters(in: .whitespacesAndNewlines)
            if let periodIdx = cleanEx.range(of: #"[.!?。！？]"#, options: .regularExpression) {
                let eng = String(cleanEx[...periodIdx.lowerBound]).trimmingCharacters(in: .whitespaces)
                let chi = String(cleanEx[periodIdx.upperBound...]).trimmingCharacters(in: .whitespaces)
                examples.append(ParsedExample(english: eng, chinese: chi))
            } else {
                examples.append(ParsedExample(english: cleanEx, chinese: ""))
            }
        }

        // Extract usage brackets [可數名詞] [ (+from ... to ...) ]
        if let bracketRange = meaning.range(of: #"\[[^\]]+\]"#, options: .regularExpression) {
            grammarNotes = String(meaning[bracketRange])
            meaning = meaning.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return ParsedSense(
            number: number,
            meaning: meaning,
            grammarNotes: grammarNotes,
            examples: examples
        )
    }
}
