import Foundation
import SQLite3

final class SQLiteDictionaryIndex: DictionaryIndex {
    private let databaseURL: URL
    private let databaseLock = NSRecursiveLock()
    private var database: OpaquePointer?

    init(databaseURL: URL? = nil, seedEntries: [LookupEntry]? = nil) throws {
        self.databaseURL = try databaseURL ?? Self.defaultDatabaseURL()
        try open()
        try applySchema()
        let actualSeedEntries = seedEntries ?? Self.loadCuratedDictionary() ?? SampleData.lookupEntries
        try seedIfNeeded(actualSeedEntries)
    }

    deinit {
        databaseLock.lock()
        sqlite3_close(database)
        database = nil
        databaseLock.unlock()
    }

    func match(matching query: String) -> LookupMatch? {
        withDatabaseLock {
            let normalized = Self.normalize(query)
            guard !normalized.isEmpty else { return nil }

            if let exact = entryForExactMatch(normalized) {
                return LookupMatch(requestedQuery: query, entry: exact, matchType: .exact)
            }

            for candidate in EnglishLemmaCandidates.candidates(for: normalized) {
                if let lemmaMatch = entryForExactMatch(candidate) {
                    return LookupMatch(requestedQuery: query, entry: lemmaMatch, matchType: .lemma)
                }
            }

            guard let fuzzy = entryForFTSMatch(query) else {
                return nil
            }
            return LookupMatch(requestedQuery: query, entry: fuzzy, matchType: .fuzzy)
        }
    }

    func suggestions(matching query: String, limit: Int = 8) -> [LookupEntry] {
        withDatabaseLock {
            let normalized = Self.normalize(query)
            guard !normalized.isEmpty else { return [] }

            return fetchEntries(
                """
                SELECT id, query, phonetic, part_of_speech, traditional_chinese,
                       english_definition, context_meaning, source_label
                FROM dictionary_entries
                WHERE normalized_query >= ? AND normalized_query < ?
                ORDER BY
                  CASE WHEN normalized_query = ? THEN 0 ELSE 1 END,
                  LENGTH(query),
                  query
                LIMIT ?;
                """,
                bindings: [normalized, Self.prefixUpperBound(for: normalized), normalized],
                limit: limit,
                bindsLimit: true
            )
        }
    }

    func entries(withIDs ids: [String]) -> [LookupEntry] {
        withDatabaseLock {
            guard !ids.isEmpty else { return [] }

            let placeholders = Array(repeating: "?", count: ids.count).joined(separator: ", ")
            return fetchEntries(
                """
                SELECT id, query, phonetic, part_of_speech, traditional_chinese,
                       english_definition, context_meaning, source_label
                FROM dictionary_entries
                WHERE id IN (\(placeholders));
                """,
                bindings: ids,
                limit: ids.count,
                bindsLimit: false
            )
        }
    }

    func importEntries(_ entries: [LookupEntry]) throws {
        try withDatabaseLock {
            try execute("BEGIN TRANSACTION;")
            do {
                try dropFTSTriggers()
                for entry in entries {
                    try upsert(entry)
                }
                try rebuildFTSIndex()
                try createFTSTriggers()
                try execute("COMMIT;")
            } catch {
                try? execute("ROLLBACK;")
                throw error
            }
        }
    }

    func resetToSeedEntries(_ entries: [LookupEntry]? = nil) throws {
        let actualEntries = entries ?? Self.loadCuratedDictionary() ?? SampleData.lookupEntries
        try withDatabaseLock {
            try execute("BEGIN TRANSACTION;")
            do {
                try dropFTSTriggers()
                try deleteAllEntries()
                for entry in actualEntries {
                    try upsert(entry)
                }
                try rebuildFTSIndex()
                try createFTSTriggers()
                try execute("COMMIT;")
            } catch {
                try? execute("ROLLBACK;")
                throw error
            }
        }
    }

    private static func loadCuratedDictionary() -> [LookupEntry]? {
        guard let jsonURL = Bundle.module.url(
            forResource: "curated_dictionary",
            withExtension: "json",
            subdirectory: "Resources/Dictionary"
        ) else {
            return nil
        }
        do {
            let importer = DictionaryImporter()
            return try importer.entries(from: jsonURL)
        } catch {
            NSLog("Failed to load curated dictionary: \(error.localizedDescription)")
            return nil
        }
    }

