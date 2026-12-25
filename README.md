# LexiLens

A native **macOS SwiftUI** vocabulary and reading assistant for fast English lookup while reading on the web. Built with SwiftUI, a menu bar quick-lookup panel, a local SQLite dictionary index, AI-powered contextual explanations (supporting Claude Code, OpenAI Codex, and Google Antigravity CLI providers), spaced-repetition flashcards, Anki export, and a companion Chrome extension.

## Key Features

- **Native macOS SwiftUI App:** Clean desktop interface featuring Quick Lookup, Reading History, Saved Words, Flashcard Review (SM-2 spaced repetition), Learning Stats, Sources, and Settings.
- **Menu Bar Quick Lookup:** Global hotkey-triggered floating lookup panel for instant word lookup from any app.
- **Local SQLite Dictionary Index:** Fast offline lookups with support for importing local dictionaries (LexiLens JSON, ECDICT CSV, CC-CEDICT `.u8`/`.txt`).
- **AI Contextual Explanation:** On-demand in-context word explanations and sentence translation powered by local AI CLI providers (**Claude Code**, **OpenAI Codex**, **Google Antigravity**).
- **Chrome Companion Extension:** Floating in-page lookup bubble for selected text, synced directly with the macOS app over local HTTP (`http://127.0.0.1:17625`).
- **Anki Export & Bilingual UI:** Export saved vocabulary to Anki and switch seamlessly between Traditional Chinese and English interfaces.

## Tech Stack

- **Desktop App:** Swift 5.9+, SwiftUI, SwiftPM, SQLite, macOS 14+
- **Browser Integration:** Chrome Extension (Manifest V3), Local HTTP Server (`Network.framework`), `lexilens://` URL scheme
- **AI Integration:** Local CLI provider adapters (Claude Code, OpenAI Codex, Google Antigravity)

## Project Structure

```text
LexiLens/
├── Sources/LexiLens/
│   ├── App/                 # App entry point & MenuBarController
│   ├── Models/              # Vocabulary, lookup, and review models
│   ├── Services/            # SQLite index, local HTTP server, OCR, Anki, AI CLI providers
│   ├── Stores/              # Observable app state store
│   ├── Support/             # HoverPanel, theming, text converters
│   └── Views/               # SwiftUI views & flashcard review UI
├── Tests/LexiLensTests/     # Swift unit & smoke tests
├── browser-extension/chrome/# Unpacked Chrome extension
├── script/                  # Build, app-bundle packaging, and DMG scripts
├── Makefile                 # Local build & install targets
└── Package.swift
```

## Requirements

- macOS 14 (Sonoma) or later
- Swift 5.9 or later
- Google Chrome (optional, for the browser extension)

## Build & Run Locally

```bash
git clone https://github.com/jerrylin1020/LexiLens.git
cd LexiLens
make run
```

Other useful `make` targets:

```bash
make build           # Build debug .app bundle at dist/LexiLens.app
make build-release   # Build release .app bundle at dist/LexiLens.app
make verify          # Build, run smoke tests, and verify app launch
make install-local   # Build release and install to /Applications/LexiLens.app
make reinstall       # Build release, install to /Applications, and launch
make clean           # Remove .build/ and dist/
```

## Chrome Extension Setup

1. Launch the macOS app (`make run` or `make reinstall`).
2. Open Chrome and navigate to `chrome://extensions`.
3. Enable **Developer mode** and click **Load unpacked**.
4. Select `browser-extension/chrome`.
5. Refresh any open web page and highlight a word to trigger the lookup bubble.

## macOS Permissions

For global selected-text lookup and browser integration, grant permissions in **System Settings → Privacy & Security**:
- **Accessibility** (輔助使用)
- **Automation** (自動化)
