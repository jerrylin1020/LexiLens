# On-Demand Context Explanation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the browser AI context explanation on-demand — the selection bubble shows only the local dictionary and issues zero `/explain` requests until the user clicks a "語境解讀" button or presses a configurable hotkey (default `e`).

**Architecture:** A small `ContextExplanationHotkey` normalizer (the one unit-tested piece) backs a new persisted store property, surfaced to the extension via the existing `/config` endpoint. `content.js` stops auto-fetching `/explain` and instead renders a trigger button + a keydown listener that fire the existing fetch flow on demand.

**Tech Stack:** Swift 5.9 / SwiftPM / SwiftUI / XCTest; vanilla JS Chrome extension.

**Branch:** continue on `phase4-context-explanation` (this builds directly on Phase 4).

---

## File Structure

- Create `Sources/LexiLens/Services/ContextExplanationHotkey.swift` — pure normalizer (`normalize(_:) -> String`, `default = "e"`). The unit-tested unit.
- Modify `Sources/LexiLens/Stores/LexiLensStore.swift` — add persisted `contextExplanationHotkey: String`, mirroring `selectedCLIProvider`.
- Modify `Sources/LexiLens/Services/LocalLookupHTTPServer.swift` — add `contextExplanationHotkey` to `ConfigResponse` and the `/config` handler.
- Modify `Sources/LexiLens/Views/CollectionPageView.swift` — add a "觸發快捷鍵" input row to the "AI 語境解讀" section.
- Modify `browser-extension/chrome/content.js` — cache the hotkey from `/config`; replace auto-fetch with on-demand button + keydown trigger.
- Modify `browser-extension/chrome/content.css` — style the trigger button.
- Test: `Tests/LexiLensTests/ContextExplanationHotkeyTests.swift`.

---

## Task 1: Hotkey normalizer

**Files:**
- Create: `Sources/LexiLens/Services/ContextExplanationHotkey.swift`
- Test: `Tests/LexiLensTests/ContextExplanationHotkeyTests.swift`

TDD. Run tests with `swift test` (ignore any "0 tests in 0 suites" line from the swift-testing harness; read the `Test Suite '<Name>Tests'` XCTest lines).

- [ ] **Step 1: Write the failing test** at `Tests/LexiLensTests/ContextExplanationHotkeyTests.swift`:

```swift
import XCTest
@testable import LexiLens

final class ContextExplanationHotkeyTests: XCTestCase {
    func testNilFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize(nil), "e")
    }

    func testBlankFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("   "), "e")
    }

    func testUppercaseIsLowercased() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("E"), "e")
    }

    func testTakesFirstAsciiLetter() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("1a"), "a")
        XCTAssertEqual(ContextExplanationHotkey.normalize("xyz"), "x")
    }

    func testNonLetterFallsBackToDefault() {
        XCTAssertEqual(ContextExplanationHotkey.normalize("123"), "e")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test 2>&1 | grep -iE "ContextExplanationHotkey|error:"`
Expected: FAIL — `ContextExplanationHotkey` not found.

- [ ] **Step 3: Implement** `Sources/LexiLens/Services/ContextExplanationHotkey.swift`:

```swift
import Foundation

/// Normalizes the user-configured context-explanation trigger key to a single
/// lowercase ASCII letter, falling back to the default when input is empty or
/// has no usable letter.
enum ContextExplanationHotkey {
    static let `default` = "e"

    static func normalize(_ raw: String?) -> String {
        guard
            let raw,
            let letter = raw.lowercased().first(where: { $0.isLetter && $0.isASCII })
        else {
            return Self.default
        }
        return String(letter)
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test 2>&1 | grep -iE "ContextExplanationHotkey|Executed"`
Expected: 5 ContextExplanationHotkey tests pass; full suite green.

- [ ] **Step 5: Commit**

```bash
git add Sources/LexiLens/Services/ContextExplanationHotkey.swift Tests/LexiLensTests/ContextExplanationHotkeyTests.swift
git commit -m "feat: add context explanation hotkey normalizer"
```

---

## Task 2: Persist the hotkey in the store

**Files:**
- Modify: `Sources/LexiLens/Stores/LexiLensStore.swift`

Mirror `selectedCLIProvider` exactly (it is the template throughout this file). Read the file first to confirm line numbers; the anchors below are approximate.

- [ ] **Step 1: Add the UserDefaults key** to `enum LexiLensPreferences` (next to `selectedCLIProviderKey`, ~line 72):

```swift
    static let contextExplanationHotkeyKey = "LexiLensContextExplanationHotkey"
```