    private func withDatabaseLock<T>(_ body: () throws -> T) rethrows -> T {
        databaseLock.lock()
        defer { databaseLock.unlock() }
        return try body()
    }

    private static func defaultDatabaseURL() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = base.appendingPathComponent("LexiLens", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("dictionary.sqlite")
    }

    private func open() throws {
        let result = sqlite3_open(databaseURL.path, &database)
        guard result == SQLITE_OK else {
            throw SQLiteDictionaryError.openFailed(message: lastErrorMessage)
        }
    }

    private func applySchema() throws {
        guard let schemaURL = Bundle.module.url(forResource: "schema", withExtension: "sql", subdirectory: "Resources/Dictionary") else {
            throw SQLiteDictionaryError.missingSchema
        }
        try migrateAwayFromUniqueNormalizedQueryIfNeeded()
        let schema = try String(contentsOf: schemaURL, encoding: .utf8)
        try execute(schema)
    }

    private func migrateAwayFromUniqueNormalizedQueryIfNeeded() throws {
        guard try hasUniqueNormalizedQueryAutoIndex() else { return }
        try execute(
            """
            DROP TABLE IF EXISTS dictionary_entries_fts;
            DROP TABLE IF EXISTS dictionary_sources;
            DROP TABLE IF EXISTS dictionary_examples;
            DROP TABLE IF EXISTS dictionary_entries;
            """
        )
    }

    private func hasUniqueNormalizedQueryAutoIndex() throws -> Bool {
        var listStatement: OpaquePointer?
        defer { sqlite3_finalize(listStatement) }

        try prepare("PRAGMA index_list('dictionary_entries');", statement: &listStatement)
        while sqlite3_step(listStatement) == SQLITE_ROW {
            let indexName = columnText(listStatement, 1)
            let isUnique = sqlite3_column_int(listStatement, 2) == 1
            guard isUnique else { continue }

            if try index(indexName, containsColumn: "normalized_query") {
                return true
            }
        }
        return false
    }

    private func index(_ indexName: String, containsColumn columnName: String) throws -> Bool {
        var infoStatement: OpaquePointer?
        defer { sqlite3_finalize(infoStatement) }

        try prepare("PRAGMA index_info('\(indexName)');", statement: &infoStatement)
        while sqlite3_step(infoStatement) == SQLITE_ROW {
            if columnText(infoStatement, 2) == columnName {
                return true
            }
        }
        return false
    }

