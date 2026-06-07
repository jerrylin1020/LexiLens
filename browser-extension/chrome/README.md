# LexiLens Chrome Extension MVP

This unpacked extension adds an in-page LexiLens bubble for selected text.
The bubble queries the local LexiLens app at `http://127.0.0.1:17625/lookup`.

## Install locally

1. Run the macOS app once with `./script/build_and_run.sh --verify` so the `lexilens://` URL scheme is registered.
2. Open Chrome and go to `chrome://extensions`.
3. Enable Developer mode.
4. Click Load unpacked.
5. Choose this folder: `browser-extension/chrome`.

## Use

- Select text on a webpage to show the LexiLens bubble with the local dictionary result.
- Double-click a word to show the same bubble.
- Click 詳細資訊 to open the full LexiLens app.

If the local lookup service is unavailable, the bubble asks you to open LexiLens first.