- [ ] **Step 2: Add the published property** after the `selectedCLIProvider` property block (~line 136-141):

```swift
    @Published var contextExplanationHotkey: String {
        didSet {
            persist()
            defaults.set(contextExplanationHotkey, forKey: LexiLensPreferences.contextExplanationHotkeyKey)
        }
    }
```

- [ ] **Step 3: Add to the `Snapshot` struct** (~line 584-660): add the stored field next to `selectedCLIProvider` (~line 599), the `CodingKeys` case next to `selectedCLIProvider` (~line 617), the memberwise-init parameter (~line 636) and assignment (~line 653), and the `decodeIfPresent` line in the decoder init (~line 673). Concretely:

Field:
```swift
    let contextExplanationHotkey: String
```
CodingKeys case:
```swift
        case contextExplanationHotkey
```
Memberwise init parameter (after `selectedCLIProvider: CLIProviderKind?,`):
```swift
        contextExplanationHotkey: String,
```
Memberwise init assignment:
```swift
        self.contextExplanationHotkey = contextExplanationHotkey
```
Decoder (next to the `selectedCLIProvider` decode line ~673):
```swift
        contextExplanationHotkey = try container.decodeIfPresent(String.self, forKey: .contextExplanationHotkey) ?? ContextExplanationHotkey.default
```

- [ ] **Step 4: Initialize the store property in BOTH load branches and the snapshot builder.**

Snapshot-load branch (next to `selectedCLIProvider = snapshot.selectedCLIProvider`, ~line 201):
```swift
            contextExplanationHotkey = snapshot.contextExplanationHotkey
```
Defaults/else branch (next to the `selectedCLIProvider = defaults.string(...)` block, ~line 223):
```swift
            contextExplanationHotkey = ContextExplanationHotkey.normalize(defaults.string(forKey: LexiLensPreferences.contextExplanationHotkeyKey))
```
Post-init defaults sync (next to `defaults.set(selectedCLIProvider?.rawValue, ...)`, ~line 232):
```swift
        defaults.set(contextExplanationHotkey, forKey: LexiLensPreferences.contextExplanationHotkeyKey)
```
Snapshot builder (next to `selectedCLIProvider: selectedCLIProvider,`, ~line 543):
```swift
            contextExplanationHotkey: contextExplanationHotkey,
```

(If the compiler complains a stored property is used before initialization, place the assignment in the same relative position as `selectedCLIProvider` in that same initializer — match its ordering exactly.)

- [ ] **Step 5: Build + test + commit**

Run: `swift build` (no errors) and `swift test 2>&1 | grep -iE "Executed|failed|error:"` (suite green).

```bash
git add Sources/LexiLens/Stores/LexiLensStore.swift
git commit -m "feat: persist context explanation hotkey"
```

---

## Task 3: Expose the hotkey via /config

**Files:**
- Modify: `Sources/LexiLens/Services/LocalLookupHTTPServer.swift`

- [ ] **Step 1: Extend `ConfigResponse`** (currently at ~line 409):

```swift
private struct ConfigResponse: Encodable {
    let webSelectionTriggerMode: String
    let contextExplanationHotkey: String
}
```

- [ ] **Step 2: Populate it in the `/config` handler** (currently ~line 68-71). Replace the existing block:

```swift
        if rawPath.hasPrefix("/config") {
            let mode = UserDefaults.standard.string(forKey: LexiLensPreferences.webSelectionTriggerModeKey)
                .flatMap(WebSelectionTriggerMode.init(rawValue:)) ?? .automatic
            return httpResponse(status: "200 OK", body: ConfigResponse(webSelectionTriggerMode: mode.rawValue))
        }
```
with:
```swift
        if rawPath.hasPrefix("/config") {
            let mode = UserDefaults.standard.string(forKey: LexiLensPreferences.webSelectionTriggerModeKey)
                .flatMap(WebSelectionTriggerMode.init(rawValue:)) ?? .automatic
            let hotkey = ContextExplanationHotkey.normalize(
                UserDefaults.standard.string(forKey: LexiLensPreferences.contextExplanationHotkeyKey)
            )
            return httpResponse(status: "200 OK", body: ConfigResponse(
                webSelectionTriggerMode: mode.rawValue,
                contextExplanationHotkey: hotkey
            ))
        }
```

- [ ] **Step 3: Build + verify the endpoint**

Run: `swift build` (no errors). Then with the app running (`make run`):
`curl -s http://127.0.0.1:17625/config`
Expected JSON includes `"contextExplanationHotkey":"e"` (or whatever is set).