    private func seedIfNeeded(_ entries: [LookupEntry]) throws {
        guard try entryCount() == 0 else { return }

        try execute("BEGIN TRANSACTION;")
        do {
            for entry in entries {
                try upsert(entry)
            }
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    private func entryCount() throws -> Int {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare("SELECT COUNT(*) FROM dictionary_entries;", statement: &statement)
        guard sqlite3_step(statement) == SQLITE_ROW else {
            throw SQLiteDictionaryError.queryFailed(message: lastErrorMessage)
        }
        return Int(sqlite3_column_int(statement, 0))
    }

    private func upsert(_ entry: LookupEntry) throws {
        try withStatement(
            """
            INSERT OR REPLACE INTO dictionary_entries (
              id, query, normalized_query, phonetic, part_of_speech,
              traditional_chinese, english_definition, context_meaning, source_label
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            bind(entry.id, at: 1, in: statement)
            bind(entry.query, at: 2, in: statement)
            bind(Self.normalize(entry.query), at: 3, in: statement)
            bind(entry.phonetic, at: 4, in: statement)
            bind(entry.partOfSpeech, at: 5, in: statement)
            bind(entry.translation, at: 6, in: statement)
            bind(entry.definition, at: 7, in: statement)
            bind(entry.contextMeaning, at: 8, in: statement)
            bind(entry.sourceLabel, at: 9, in: statement)
            try stepDone(statement)
        }

        try deleteChildren(for: entry.id)

        for (index, example) in entry.examples.enumerated() {
            try withStatement(
                """
                INSERT INTO dictionary_examples (id, entry_id, english, traditional_chinese, sort_order)
                VALUES (?, ?, ?, ?, ?);
                """
            ) { statement in
                bind("\(entry.id)-example-\(index)", at: 1, in: statement)
                bind(entry.id, at: 2, in: statement)
                bind(example.english, at: 3, in: statement)
                bind(example.chinese, at: 4, in: statement)
                sqlite3_bind_int(statement, 5, Int32(index))
                try stepDone(statement)
            }
        }

        for (index, source) in entry.sourceBadges.enumerated() {
            try withStatement(
                """
                INSERT INTO dictionary_sources (id, entry_id, title, sort_order)
                VALUES (?, ?, ?, ?);
                """
            ) { statement in
                bind("\(entry.id)-source-\(index)", at: 1, in: statement)
                bind(entry.id, at: 2, in: statement)
                bind(source.title, at: 3, in: statement)
                sqlite3_bind_int(statement, 4, Int32(index))
                try stepDone(statement)
            }
        }
    }

    private func deleteChildren(for entryID: String) throws {
        try withStatement("DELETE FROM dictionary_examples WHERE entry_id = ?;") { statement in
            bind(entryID, at: 1, in: statement)
            try stepDone(statement)
        }
        try withStatement("DELETE FROM dictionary_sources WHERE entry_id = ?;") { statement in
            bind(entryID, at: 1, in: statement)
            try stepDone(statement)
        }
    }

    private func deleteAllEntries() throws {
        try execute(
            """
            DELETE FROM dictionary_sources;
            DELETE FROM dictionary_examples;
            DELETE FROM dictionary_entries;
            """
        )
    }

    private func rebuildFTSIndex() throws {
        try execute("INSERT INTO dictionary_entries_fts(dictionary_entries_fts) VALUES ('rebuild');")
    }

    private func dropFTSTriggers() throws {
        try execute(
            """
            DROP TRIGGER IF EXISTS dictionary_entries_ai;
            DROP TRIGGER IF EXISTS dictionary_entries_ad;
            DROP TRIGGER IF EXISTS dictionary_entries_au;
            """
        )
    }

    private func createFTSTriggers() throws {
        try execute(
            """
            CREATE TRIGGER IF NOT EXISTS dictionary_entries_ai
            AFTER INSERT ON dictionary_entries BEGIN
                INSERT INTO dictionary_entries_fts(rowid, query, traditional_chinese, english_definition)
                VALUES (new.rowid, new.query, new.traditional_chinese, new.english_definition);
            END;

            CREATE TRIGGER IF NOT EXISTS dictionary_entries_ad
            AFTER DELETE ON dictionary_entries BEGIN
                INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, query, traditional_chinese, english_definition)
                VALUES ('delete', old.rowid, old.query, old.traditional_chinese, old.english_definition);
            END;

            CREATE TRIGGER IF NOT EXISTS dictionary_entries_au
            AFTER UPDATE ON dictionary_entries BEGIN
                INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, query, traditional_chinese, english_definition)
                VALUES ('delete', old.rowid, old.query, old.traditional_chinese, old.english_definition);
                INSERT INTO dictionary_entries_fts(rowid, query, traditional_chinese, english_definition)
                VALUES (new.rowid, new.query, new.traditional_chinese, new.english_definition);
            END;
            """
        )
    }

    private func entryForExactMatch(_ normalizedQuery: String) -> LookupEntry? {
        fetchEntry(
            """
            SELECT id, query, phonetic, part_of_speech, traditional_chinese,
                   english_definition, context_meaning, source_label
            FROM dictionary_entries
            WHERE normalized_query = ?
            LIMIT 1;
            """,
            bindings: [normalizedQuery]
        )
    }

    private func entryForFTSMatch(_ query: String) -> LookupEntry? {
        fetchEntry(
            """
            SELECT e.id, e.query, e.phonetic, e.part_of_speech, e.traditional_chinese,
                   e.english_definition, e.context_meaning, e.source_label
            FROM dictionary_entries_fts f
            JOIN dictionary_entries e ON e.rowid = f.rowid
            WHERE dictionary_entries_fts MATCH ?
            ORDER BY rank
            LIMIT 1;
            """,
            bindings: [Self.ftsQuery(query)]
        )
    }

    private func fetchEntry(_ sql: String, bindings: [String]) -> LookupEntry? {
        fetchEntries(sql, bindings: bindings, limit: 1, bindsLimit: false).first
    }

    private func fetchEntries(_ sql: String, bindings: [String], limit: Int, bindsLimit: Bool) -> [LookupEntry] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        do {
            try prepare(sql, statement: &statement)
            for (index, binding) in bindings.enumerated() {
                bind(binding, at: Int32(index + 1), in: statement)
            }
            if bindsLimit {
                sqlite3_bind_int(statement, Int32(bindings.count + 1), Int32(limit))
            }

            var entries: [LookupEntry] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = columnText(statement, 0)
                entries.append(
                    LookupEntry(
                        id: id,
                        query: columnText(statement, 1),
                        phonetic: columnText(statement, 2),
                        partOfSpeech: columnText(statement, 3),
                        translation: columnText(statement, 4),
                        definition: columnText(statement, 5),
                        contextMeaning: columnText(statement, 6),
                        examples: examples(for: id),
                        sourceBadges: sources(for: id),
                        sourceLabel: columnText(statement, 7)
                    )
                )
            }
            return entries
        } catch {
            return []
        }
    }

    private func examples(for entryID: String) -> [LookupExample] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        do {
            try prepare(
                """
                SELECT english, traditional_chinese
                FROM dictionary_examples
                WHERE entry_id = ?
                ORDER BY sort_order;
                """,
                statement: &statement
            )
            bind(entryID, at: 1, in: statement)

            var examples: [LookupExample] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                examples.append(
                    LookupExample(
                        english: columnText(statement, 0),
                        chinese: columnText(statement, 1)
                    )
                )
            }
            return examples
        } catch {
            return []
        }
    }

    private func sources(for entryID: String) -> [SourceBadge] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        do {
            try prepare(
                """
                SELECT title
                FROM dictionary_sources
                WHERE entry_id = ?
                ORDER BY sort_order;
                """,
                statement: &statement
            )
            bind(entryID, at: 1, in: statement)

            var sources: [SourceBadge] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                sources.append(SourceBadge(title: columnText(statement, 0)))
            }
            return sources
        } catch {
            return []
        }
    }

    private func execute(_ sql: String) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(database, sql, nil, nil, &errorMessage)
        defer { sqlite3_free(errorMessage) }
        guard result == SQLITE_OK else {
            throw SQLiteDictionaryError.queryFailed(message: errorMessage.map { String(cString: $0) } ?? lastErrorMessage)
        }
    }

    private func withStatement(_ sql: String, body: (OpaquePointer?) throws -> Void) throws {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try prepare(sql, statement: &statement)
        try body(statement)
    }

    private func prepare(_ sql: String, statement: inout OpaquePointer?) throws {
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteDictionaryError.queryFailed(message: lastErrorMessage)
        }
    }

    private func bind(_ value: String, at index: Int32, in statement: OpaquePointer?) {
        sqlite3_bind_text(statement, index, value, -1, SQLITE_TRANSIENT)
    }

    private func stepDone(_ statement: OpaquePointer?) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw SQLiteDictionaryError.queryFailed(message: lastErrorMessage)
        }
    }

    private func columnText(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let text = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: text)
    }

    private var lastErrorMessage: String {
        guard let database, let message = sqlite3_errmsg(database) else {
            return "Unknown SQLite error"
        }
        return String(cString: message)
    }

    private static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }

    private static func ftsQuery(_ value: String) -> String {
        let tokens = normalize(value)
            .split(whereSeparator: { $0.isWhitespace })
            .map { String($0).replacingOccurrences(of: "\"", with: "\"\"") }

        guard !tokens.isEmpty else {
            return "\"\(normalize(value).replacingOccurrences(of: "\"", with: "\"\""))\""
        }

        return tokens.map { "\"\($0)\"" }.joined(separator: " ")
    }

    private static func prefixUpperBound(for value: String) -> String {
        value + "\u{10FFFF}"
    }
}

extension SQLiteDictionaryIndex: @unchecked Sendable {}

private enum SQLiteDictionaryError: LocalizedError {
    case missingSchema
    case openFailed(message: String)
    case queryFailed(message: String)

    var errorDescription: String? {
        switch self {
        case .missingSchema:
            "Dictionary schema.sql was not found in the app bundle."
        case let .openFailed(message):
            "Could not open SQLite dictionary: \(message)"
        case let .queryFailed(message):
            "SQLite dictionary query failed: \(message)"
        }
    }
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
