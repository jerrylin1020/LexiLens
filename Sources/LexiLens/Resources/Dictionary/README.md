# LexiLens Local Dictionary

This folder defines the planned local dictionary database shape for the macOS
app.

Current prototype behavior still uses `InMemoryDictionaryIndex.seeded()` from
the sample entries. The next implementation step is to add a SQLite-backed
`DictionaryIndex` that:

1. Creates the database with `schema.sql`.
2. Imports licensed dictionary rows into `dictionary_entries`.
3. Uses `normalized_query` for exact matches.
4. Uses `dictionary_entries_fts` for fuzzy phrase search.
5. Maps rows back into `LookupEntry` for the existing SwiftUI surfaces.
