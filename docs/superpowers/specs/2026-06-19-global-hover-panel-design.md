# Global Hover Panel for Selected Text Lookup

Date: 2026-06-19
Status: Approved (design)

## Goal

Currently, the in-page floating bubble window is only supported inside Google Chrome via the Chrome extension Content Script. In other browsers (Safari, Firefox) or non-browser applications (PDF readers, text editors), users cannot see a floating bubble immediately upon text selection.

To solve this, implement a **Native macOS Global Hover Panel** triggered by the existing "Lookup Selected Text" global hotkey (`selectedTextLookupShortcut`). When pressed, the app grabs the selected text, resolves the definition, and displays it in a native borderless panel right next to the mouse cursor, behaving similarly to the Chrome extension bubble.

The existing Menu Bar lookup panel (triggered via clicking the Status Bar icon or pressing the Menu Bar shortcut `menuBarLookupShortcut`) must remain intact.

## Scope Decisions

| Decision | Choice |
| --- | --- |
| Trigger Mechanism | Global hotkey (`selectedTextLookupShortcut`), NOT global mouseup (YAGNI / avoiding CGEventTap complexity & security prompts) |
| UI Component | Native custom `NSPanel` wrapping a compact SwiftUI view |
| Window Focus | Non-activating (`.nonactivatingPanel`) so the user's active application does not lose focus |
| Position | Positioned near `NSEvent.mouseLocation` with screen boundary clamping |
| Dismissal | Closes when user clicks outside the panel, presses `Esc`, or triggers a new lookup |

## §1 Native Window Component (`HoverPanel` & `HoverPanelController`)

Create a custom window controller `HoverPanelController` managing a custom `NSPanel` subclass named `HoverPanel`.

### `HoverPanel` Configuration

- **Style Mask**: `[.borderless, .nonactivatingPanel]`
- **Backing Store**: `.buffered`
- **Level**: `.floating` (above other application windows but not blocking full-screen apps if they are key)
- **Opaque**: `false` (transparent window background)
- **Background Color**: `.clear`
- **Has Shadow**: `true`
- **Collection Behavior**: `[.canJoinAllSpaces, .ignoresCycle]` (so it displays over full-screen apps and spaces)

### `HoverPanelController` Interface

- Singleton or `MenuBarController`-owned instance.
- Methods:
  - `show(word: String, at location: NSPoint, store: LexiLensStore)`
  - `close()`
- Lifecycle & Event Monitor:
  - When shown, register a global click monitor:
    ```swift
    localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
        if event.type == .keyDown && event.keyCode == 53 { // Esc
            self?.close()
            return nil
        }
        return event
    }
    globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
        // Close if click is outside the panel's window frame
        self?.close()
    }
    ```
  - When closed, unregister these event monitors to prevent memory leaks and unnecessary event intercepts.

### Positioning & Clamping

Determine the window frame based on `NSEvent.mouseLocation`:
- Width: `340` (fixed)
- Height: Auto-sizing based on SwiftUI contents (or starting at a default height like `180` and resizing dynamically).
- Origin X: `mouseLocation.x - width / 2`
- Origin Y: `mouseLocation.y - height - 12` (below the cursor).
- **Boundary Clamping**:
  - Fetch the target screen using `NSScreen.screens` containing the mouse coordinates.
  - Keep the frame within `screen.visibleFrame` (accounting for Dock and Menu Bar).
  - If the cursor is close to the bottom of the screen, flip the window to display **above** the cursor: `originY = mouseLocation.y + 12`.

## §2 SwiftUI View (`HoverLookupView`)

Create a new SwiftUI view `HoverLookupView` tailored for the compact floating popup:
- Displays:
  - Target word / phrase.
  - Pronunciation / IPA and a play speaker button (reusing `store.playPronunciation`).
  - Traditional Chinese definition and translation.
  - Source badge (e.g. WordNet / CC-CEDICT).
  - Action row:
    - **Bookmark / Save button**: toggle save in `LexiLensStore`.
    - **AI Context Explanation button**: on-demand explanation trigger (reusing the `/explain` logic, displaying "解讀中..." or the Traditional Chinese contextual explanation inline).
- Reuses `LexiLensTheme` typography and color tokens.

## §3 Integration with `MenuBarController`

Modify [MenuBarController.swift](file:///Users/jerrylin/Documents/GitHub/LexiLens/Sources/LexiLens/App/MenuBarController.swift):
- Inside `lookupSelectedText()`:
  - When selected text is successfully extracted:
    ```swift
    // Instead of:
    // store?.performLookup(selectedText)
    // showPopover()
    
    // Call the new panel controller:
    HoverPanelController.shared.show(word: selectedText, at: NSEvent.mouseLocation, store: store)
    ```
- The status bar click handler (`togglePopoverFromStatusItem`) and the standard menu-bar-only hotkey handler continue to call `showPopover()`.

## §4 Non-Goals

- Global mouse-drag listener without hotkey.
- Drag-and-drop support inside the hover panel.
- Multi-window hover panels (only one active hover panel is displayed at any time).
