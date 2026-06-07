# LexiLens

LexiLens is a native macOS vocabulary and reading assistant for fast English lookup while reading on the web. It combines a SwiftUI desktop app, a menu bar quick lookup panel, a local SQLite dictionary index, and an unpacked Chrome extension for in-page word bubbles.

## Features

- Native macOS SwiftUI app with Quick Lookup, Reading History, Saved Words, Sources, and Settings
- Traditional Chinese and English interface support
- Local SQLite dictionary lookup with imported dictionary support
- Menu bar quick lookup window with configurable hotkey
- Chrome extension that shows a floating lookup bubble for selected words
- Save and unsave words from the app, menu bar panel, or browser bubble
- Browser selection trigger settings for automatic display or Ctrl-gated display

## Requirements

- macOS 14 or later
- Swift 5.9 or later
- Google Chrome for the browser extension workflow

## Build And Run

```bash
make run
```

Useful local commands:

```bash
make build           # Build a debug app bundle at dist/LexiLens.app
make build-release   # Build a release app bundle at dist/LexiLens.app
make run             # Build debug and launch dist/LexiLens.app
make verify          # Build, run smoke test, launch, and confirm process exists
make install-local   # Build release and install to /Applications/LexiLens.app
make reinstall       # Build release, install to /Applications, and launch it
make clean           # Remove .build/ and dist/
```

The build script wraps the SwiftPM executable as a native `.app` bundle, copies the app icon and SwiftPM resources, signs the bundle locally, and registers the `lexilens://` URL scheme.

For day-to-day development, use `make run`. For testing Dock icons, macOS permissions, and browser automation prompts, use `make reinstall` so macOS sees a stable app path under `/Applications`.

## Chrome Extension

1. Run the macOS app once with `make run` or install it with `make reinstall`.
2. Open Chrome and go to `chrome://extensions`.
3. Enable Developer mode.
4. Click **Load unpacked**.
5. Select `browser-extension/chrome`.
6. Refresh any open web page before testing selection lookup.

The extension talks to the local app at `http://127.0.0.1:17625`.

## Dictionary Import

LexiLens can import local dictionary files into its SQLite index from Settings. Current prototype support includes:

- LexiLens JSON
- ECDICT CSV
- CC-CEDICT `.u8` / `.txt`

Imported dictionary data is stored locally on the Mac.

## Permissions

Some browser and selected-text workflows require macOS permissions:

- Accessibility: needed for global selected-text lookup helpers
- Automation: needed when LexiLens asks Chrome or Safari for selected text

On Traditional Chinese macOS, these are under:

`系統設定` -> `隱私權與安全性` -> `輔助使用` / `自動化`

## Project Structure

```text
Sources/LexiLens/              SwiftUI macOS app source
Sources/LexiLens/Resources/    App resources, icon, dictionary schema
browser-extension/chrome/      Unpacked Chrome extension
script/build_and_run.sh        Build and launch helper
```

## Prototype Status

This is an early prototype focused on native macOS UX, local lookup, menu bar lookup, and browser reading assistance. Packaging, notarization, Safari extension packaging, and production dictionary distribution are not yet finalized.
