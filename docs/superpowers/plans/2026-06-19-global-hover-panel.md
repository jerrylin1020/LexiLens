# Global Hover Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement a native macOS global hovering popup window (HUD style NSPanel) for selected text lookup, triggered via the global shortcut (`selectedTextLookupShortcut`), without modifying the existing status bar popover.

**Architecture:** Create a subclass of `NSPanel` named `HoverPanel` managed by a singleton `HoverPanelController`. The panel will host a compact SwiftUI view `HoverLookupView` via `NSHostingView`. It will position itself near `NSEvent.mouseLocation` clamped to the active screen bounds, and auto-dismiss on clicking outside or pressing `Esc`.

**Tech Stack:** Swift 5.9, AppKit, SwiftUI, XCTest.

---

## File Structure

- Create `Sources/LexiLens/Support/HoverPanel.swift` — Contains `HoverPanel` (subclass of `NSPanel`) and `HoverPanelController` (manages lifecycle, sizing, boundary clamping, and click/key events).
- Create `Sources/LexiLens/Views/HoverLookupView.swift` — SwiftUI view displaying query details, pronunciation, local definition, save status, and on-demand AI explanation button.
- Modify `Sources/LexiLens/App/MenuBarController.swift` — Route selection hotkey triggering to `HoverPanelController` instead of `showPopover()`.
- Create `Tests/LexiLensTests/HoverPanelTests.swift` — Unit tests for positioning math and clamping logic.

---

## Task 1: HoverPanel and HoverPanelController

**Files:**
- Create: `Sources/LexiLens/Support/HoverPanel.swift`
- Test: `Tests/LexiLensTests/HoverPanelTests.swift`

Implement the custom `NSPanel` and its controller, including boundary clamping mathematics (tested via unit tests).

- [ ] **Step 1: Write the failing tests for positioning and clamping** in `Tests/LexiLensTests/HoverPanelTests.swift`:

```swift
import XCTest
@testable import LexiLens

final class HoverPanelTests: XCTestCase {
    func testClampingToScreenKeepPanelFullyVisible() {
        let screenSize = NSSize(width: 1920, height: 1080)
        let visibleFrame = NSRect(x: 0, y: 0, width: 1920, height: 1040) // 40pt menu bar at top
        
        let panelSize = NSSize(width: 340, height: 200)
        
        // Test case 1: Center position (no clamping needed)
        let pos1 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 960, y: 540),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos1.width, 340)
        XCTAssertEqual(pos1.height, 200)
        XCTAssertEqual(pos1.midX, 960)
        XCTAssertEqual(pos1.maxY, 540 - 12) // Displays below cursor by default
        
        // Test case 2: Near bottom edge (should flip to display above cursor)
        let pos2 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 960, y: 80),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos2.minY, 80 + 12) // Displays above cursor
        
        // Test case 3: Near right edge (should clamp to right margin)
        let pos3 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 1900, y: 500),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos3.maxX, 1920)
        
        // Test case 4: Near left edge (should clamp to left margin)
        let pos4 = HoverPanelPositioner.calculateFrame(
            mouseLocation: NSPoint(x: 20, y: 500),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        XCTAssertEqual(pos4.minX, 0)
    }
}
```

- [ ] **Step 2: Run tests to verify failure**

Run: `swift test --filter HoverPanelTests`
Expected: FAIL (types not found)

- [ ] **Step 3: Implement HoverPanelPositioner, HoverPanel, and HoverPanelController** in `Sources/LexiLens/Support/HoverPanel.swift`:

```swift
import AppKit
import SwiftUI

enum HoverPanelPositioner {
    static func calculateFrame(mouseLocation: NSPoint, panelSize: NSSize, visibleFrame: NSRect) -> NSRect {
        var x = mouseLocation.x - panelSize.width / 2
        
        // Check if there is enough space below the cursor
        let spaceBelow = mouseLocation.y - visibleFrame.minY
        let showAbove = spaceBelow < (panelSize.height + 30)
        
        let y = showAbove 
            ? mouseLocation.y + 12 
            : mouseLocation.y - panelSize.height - 12
            
        var rect = NSRect(origin: NSPoint(x: x, y: y), size: panelSize)
        
        // Clamp horizontal
        if rect.minX < visibleFrame.minX {
            rect.origin.x = visibleFrame.minX
        } else if rect.maxX > visibleFrame.maxX {
            rect.origin.x = visibleFrame.maxX - panelSize.width
        }
        
        // Clamp vertical
        if rect.minY < visibleFrame.minY {
            rect.origin.y = visibleFrame.minY
        } else if rect.maxY > visibleFrame.maxY {
            rect.origin.y = visibleFrame.maxY - panelSize.height
        }
        
        return rect
    }
}

final class HoverPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        self.hidesOnDeactivate = false
    }
}

@MainActor
final class HoverPanelController: NSObject {
    static let shared = HoverPanelController()
    
    private var panel: HoverPanel?
    private var globalClickMonitor: Any?
    private var localEventMonitor: Any?
    private var store: LexiLensStore?
    
    func show(word: String, at mouseLocation: NSPoint, store: LexiLensStore) {
        self.store = store
        
        // Close existing panel first
        close()
        
        // Run database lookup
        store.menuBarMessage = nil
        store.menuBarQuery = word
        store.performLookup(word)
        
        let panelSize = NSSize(width: 340, height: 210)
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let frame = HoverPanelPositioner.calculateFrame(
            mouseLocation: mouseLocation,
            panelSize: panelSize,
            visibleFrame: screen.visibleFrame
        )
        
        let contentView = HoverLookupView(store: store, query: word, onClose: { [weak self] in
            self?.close()
        })
        
        let hostingView = NSHostingView(rootView: contentView)
        hostingView.frame = NSRect(origin: .zero, size: panelSize)
        
        let panel = HoverPanel(contentRect: frame)
        panel.contentView = hostingView
        
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        
        // Monitor clicks outside window to dismiss
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.close()
        }
        
        // Monitor Esc key inside panel view
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 { // Esc key code
                self?.close()
                return nil
            }
            return event
        }
    }
    
    func close() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
        panel?.orderOut(nil)
        panel = nil
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter HoverPanelTests`
Expected: PASS (1 test)

- [ ] **Step 5: Commit**

```bash
git add Sources/LexiLens/Support/HoverPanel.swift Tests/LexiLensTests/HoverPanelTests.swift
git commit -m "feat: add HoverPanel and HoverPanelController with clamping and auto-dismissal"
```

---

## Task 2: HoverLookupView SwiftUI View

**Files:**
- Create: `Sources/LexiLens/Views/HoverLookupView.swift`

Implement the compact SwiftUI card view that displays definitions, pronunciation speaker, bookmark toggle, and an on-demand AI explanation button.

- [ ] **Step 1: Create `HoverLookupView.swift`**:

```swift
import SwiftUI

struct HoverLookupView: View {
    @ObservedObject var store: LexiLensStore
    let query: String
    let onClose: () -> Void
    
    @State private var isExplaining = false
    @State private var explanationText: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerRow
            
            Divider()
            
            resultContent
            
            actionRow
        }
        .padding(12)
        .frame(width: 340)
        .foregroundStyle(LexiLensTheme.ink)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(red: 0.973, green: 0.976, blue: 0.973))
                .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
    
    private var headerRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(LexiLensTheme.teal)
            Text(store.language == .traditionalChinese ? "選字查詢" : "Hover Lookup")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(LexiLensTheme.muted)
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.muted)
            }
            .buttonStyle(.plain)
        }
    }
    
    @ViewBuilder
    private var resultContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                switch store.lookupPhase {
                case let .result(match):
                    let entry = match.entry
                    HStack(spacing: 6) {
                        Text(entry.query)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(LexiLensTheme.ink)
                            .lineLimit(1)
                        
                        Button {
                            store.playPronunciation(for: entry.query)
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 11))
                                .frame(width: 20, height: 20)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(LexiLensTheme.teal)
                        .background(LexiLensTheme.tealSoft)
                        .clipShape(Circle())
                        
                        Spacer()
                    }
                    
                    Text(entry.translation)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.ink)
                        .lineSpacing(2)
                        .lineLimit(2)
                    
                    if !entry.phonetic.isEmpty {
                        Text(entry.phonetic)
                            .font(.system(size: 11))
                            .foregroundStyle(LexiLensTheme.muted)
                            .lineLimit(1)
                    }
                    
                    if let explanationText {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.language == .traditionalChinese ? "語境解讀" : "Context Meaning")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(LexiLensTheme.amber)
                            Text(explanationText)
                                .font(.system(size: 11))
                                .foregroundStyle(LexiLensTheme.ink)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(LexiLensTheme.amberSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else if isExplaining {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(store.language == .traditionalChinese ? "解讀中…" : "Explaining…")
                                .font(.system(size: 11))
                                .foregroundStyle(LexiLensTheme.muted)
                        }
                        .padding(.vertical, 4)
                    }
                    
                case let .loading(text):
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("\(store.language == .traditionalChinese ? "查詢中" : "Looking up") \(text)...")
                            .font(.system(size: 12))
                    }
                    
                case let .notFound(text):
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.language == .traditionalChinese ? "找不到結果" : "No result found")
                            .font(.system(size: 13, weight: .bold))
                        Text(text)
                            .font(.system(size: 11))
                            .foregroundStyle(LexiLensTheme.muted)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 120)
    }
    
    private var actionRow: some View {
        HStack {
            // Save Button
            Button {
                store.toggleSelectedLookupSaved()
            } label: {
                Label(
                    store.savedLookupIDs.contains(store.selectedLookupID)
                        ? (store.language == .traditionalChinese ? "已儲存" : "Saved")
                        : (store.language == .traditionalChinese ? "儲存" : "Save"),
                    systemImage: store.savedLookupIDs.contains(store.selectedLookupID) ? "star.fill" : "star"
                )
                .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .disabled(!hasResult)
            
            Spacer()
            
            // AI Context Explanation Button
            if case .result(let match) = store.lookupPhase, store.selectedCLIProvider != nil, explanationText == nil && !isExplaining {
                let word = match.entry.query
                Button {
                    triggerExplanation(word: word)
                } label: {
                    let hotkey = store.contextExplanationHotkey.uppercased()
                    Text(store.language == .traditionalChinese ? "語境解讀 (\(hotkey))" : "Explain (\(hotkey))")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.amber)
                }
                .buttonStyle(.bordered)
            }
        }
    }
    
    private var hasResult: Bool {
        if case .result = store.lookupPhase { return true }
        return false
    }
    
    private func triggerExplanation(word: String) {
        guard let kind = store.selectedCLIProvider, let path = CLIDetector().locate(kind) else { return }
        isExplaining = true
        
        let provider: CLIProvider = {
            switch kind {
            case .claudeCode: return ClaudeCodeProvider()
            case .codex: return CodexProvider()
            }
        }()
        
        let service = ContextExplanationService(provider: provider, runner: SubprocessRunner(), executablePath: path)
        Task { @MainActor in
            let result = await service.explain(word: word, sentence: word)
            switch result {
            case .explained(let t):
                explanationText = t
            case .timedOut:
                explanationText = store.language == .traditionalChinese ? "語境解讀逾時。" : "Explanation timed out."
            case .failed:
                explanationText = store.language == .traditionalChinese ? "語境解讀失敗。" : "Explanation failed."
            case .unavailable:
                explanationText = store.language == .traditionalChinese ? "未設定可用的 CLI" : "CLI not available."
            }
            isExplaining = false
        }
    }
}
```

- [ ] **Step 2: Build verification**

Run: `swift build`
Expected: Compile success

- [ ] **Step 3: Commit**