- [ ] **Step 4: Commit**

```bash
git add Sources/LexiLens/Services/LocalLookupHTTPServer.swift
git commit -m "feat: return context explanation hotkey from /config"
```

---

## Task 4: Settings UI — hotkey input row

**Files:**
- Modify: `Sources/LexiLens/Views/CollectionPageView.swift`

Add a "觸發快捷鍵" row to the existing `contextExplanationSection` in `StaticSettingsPageView`. Read that section first to match its styling (`LexiLensTheme` tokens, fonts). `store` is `@ObservedObject var store: LexiLensStore`. SwiftUI work — verify by `swift build` (cannot launch GUI here).

- [ ] **Step 1: Add the row** inside `contextExplanationSection`, below the "重新掃描 / 測試" button `HStack`. A single-letter `TextField` bound to the store, normalized on change:

```swift
            HStack {
                Text("觸發快捷鍵")
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                Spacer()
                TextField("e", text: Binding(
                    get: { store.contextExplanationHotkey },
                    set: { store.contextExplanationHotkey = ContextExplanationHotkey.normalize($0) }
                ))
                .frame(width: 44)
                .multilineTextAlignment(.center)
                .textFieldStyle(.roundedBorder)
            }
            Text("在選字氣泡中按此鍵(或點按鈕)才會呼叫 AI 解讀,平常不會用到 AI。")
                .font(.system(size: 11))
                .foregroundStyle(LexiLensTheme.muted)
```

(Adjust `.font`/color tokens to match neighbors if these specific ones differ; the existing section already uses `LexiLensTheme.muted` per Phase 4.)

- [ ] **Step 2: Build + verify**

Run: `swift build` (no errors) and `swift test 2>&1 | grep -iE "Executed|failed"` (suite green).

- [ ] **Step 3: Commit**

```bash
git add Sources/LexiLens/Views/CollectionPageView.swift
git commit -m "feat: add context explanation hotkey setting"
```

---

## Task 5: Browser — on-demand trigger

**Files:**
- Modify: `browser-extension/chrome/content.js`
- Modify: `browser-extension/chrome/content.css`

No automated test; verify by inspection + manual E2E. Read `content.js` around the config-fetch (`webSelectionTriggerMode`, ~line 77-97) and the current `/explain` block in `lookupInline` (~line 344-369) first.

- [ ] **Step 1: Cache the hotkey from /config.** Find the module-scoped declaration of `cachedTriggerMode` near the top of the IIFE and add a sibling, declared the same way (`let`/`var` — match it):

```javascript
  let cachedHotkey = "e";
```

In `webSelectionTriggerMode()` (~line 88-89), after `const config = await response.json();`, add:
```javascript
      cachedHotkey = (typeof config.contextExplanationHotkey === "string" && config.contextExplanationHotkey.trim())
        ? config.contextExplanationHotkey.trim().toLowerCase()
        : "e";
```
And in its `catch` block (~line 91-93) add:
```javascript
      cachedHotkey = "e";
```

- [ ] **Step 2: Replace the auto-fetch block** in `lookupInline`. Remove the existing block (currently ~line 344-369, from `const sentence = surroundingSentence(text);` through the `.catch(...)` of the `fetch(/explain)`), and replace with:

```javascript
      const sentence = surroundingSentence(text);
      const word = matchedQuery || text;
      const hotkey = cachedHotkey || "e";

      const contextEl = document.createElement("div");
      contextEl.className = "lexilens-context";
      contextEl.innerHTML = `
        <div class="lexilens-context-title">語境解讀</div>
        <button type="button" class="lexilens-context-trigger">語境解讀 (${hotkey.toUpperCase()})</button>
        <div class="lexilens-context-body"></div>
      `;
      body.appendChild(contextEl);
      const triggerButton = contextEl.querySelector(".lexilens-context-trigger");
      const contextBody = contextEl.querySelector(".lexilens-context-body");

      let triggered = false;
      function runExplain() {
        if (triggered) {
          return;
        }
        triggered = true;
        triggerButton.remove();
        document.removeEventListener("keydown", onHotkey, true);
        contextBody.innerHTML = `<div class="lexilens-loading">解讀中…</div>`;
        fetch(`http://127.0.0.1:17625/explain?word=${encodeURIComponent(word)}&sentence=${encodeURIComponent(sentence)}`, {
          method: "GET",
          cache: "no-store"
        })
          .then((r) => r.json())
          .then((data) => {
            if (data.status === "explained" && data.explanation) {
              contextBody.textContent = data.explanation;
            } else if (data.status === "timedOut") {
              contextBody.innerHTML = `<span class="lexilens-muted">語境解讀逾時。</span>`;
            } else if (data.status === "unavailable") {
              contextBody.innerHTML = `<span class="lexilens-muted">未設定 AI CLI,請在 LexiLens 設定中選擇。</span>`;
            } else {
              contextBody.innerHTML = `<span class="lexilens-muted">語境解讀失敗。</span>`;
            }
          })
          .catch(() => {
            contextBody.innerHTML = `<span class="lexilens-muted">無法連線到 LexiLens。</span>`;
          });
      }
      function onHotkey(event) {
        if (!document.documentElement.contains(contextEl)) {
          document.removeEventListener("keydown", onHotkey, true);
          return;
        }
        const active = document.activeElement;
        if (active && (active.tagName === "INPUT" || active.tagName === "TEXTAREA" || active.isContentEditable)) {
          return;
        }
        if (event.key && event.key.toLowerCase() === (cachedHotkey || "e")) {
          event.preventDefault();
          runExplain();
        }
      }
      triggerButton.addEventListener("click", runExplain);
      document.addEventListener("keydown", onHotkey, true);
