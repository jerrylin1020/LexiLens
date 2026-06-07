# LexiLens Project Brief

## App Name

**LexiLens**

Rationale: The product is not just a dictionary. It acts like a lens over web content, helping the user understand selected words, phrases, and sentences in context. The name is short, readable, and works well for a macOS menu bar app, browser extension, and App Store listing.

Alternative names:

- **Contexto**: Strong context focus, but less clearly dictionary-related.
- **Readwise Lex**: Clear reading angle, but may conflict with existing product associations.
- **PhraseLens**: Good for phrases, slightly narrower than the product vision.
- **LinguaPop**: Friendly, but less premium and less macOS-native.

Recommendation: use **LexiLens**.

## Product Positioning

LexiLens is a macOS reading assistant for quick translation and contextual understanding while browsing the web.

It should feel less like a traditional dictionary app and more like a native reading tool:

- Select a word, phrase, or sentence on a webpage.
- See a compact floating explanation immediately.
- Get Traditional Chinese translation, English definition, and context-aware meaning.
- Save useful words or phrases into a vocabulary deck.
- Review lookup history and saved vocabulary later in the Mac app.

## Target User

Primary user:

- Reads English websites, essays, docs, finance articles, research, or technical blogs.
- Wants fast Traditional Chinese help without switching tabs.
- Needs context-aware explanations more than exhaustive dictionary entries.

Secondary user:

- English learner who wants examples, pronunciation, saved words, and review history.

## MVP Scope

### 1. macOS App

Core responsibilities:

- Search UI for manual lookup.
- Lookup history.
- Saved words / vocabulary deck.
- Source settings.
- API key and privacy settings.
- Local dictionary database.

Recommended stack:

- SwiftUI for the app UI.
- SQLite with FTS5 for local lookup.
- URLSession for online API fallback.
- App Group storage if sharing data with Safari Web Extension.

### 2. Browser Extension

Core responsibilities:

- Detect selected text on webpages.
- Show floating popover near selection.
- Send selected text and surrounding sentence/context to the native app or backend lookup service.
- Render quick translation and context explanation.
- Save selected word or phrase.

Recommended first target:

- Safari Web Extension bundled with the macOS app.

Second target:

- Chrome Extension using a similar WebExtensions codebase.

### 3. Lookup Engine

Lookup priority:

1. Local exact phrase match.
2. Local word lookup using SQLite FTS.
3. Context-aware online explanation.
4. Translation API fallback.

Suggested response model:

- `query`
- `language`
- `partOfSpeech`
- `traditionalChinese`
- `englishDefinition`
- `contextMeaning`
- `examples`
- `pronunciation`
- `sources`
- `confidence`

### 4. Data Sources

Recommended baseline:

- WordNet for local English definitions and semantic relations.
- A curated bilingual source for English to Traditional Chinese entries where license permits.
- AI or translation API for context-aware explanation.

Important note:

Do not rely only on a static dictionary database. The core value is context-aware reading assistance, so the online explanation path is part of the product, not an optional extra.

## Suggested Architecture

```mermaid
flowchart LR
  Web[Webpage Selection] --> Ext[Safari/Chrome Extension]
  Ext --> Native[macOS App Lookup Service]
  Native --> Local[(SQLite + FTS5)]
  Native --> API[AI / Translation API]
  Local --> Result[Unified Lookup Result]
  API --> Result
  Result --> Popover[Browser Popover]
  Result --> History[(History + Saved Deck)]
```

## UI Direction

Visual style:

- Native macOS light-mode surface.
- Compact, dense, reading-focused layout.
- White and graphite foundation.
- Teal accent for active lookup and saved state.
- Amber accent for context-aware explanation.
- 8px radius for controls and content cards.
- No marketing hero, no decorative gradients, no oversized landing-page treatment.

Primary surfaces:

- Mac app main window.
- Browser selection popover.
- Saved vocabulary deck.
- Reading history inspector.
- Source/API settings.

## UI Sample

Prototype HTML:

`outputs/lexilens-ui-mockup.html`

Concept image:

`outputs/lexilens-ui-concept.png`

The sample shows:

- macOS app shell with sidebar navigation.
- Quick Lookup screen for `compound interest`.
- Traditional Chinese translation.
- English definition.
- Context-aware explanation.
- Examples and source badges.
- Reading session history.
- Vocabulary deck.
- Browser article with selected phrase.
- Floating translation popover.

## Implementation Phases

### Phase 1: Static Product Prototype

Goal:

- Build the macOS UI skeleton and browser popover prototype.

Deliverables:

- SwiftUI shell.
- Static lookup screen.
- Static history and saved deck.
- Extension popover UI mock.

### Phase 2: Local Lookup Engine

Goal:

- Add local dictionary lookup.

Deliverables:

- SQLite schema.
- FTS5 search.
- WordNet import pipeline.
- Unified lookup result model.

### Phase 3: Browser Selection Flow

Goal:

- Make webpage selection lookup work end to end.

Deliverables:

- Safari Web Extension.
- Text selection capture.
- Native app messaging.
- Floating popover.
- Save-to-deck action.

### Phase 4: Context-Aware Explanation

Goal:

- Explain selected text inside its webpage context.

Deliverables:

- Context extraction.
- AI/translation API integration.
- Response caching.
- Error and offline states.

### Phase 5: Learning Features

Goal:

- Make saved vocabulary useful over time.

Deliverables:

- Vocabulary decks.
- Review filters.
- Export.
- Optional spaced repetition.

## First Codex Task For New Project

Recommended prompt:

> Build the initial LexiLens macOS app prototype. Use SwiftUI. Create a native macOS window with sidebar navigation, Quick Lookup, Reading History, Saved Words, Sources, and Settings. Implement the static UI from `lexilens-ui-mockup.html` as closely as possible. Do not implement real dictionary lookup yet. Focus on app structure, visual fidelity, and reusable SwiftUI components.

## Non-Goals For MVP

- Full commercial-grade dictionary database.
- Multi-language learning platform.
- Account system.
- Cloud sync.
- Spaced repetition engine.
- OCR/image translation.
- PDF support.

These can come later after the web reading lookup flow feels excellent.