```bash
git add Sources/LexiLens/Views/HoverLookupView.swift
git commit -m "feat: implement HoverLookupView with compact details and AI explanation trigger"
```

---

## Task 3: MenuBarController Integration

**Files:**
- Modify: `Sources/LexiLens/App/MenuBarController.swift`

Modify the hotkey handling of selection lookup in the Menu Bar controller to fire the Hover Panel instead of the Menu Bar Popover.

- [ ] **Step 1: Locate `lookupSelectedText()` in `MenuBarController.swift` and replace the popover triggers**

In [MenuBarController.swift](file:///Users/jerrylin/Documents/GitHub/LexiLens/Sources/LexiLens/App/MenuBarController.swift), replace the occurrences of:
```swift
        if let selectedText = selectedTextFromActiveBrowser(), !selectedText.isEmpty {
            store?.menuBarMessage = nil
            store?.menuBarQuery = selectedText
            store?.performLookup(selectedText)
            showPopover()
            return
        }

        if let selectedText = selectedTextFromAccessibility(), !selectedText.isEmpty {
            store?.menuBarMessage = nil
            store?.menuBarQuery = selectedText
            store?.performLookup(selectedText)
            showPopover()
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            self.copySelectedText(from: sourceApplication) { [weak self] selectedText in
                Task { @MainActor in
                    guard let self else { return }
                    if let selectedText, !selectedText.isEmpty {
                        self.store?.menuBarMessage = nil
                        self.store?.menuBarQuery = selectedText
                        self.store?.performLookup(selectedText)
                    } else {
                        self.store?.menuBarMessage = self.selectedTextFailureMessage()
                    }
                    self.showPopover()
                }
            }
        }
```

With:

```swift
        if let selectedText = selectedTextFromActiveBrowser(), !selectedText.isEmpty {
            if let store = store {
                HoverPanelController.shared.show(word: selectedText, at: NSEvent.mouseLocation, store: store)
            }
            return
        }

        if let selectedText = selectedTextFromAccessibility(), !selectedText.isEmpty {
            if let store = store {
                HoverPanelController.shared.show(word: selectedText, at: NSEvent.mouseLocation, store: store)
            }
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            self.copySelectedText(from: sourceApplication) { [weak self] selectedText in
                Task { @MainActor in
                    guard let self else { return }
                    guard let store = self.store else { return }
                    if let selectedText, !selectedText.isEmpty {
                        HoverPanelController.shared.show(word: selectedText, at: NSEvent.mouseLocation, store: store)
                    } else {
                        // If selected text fails, display error message in Menu Bar Popover as before
                        store.menuBarMessage = self.selectedTextFailureMessage()
                        self.showPopover()
                    }
                }
            }
        }
```

- [ ] **Step 2: Build and run tests to verify compile safety**

Run: `swift build` and `swift test`
Expected: Build success and all 26 tests pass.

- [ ] **Step 3: Commit**

```bash
git add Sources/LexiLens/App/MenuBarController.swift
git commit -m "feat: route selected text hotkey trigger to HoverPanelController"
```

---

## Task 4: Verify & Package Run

**Files:**
- None (Verification step)

- [ ] **Step 1: Compile in Release mode**

Run: `make build`
Expected: Clean build of the app bundle at `dist/LexiLens.app`.

- [ ] **Step 2: Install locally and launch**

Run: `make reinstall`
Expected: Compiles, installs to `/Applications/LexiLens.app`, and launches.

- [ ] **Step 3: Manual E2E test verification**
1. Select a word in any non-Chrome app (e.g. Safari, Xcode, TextEdit, Pages).
2. Press the "Lookup Selected Text" global hotkey.
3. Verify that a compact hover panel pops up near the mouse cursor, showing the lookup result.
4. Verify clicking outside the panel closes it.
5. Press the Menu Bar shortcut or click the status bar icon: verify the standard Menu Bar Popover still works as before.
6. Verify pressing `Esc` when hover panel is shown closes the panel.
