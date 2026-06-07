PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS dictionary_entries (
  id TEXT PRIMARY KEY NOT NULL,
  query TEXT NOT NULL,
  normalized_query TEXT NOT NULL,
  phonetic TEXT NOT NULL DEFAULT '',
  part_of_speech TEXT NOT NULL DEFAULT '',
  traditional_chinese TEXT NOT NULL,
  english_definition TEXT NOT NULL,
  context_meaning TEXT NOT NULL DEFAULT '',
  source_label TEXT NOT NULL DEFAULT 'Local dictionary',
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS dictionary_examples (
  id TEXT PRIMARY KEY NOT NULL,
  entry_id TEXT NOT NULL REFERENCES dictionary_entries(id) ON DELETE CASCADE,
  english TEXT NOT NULL,
  traditional_chinese TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS dictionary_sources (
  id TEXT PRIMARY KEY NOT NULL,
  entry_id TEXT NOT NULL REFERENCES dictionary_entries(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE VIRTUAL TABLE IF NOT EXISTS dictionary_entries_fts USING fts5(
  query,
  traditional_chinese,
  english_definition,
  context_meaning,
  content='dictionary_entries',
  content_rowid='rowid',
  tokenize='unicode61 remove_diacritics 2'
);

CREATE TRIGGER IF NOT EXISTS dictionary_entries_ai
AFTER INSERT ON dictionary_entries
BEGIN
  INSERT INTO dictionary_entries_fts(rowid, query, traditional_chinese, english_definition, context_meaning)
  VALUES (new.rowid, new.query, new.traditional_chinese, new.english_definition, new.context_meaning);
END;

CREATE TRIGGER IF NOT EXISTS dictionary_entries_ad
AFTER DELETE ON dictionary_entries
BEGIN
  INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, query, traditional_chinese, english_definition, context_meaning)
  VALUES ('delete', old.rowid, old.query, old.traditional_chinese, old.english_definition, old.context_meaning);
END;

CREATE TRIGGER IF NOT EXISTS dictionary_entries_au
AFTER UPDATE ON dictionary_entries
BEGIN
  INSERT INTO dictionary_entries_fts(dictionary_entries_fts, rowid, query, traditional_chinese, english_definition, context_meaning)
  VALUES ('delete', old.rowid, old.query, old.traditional_chinese, old.english_definition, old.context_meaning);
  INSERT INTO dictionary_entries_fts(rowid, query, traditional_chinese, english_definition, context_meaning)
  VALUES (new.rowid, new.query, new.traditional_chinese, new.english_definition, new.context_meaning);
END;

CREATE INDEX IF NOT EXISTS idx_dictionary_entries_normalized_query
ON dictionary_entries(normalized_query);

CREATE INDEX IF NOT EXISTS idx_dictionary_examples_entry_sort
ON dictionary_examples(entry_id, sort_order);

CREATE INDEX IF NOT EXISTS idx_dictionary_sources_entry_sort
ON dictionary_sources(entry_id, sort_order);
