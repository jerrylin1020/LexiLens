# Context Explanation: On-Demand Trigger

Date: 2026-06-09
Status: Approved (design)

## Goal

Phase 4 currently fires the AI context explanation (`/explain`) automatically on
every browser dictionary hit. This wastes tokens, since most lookups are
satisfied by the local dictionary alone. Change it to **on-demand**: the
selection bubble shows only the local dictionary by default and issues **zero**
AI requests until the user explicitly asks for a context explanation.

## Scope Decisions

| Decision | Choice |
| --- | --- |
| Trigger model | On-demand (after the bubble is showing), not hold-to-trigger during selection |
| Trigger mechanism | Both a button in the bubble AND a configurable hotkey |
| Hotkey | Single letter key, configurable in Settings, default `e` |
| Master on/off toggle | None — the button is always present; on-demand already means no AI fires until acted upon |
| Hotkey scope | Single-letter keys only; no modifier combos, no conflict detection (YAGNI) |

## §1 Browser Bubble Behavior

Modify `lookupInline` in `browser-extension/chrome/content.js`:

- The local dictionary result returns instantly, as today.
- **Remove** the current unconditional `fetch(/explain)`.
- Instead, append a `.lexilens-context` block containing a button labeled
  "語境解讀 (E)" (the letter reflects the configured hotkey) plus an empty result
  container.
- Triggering — clicking the button **or** pressing the configured hotkey while
  the bubble is open — runs the existing `/explain` fetch flow (show "解讀中…",
  then fill in the explanation / timeout / failure message). The status-handling
  logic is unchanged from Phase 4.
- After triggering once, remove the button (and its hotkey listener) so the same
  bubble cannot re-fire the request; the result stays in place.
- The hotkey listener is active only while the bubble exists and the button is
  still present. On a matching keypress, call `preventDefault()` so it does not
  disturb the page.

Hotkey delivery to the browser reuses the existing `/config` mechanism (the
extension already fetches `/config` for `webSelectionTriggerMode`). `/config`
gains a `contextExplanationHotkey` field that the extension reads and caches
alongside the trigger mode.

## §2 Settings + /config Plumbing

**Store** (`Sources/LexiLens/Stores/LexiLensStore.swift`):
- Add `@Published var contextExplanationHotkey: String`, default `"e"`,
  persisted the same way as `selectedCLIProvider` / `webSelectionTriggerMode`:
  included in the Codable snapshot AND written to a dedicated UserDefaults key
  `LexiLensContextExplanationHotkeyKey` (so the HTTP server can read it without
  the store).

**Settings UI** (`Sources/LexiLens/Views/CollectionPageView.swift`, the "AI 語境解讀"
section): add a "觸發快捷鍵" row below the provider list — a simple single-letter
input (restricted to a–z), default `E`.

**`/config` endpoint** (`Sources/LexiLens/Services/LocalLookupHTTPServer.swift`):
`ConfigResponse` gains `contextExplanationHotkey`, read from the dedicated
UserDefaults key, falling back to `"e"` when unset or blank.

YAGNI: hotkey supports a single letter key only; no modifier combinations, no
conflict detection.

## §3 Error States, Testing

Boundary states:
- No provider selected / not detected: the button still shows; pressing it
  triggers `/explain`, which returns `unavailable` → "未設定 AI CLI" (unchanged).
- Hotkey field cleared or set to an invalid value: `/config` falls back to `"e"`;
  the extension also falls back to `"e"` if it receives a blank value.
- The bubble's button triggers at most once (button + hotkey listener removed
  after the first trigger).

Testing:
- Swift side is small (one extra `/config` field, one persisted store property),
  matching the existing Phase 4 patterns; rely on `swift build` + the existing
  suite for regression. Add one small unit test for the hotkey fallback (blank →
  `"e"`).
- Browser side (content.js) has no automated tests; verify manually end-to-end:
  select text → only dictionary + button appear, no `/explain` request in the
  Network tab → click the button or press the hotkey → `/explain` request fires
  and the explanation renders.

This is a follow-on enhancement to Phase 4 and does not modify the Phase 4
spec/plan.

## Non-Goals

- Master enable/disable toggle for the feature
- Modifier-key combinations or hotkey conflict detection
- Hold-to-trigger during selection
- Changing the app / menu-bar manual lookup behavior (still no AI there)