```

Note: `onHotkey` self-removes its listener once its `contextEl` is no longer in the DOM (covers bubble dismissal/replacement). This keeps cleanup local without touching `removeBubble`.

- [ ] **Step 3: Add CSS** to `content.css` (scope under `#lexilens-web-lookup-bubble` to match the file's convention):

```css
#lexilens-web-lookup-bubble .lexilens-context-trigger {
  margin-top: 4px;
  padding: 4px 10px;
  font-size: 12px;
  font-weight: 600;
  color: #b45309;
  background: rgba(180, 83, 9, 0.08);
  border: 1px solid rgba(180, 83, 9, 0.25);
  border-radius: 6px;
  cursor: pointer;
}
#lexilens-web-lookup-bubble .lexilens-context-trigger:hover {
  background: rgba(180, 83, 9, 0.16);
}
```

- [ ] **Step 4: Manual end-to-end verification**

1. `make run`; in Settings pick a working provider (Claude Code or Codex); set the hotkey (default `e`).
2. Reload the extension at `chrome://extensions`; refresh a web page.
3. Open DevTools → Network. Select an English word in a sentence.
   - Expected: bubble shows the dictionary result + a "語境解讀 (E)" button. **No `/explain` request** appears in Network.
4. Press `e` (or click the button).
   - Expected: the `/explain` request fires now; "解讀中…" → Traditional Chinese explanation. The button disappears; pressing `e` again does nothing.
5. Change the hotkey in Settings to e.g. `x`, refresh the page, select a word — the button reads "語境解讀 (X)" and `x` triggers it.

- [ ] **Step 5: Commit**

```bash
git add browser-extension/chrome/content.js browser-extension/chrome/content.css
git commit -m "feat: make context explanation on-demand via button and hotkey"
```

---

## Self-Review

**Spec coverage:**
- On-demand, zero `/explain` until user acts → Task 5 (auto-fetch removed; button/hotkey gate) ✓
- Button AND configurable hotkey → Task 5 (button + keydown listener) ✓
- Single-letter hotkey, default `e`, configurable in Settings → Tasks 1 (normalizer), 2 (persist), 4 (UI) ✓
- No master toggle; button always present → Task 5 (no toggle; button always rendered on dictionary hit) ✓
- Hotkey delivered via `/config` → Task 3 + Task 5 step 1 ✓
- Fallback to `e` on blank/invalid (server and extension) → Task 1 normalizer used in Task 3; Task 5 step 1 extension fallback ✓
- Triggers at most once per bubble → Task 5 (`triggered` flag, button + listener removed) ✓
- Single unit test for fallback → Task 1 ✓
- No-provider path still returns `unavailable` → unchanged status handling in Task 5 ✓

**Placeholder scan:** No TBD/TODO; every code step has complete code. Store edits (Task 2) use "~line" anchors with exact code to insert because the file is large and line numbers shift as edits are applied — these are explicit positioning instructions, not placeholders.

**Type consistency:** `ContextExplanationHotkey.normalize(_:)` / `.default`, `LexiLensPreferences.contextExplanationHotkeyKey`, store `contextExplanationHotkey: String`, `Snapshot.contextExplanationHotkey`, `ConfigResponse.contextExplanationHotkey`, and the JSON field `contextExplanationHotkey` are named consistently across all tasks and match the extension's `config.contextExplanationHotkey` read.
