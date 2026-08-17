import AppKit
import Carbon
import Combine
import SwiftUI

extension Notification.Name {
    static let lexiLensShouldCloseMenuBarPopover = Notification.Name("LexiLensShouldCloseMenuBarPopover")
    static let lexiLensShouldShowQuickLookup = Notification.Name("LexiLensShouldShowQuickLookup")
    static let lexiLensShouldShowSettings = Notification.Name("LexiLensShouldShowSettings")
}

@MainActor
final class MenuBarController: NSObject, ObservableObject, NSPopoverDelegate {
    @Published private var focusRequestID = 0
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var lastPopoverCloseTime: Date?
    private var menuBarHotKeyRef: EventHotKeyRef?
    private var selectedTextHotKeyRef: EventHotKeyRef?
    private var ocrHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var shortcutCancellable: AnyCancellable?
    private var selectedTextShortcutCancellable: AnyCancellable?
    private var ocrShortcutCancellable: AnyCancellable?
    private weak var store: LexiLensStore?
    private var selectionDebugMessages: [String] = []

    func configure(store: LexiLensStore) {
        self.store = store

        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSImage(systemSymbolName: "text.magnifyingglass", accessibilityDescription: "LexiLens")
            item.button?.target = self
            item.button?.action = #selector(handleStatusItemAction)
            item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
            statusItem = item
        }

        if popover == nil {
            let popover = NSPopover()
            popover.behavior = .transient
            popover.delegate = self
            popover.contentSize = NSSize(width: 390, height: 420)
            popover.contentViewController = NSHostingController(
                rootView: MenuBarLookupView(
                    store: store,
                    focusRequestID: focusRequestID,
                    openMainWindowAction: Self.focusMainWindow
                )
            )
            self.popover = popover
        } else {
            popover?.delegate = self
        }

        NotificationCenter.default.removeObserver(
            self,
            name: .lexiLensShouldCloseMenuBarPopover,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(closePopoverFromNotification),
            name: .lexiLensShouldCloseMenuBarPopover,
            object: nil
        )

        installHotKey(for: store.menuBarLookupShortcut, id: 1, target: &menuBarHotKeyRef)
        installHotKey(for: store.selectedTextLookupShortcut, id: 2, target: &selectedTextHotKeyRef)
        installHotKey(for: store.ocrLookupShortcut, id: 3, target: &ocrHotKeyRef)

