import Foundation

struct AnkiExportResult: Equatable {
    let totalCount: Int
    let successCount: Int
    let failedCount: Int
    let message: String
}

enum AnkiExportService {
    static let defaultDeckName = "LexiLens"

    static func generateAnkiTSV(entries: [LookupEntry], metadata: [String: SavedWordMetadata]) -> Data {
        // Tab-separated format: Front \t Back \t Phonetic \t ContextSentence \t Tags
        var lines: [String] = []
        lines.append("#separator:tab")
        lines.append("#html:true")
        lines.append("#tags column:5")

        for entry in entries {
            let meta = metadata[entry.id] ?? .fresh()
            let front = entry.query
            let back = formatAnkiBack(entry: entry)
            let phonetic = entry.phonetic
            let context = entry.contextMeaning
            let tags = meta.tag.isEmpty ? "LexiLens" : "LexiLens \(meta.tag.replacingOccurrences(of: " ", with: "_"))"

            let row = [
                escapeTSV(front),
                escapeTSV(back),
                escapeTSV(phonetic),
                escapeTSV(context),
                escapeTSV(tags)
            ].joined(separator: "\t")
            lines.append(row)
        }

        let fullText = lines.joined(separator: "\n") + "\n"
        return Data(fullText.utf8)
    }

    private static func formatAnkiBack(entry: LookupEntry) -> String {
        var html = "<div><b>\(entry.translation)</b></div>"
        if !entry.definition.isEmpty {
            html += "<div style='margin-top: 6px; font-size: 0.9em; color: #444;'>\(entry.definition.replacingOccurrences(of: "\n", with: "<br>"))</div>"
        }
        if !entry.examples.isEmpty {
            html += "<hr><div style='font-size: 0.85em; color: #0B7A75;'>"
            for ex in entry.examples.prefix(2) {
                html += "<div>• <i>\(ex.english)</i><br>&nbsp;&nbsp;\(ex.chinese)</div>"
            }
            html += "</div>"
        }
        return html
    }

    private static func escapeTSV(_ text: String) -> String {
        text.replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: "<br>")
    }

    static func syncToAnkiConnect(
        entries: [LookupEntry],
        metadata: [String: SavedWordMetadata],
        deckName: String = defaultDeckName
    ) async throws -> AnkiExportResult {
        guard let url = URL(string: "http://127.0.0.1:8765") else {
            throw URLError(.badURL)
        }

        // 1. Create deck if not exists
        let createDeckPayload: [String: Any] = [
            "action": "createDeck",
            "version": 6,
            "params": ["deck": deckName]
        ]
        _ = try? await sendAnkiRequest(url: url, body: createDeckPayload)

        // 2. Prepare notes
        var notes: [[String: Any]] = []
        for entry in entries {
            let meta = metadata[entry.id] ?? .fresh()
            let tag = meta.tag.trimmingCharacters(in: .whitespacesAndNewlines)
            var tagList = ["LexiLens"]
            if !tag.isEmpty {
                tagList.append(tag.replacingOccurrences(of: " ", with: "_"))
            }

            let note: [String: Any] = [
                "deckName": deckName,
                "modelName": "Basic",
                "fields": [
                    "Front": entry.query + (entry.phonetic.isEmpty ? "" : " <span style='color:gray;'>[\(entry.phonetic)]</span>"),
                    "Back": formatAnkiBack(entry: entry)
                ],
                "tags": tagList,
                "options": [
                    "allowDuplicate": false,
                    "duplicateScope": "deck"
                ]
            ]
            notes.append(note)
        }

        let addNotesPayload: [String: Any] = [
            "action": "addNotes",
            "version": 6,
            "params": ["notes": notes]
        ]

        let responseData = try await sendAnkiRequest(url: url, body: addNotesPayload)
        guard let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw NSError(domain: "AnkiExport", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid Anki response"])
        }

        if let error = json["error"] as? String, !error.isEmpty {
            throw NSError(domain: "AnkiExport", code: -2, userInfo: [NSLocalizedDescriptionKey: error])
        }

        let results = json["result"] as? [Any?] ?? []
        let successCount = results.filter { $0 != nil && !($0 is NSNull) }.count
        let failedCount = entries.count - successCount

        return AnkiExportResult(
            totalCount: entries.count,
            successCount: successCount,
            failedCount: failedCount,
            message: "已成功同步 \(successCount) 個單字至 Anki 牌組「\(deckName)」" + (failedCount > 0 ? "（\(failedCount) 個已存在或略過）" : "")
        )
    }

    private static func sendAnkiRequest(url: URL, body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 5.0

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(domain: "AnkiExport", code: -3, userInfo: [NSLocalizedDescriptionKey: "AnkiConnect returned status != 200"])
        }
        return data
    }
}