        shortcutCancellable = store.$menuBarLookupShortcut
            .removeDuplicates()
            .sink { [weak self] preset in
                Task { @MainActor in
                    guard let self else { return }
                    self.installHotKey(for: preset, id: 1, target: &self.menuBarHotKeyRef)
                }
            }
        selectedTextShortcutCancellable = store.$selectedTextLookupShortcut
            .removeDuplicates()
            .sink { [weak self] preset in
                Task { @MainActor in
                    guard let self else { return }
                    self.installHotKey(for: preset, id: 2, target: &self.selectedTextHotKeyRef)
                }
            }
        ocrShortcutCancellable = store.$ocrLookupShortcut
            .removeDuplicates()
            .sink { [weak self] preset in
                Task { @MainActor in
                    guard let self else { return }
                    self.installHotKey(for: preset, id: 3, target: &self.ocrHotKeyRef)
                }
            }
    }

    nonisolated func popoverDidClose(_ notification: Notification) {
        Task { @MainActor in
            self.lastPopoverCloseTime = Date()
        }
    }

    @objc private func handleStatusItemAction() {
        guard let currentEvent = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if currentEvent.type == .rightMouseUp || (currentEvent.type == .leftMouseUp && currentEvent.modifierFlags.contains(.control)) {
            showStatusContextMenu()
        } else {
            togglePopover()
        }
    }

    private func showStatusContextMenu() {
        popover?.performClose(nil)
        let menu = NSMenu()
        menu.addItem(
            withTitle: store?.language == .traditionalChinese ? "打開主視窗" : "Open Main Window",
            action: #selector(openMainWindowMenuItemClicked),
            keyEquivalent: "o"
        )
        menu.addItem(
            withTitle: store?.language == .traditionalChinese ? "偏好設定…" : "Preferences…",
            action: #selector(openSettingsMenuItemClicked),
            keyEquivalent: ","
        )
        menu.addItem(NSMenuItem.separator())
        menu.addItem(
            withTitle: store?.language == .traditionalChinese ? "關閉選單列視窗" : "Close Popover",
            action: #selector(closePopoverFromNotification),
            keyEquivalent: "w"
        )
        menu.addItem(
            withTitle: store?.language == .traditionalChinese ? "結束 LexiLens" : "Quit LexiLens",
            action: #selector(quitAppMenuItemClicked),
            keyEquivalent: "q"
        )

        for item in menu.items {
            item.target = self
        }

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func openMainWindowMenuItemClicked() {
        Self.focusMainWindow()
    }

    @objc private func openSettingsMenuItemClicked() {
        Self.focusSettings()
    }

    @objc private func quitAppMenuItemClicked() {
        NSApp.terminate(nil)
    }

    @objc private func togglePopoverFromStatusItem() {
        togglePopover()
    }

    @objc private func closePopoverFromNotification() {
        lastPopoverCloseTime = Date()
        popover?.close()
    }

    func togglePopover() {
        if let lastClose = lastPopoverCloseTime, Date().timeIntervalSince(lastClose) < 0.25 {
            return
        }
        if popover?.isShown == true {
            lastPopoverCloseTime = Date()
            popover?.performClose(nil)
        } else {
            showPopover()
        }
    }

    func showPopover() {
        guard let button = statusItem?.button, let popover else { return }
        focusRequestID += 1
        if let hostingController = popover.contentViewController as? NSHostingController<MenuBarLookupView>, let store {
            hostingController.rootView = MenuBarLookupView(
                store: store,
                focusRequestID: focusRequestID,
                openMainWindowAction: Self.focusMainWindow
            )
        }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func installHotKey(for preset: AppShortcut, id: UInt32, target: inout EventHotKeyRef?) {
        unregisterHotKey(&target)
        installEventHandlerIfNeeded()

        let hotKeyID = EventHotKeyID(
            signature: MenuBarController.fourCharacterCode("LXHL"),
            id: id
        )
        var newHotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            preset.carbonKeyCode,
            preset.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &newHotKeyRef
        )

        if status == noErr {
            target = newHotKeyRef
        }
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let userData else { return noErr }
                let controller = Unmanaged<MenuBarController>.fromOpaque(userData).takeUnretainedValue()
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                Task { @MainActor in
                    if status == noErr {
                        if hotKeyID.id == 2 {
                            controller.lookupSelectedText()
                        } else if hotKeyID.id == 3 {
                            controller.lookupFromOCR()
                        } else {
                            controller.showPopover()
                        }
                    }
                }
                return noErr
            },
            1,
            &eventType,
            selfPointer,
            &eventHandlerRef
        )
    }

    private func unregisterHotKey(_ hotKeyRef: inout EventHotKeyRef?) {
        if let existing = hotKeyRef {
            UnregisterEventHotKey(existing)
            hotKeyRef = nil
        }
    }

    private func lookupFromOCR() {
        guard store != nil else { return }
        OCRLookupService.shared.captureAndRecognize { [weak self] recognizedText in
            guard let self, let store = self.store else { return }
            if let recognizedText, !recognizedText.isEmpty {
                HoverPanelController.shared.show(word: recognizedText, at: NSEvent.mouseLocation, store: store)
            }
        }
    }

    private func lookupSelectedText() {
        selectionDebugMessages = []
        let sourceApplication = NSWorkspace.shared.frontmostApplication
        selectionDebugMessages.append(
            "frontmost=\(sourceApplication?.localizedName ?? "unknown") bundle=\(sourceApplication?.bundleIdentifier ?? "unknown")"
        )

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
                        store.menuBarMessage = self.selectedTextFailureMessage()
                        self.showPopover()
                    }
                }
            }
        }
    }

    private func selectedTextFromActiveBrowser() -> String? {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else { return nil }
        let bundleID = frontmostApp.bundleIdentifier ?? ""
        let appName = frontmostApp.localizedName ?? ""

        let chromeLikeBundleIDs = [
            "com.google.Chrome",
            "org.chromium.Chromium",
            "com.brave.Browser",
            "com.microsoft.Edge",
            "com.vivaldi.Vivaldi",
            "com.operasoftware.Opera",
            "company.thebrowser.Browser"
        ]

        let chromeLikeNames = [
            "Google Chrome",
            "Chromium",
            "Brave Browser",
            "Microsoft Edge",
            "Vivaldi",
            "Opera",
            "Arc"
        ]

        let isChromeLike = chromeLikeBundleIDs.contains(bundleID) ||
                           chromeLikeNames.contains(appName) ||
                           appName.contains("Chrome") ||
                           appName.contains("Chromium")

        if isChromeLike {
            let appTarget = !bundleID.isEmpty ? "id \"\(bundleID)\"" : "\"\(appName.replacingOccurrences(of: "\"", with: "\\\""))\""
            let result = selectedTextFromBrowserScript(
                """
                tell application \(appTarget)
                    if not (exists front window) then return ""
                    tell active tab of front window to execute javascript "window.getSelection().toString()"
                end tell
                """
            )
            selectionDebugMessages.append("chromiumJS=\(result == nil ? "empty/blocked" : "ok")")
            return result
        }

        if bundleID == "com.apple.Safari" || appName == "Safari" {
            let result = selectedTextFromBrowserScript(
                """
                tell application "Safari"
                    if not (exists front document) then return ""
                    do JavaScript "window.getSelection().toString()" in current tab of front window
                end tell
                """
            )
            selectionDebugMessages.append("safariJS=\(result == nil ? "empty/blocked" : "ok")")
            return result
        }

        return nil
    }

    private func selectedTextFromBrowserScript(_ source: String) -> String? {
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let output = script.executeAndReturnError(&errorInfo)
        guard errorInfo == nil else { return nil }
        let selectedText = output.stringValue?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return selectedText?.isEmpty == false ? selectedText : nil
    }

    private func selectedTextFromAccessibility() -> String? {
        let systemElement = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        let focusedStatus = AXUIElementCopyAttributeValue(
            systemElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedValue
        )
        guard focusedStatus == .success, let focusedValue else { return nil }

        let focusedElement = focusedValue as! AXUIElement
        var selectedValue: CFTypeRef?
        let selectedStatus = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextAttribute as CFString,
            &selectedValue
        )
        guard selectedStatus == .success, let selectedText = selectedValue as? String else {
            selectionDebugMessages.append("AXSelectedText=\(selectedStatus.rawValue)")
            return nil
        }

        let trimmed = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        selectionDebugMessages.append("AXSelectedText=\(trimmed.isEmpty ? "empty" : "ok")")
        return trimmed
    }

    private func copySelectedText(from sourceApplication: NSRunningApplication?, completion: @escaping (String?) -> Void) {
        let pasteboard = NSPasteboard.general
        let previousString = pasteboard.string(forType: .string)
        pasteboard.clearContents()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            self.sendCopyShortcut(to: sourceApplication)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                if NSPasteboard.general.string(forType: .string)?.isEmpty != false {
                    self.selectionDebugMessages.append("PidCopy=empty")
                    self.sendCopyShortcutWithCGEvent()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        if NSPasteboard.general.string(forType: .string)?.isEmpty != false {
                            self.sendCopyShortcutWithSystemEvents(to: sourceApplication)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                if NSPasteboard.general.string(forType: .string)?.isEmpty != false {
                                    self.sendCopyMenuCommandWithSystemEvents(to: sourceApplication)
                                }
                            }
                        }
                    }
                } else {
                    self.selectionDebugMessages.append("PidCopy=ok")
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) {
            self.waitForCopiedSelection(attempt: 0, previousString: previousString, completion: completion)
        }
    }

    private func sendCopyShortcut(to application: NSRunningApplication?) {
        guard let application else {
            selectionDebugMessages.append("PidCopy=noSourceApp")
            return
        }

        application.activate(options: [])
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.postToPid(application.processIdentifier)
        keyUp?.postToPid(application.processIdentifier)
    }

    private func sendCopyShortcutWithCGEvent() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private func sendCopyShortcutWithSystemEvents(to application: NSRunningApplication?) {
        let appName = application?.localizedName ?? "Google Chrome"
        let escapedAppName = appName.replacingOccurrences(of: "\"", with: "\\\"")
        let source = """
        tell application id "\(application?.bundleIdentifier ?? "com.google.Chrome")" to activate
        delay 0.15
        tell application "System Events"
            tell process "\(escapedAppName)"
                set frontmost to true
                keystroke "c" using {command down}
            end tell
        end tell
        """
        var errorInfo: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int
            if errorNumber == -1743 {
                selectionDebugMessages.append("SystemEventsAutomationDenied")
            } else {
                selectionDebugMessages.append("SystemEventsError=\(errorNumber ?? 0)")
            }
        }
    }

    private func sendCopyMenuCommandWithSystemEvents(to application: NSRunningApplication?) {
        let appName = application?.localizedName ?? "Google Chrome"
        let escapedAppName = appName.replacingOccurrences(of: "\"", with: "\\\"")
        let source = """
        tell application id "\(application?.bundleIdentifier ?? "com.google.Chrome")" to activate
        delay 0.15
        tell application "System Events"
            tell process "\(escapedAppName)"
                set frontmost to true
                click menu item "Copy" of menu "Edit" of menu bar 1
            end tell
        end tell
        """
        var errorInfo: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int
            selectionDebugMessages.append("SystemEventsMenuError=\(errorNumber ?? 0)")
        }
    }

    private func waitForCopiedSelection(
        attempt: Int,
        previousString: String?,
        completion: @escaping (String?) -> Void
    ) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            let pasteboard = NSPasteboard.general
            let copied = pasteboard.string(forType: .string)?
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if let copied, !copied.isEmpty {
                self.selectionDebugMessages.append("pasteboard=ok")
                completion(copied)
                self.restorePasteboard(previousString)
            } else if attempt >= 16 {
                self.selectionDebugMessages.append("pasteboard=empty")
                completion(nil)
                self.restorePasteboard(previousString)
            } else {
                self.waitForCopiedSelection(
                    attempt: attempt + 1,
                    previousString: previousString,
                    completion: completion
                )
            }
        }
    }

    private func restorePasteboard(_ previousString: String?) {
        guard let previousString else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(previousString, forType: .string)
        }
    }

    private func selectedTextFailureMessage() -> String {
        let debug = selectionDebugMessages
            .filter { !$0.hasPrefix("frontmost=") }
            .joined(separator: " / ")

        if selectionDebugMessages.contains("SystemEventsAutomationDenied") {
            return "無法讀取選取文字：請到「系統設定 → 隱私權與安全性 → 自動化」中勾選允許 LexiLens 控制 System Events。"
        }

        if selectionDebugMessages.contains("chromiumJS=empty/blocked") {
            let frontmostApp = NSWorkspace.shared.frontmostApplication
            let appName = frontmostApp?.localizedName ?? "瀏覽器"
            return "無法讀取 \(appName) 的選取文字：請在該瀏覽器選單列中開啟「檢視 (View) → 開發人員 (Developer) → 允許來自 Apple 事件的 JavaScript (Allow JavaScript from Apple Events)」，然後重新選字查詢。"
        }

        if selectionDebugMessages.contains("safariJS=empty/blocked") {
            return "無法讀取 Safari 的選取文字：請在 Safari 選單列中開啟「開發 (Developer) → 允許來自 Apple 事件的 JavaScript」。\n（若無「開發」選單，請至「Safari 設定 → 進階」勾選「在選單列中顯示網頁開發人員功能」）"
        }

        if debug.contains("AXSelectedText=-25204") {
            return "輔助功能權限可能失效：請至「系統設定 → 隱私權與安全性 → 輔助功能」，將 LexiLens 關閉再重新開啟以重設權限。"
        }

        return "無法讀取選取文字。請確認 Accessibility/Automation 權限已允許，或先按 ⌘C 再開啟查詢。\(debug.isEmpty ? "" : " (偵錯資訊: \(debug))")"
    }

    private static func focusMainWindow() {
        NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
        NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
        
        let mainWindow = NSApp.windows.first { window in
            guard !(window is NSPanel) else { return false }
            return window.title == "LexiLens" || String(describing: type(of: window)).contains("AppKitWindow") || String(describing: type(of: window)).contains("SwiftUI")
        } ?? NSApp.windows.first(where: { !($0 is NSPanel) })
        
        if let mainWindow {
            mainWindow.setIsVisible(true)
            mainWindow.makeKeyAndOrderFront(nil)
            mainWindow.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func focusSettings() {
        NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
        NotificationCenter.default.post(name: .lexiLensShouldShowSettings, object: nil)
        
        let mainWindow = NSApp.windows.first { window in
            guard !(window is NSPanel) else { return false }
            return window.title == "LexiLens" || String(describing: type(of: window)).contains("AppKitWindow") || String(describing: type(of: window)).contains("SwiftUI")
        } ?? NSApp.windows.first(where: { !($0 is NSPanel) })
        
        if let mainWindow {
            mainWindow.setIsVisible(true)
            mainWindow.makeKeyAndOrderFront(nil)
            mainWindow.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func fourCharacterCode(_ string: String) -> OSType {
        string.utf8.reduce(0) { ($0 << 8) + OSType($1) }
    }
}
