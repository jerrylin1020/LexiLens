import SwiftUI
import AppKit

private func runLookupSmokeTestIfRequested() {
    guard CommandLine.arguments.contains("--lookup-smoke-test") else { return }

    do {
        let index = try SQLiteDictionaryIndex(
            databaseURL: FileManager.default.temporaryDirectory
                .appendingPathComponent("LexiLensSmokeTest-\(UUID().uuidString).sqlite")
        )
        guard index.entry(matching: "compound interest")?.translation == "複利；利滾利" else {
            fputs("SQLite smoke test failed: compound interest not found\n", stderr)
            Foundation.exit(1)
        }
        guard index.suggestions(matching: "comp", limit: 5).contains(where: { $0.query == "compound interest" }) else {
            fputs("SQLite smoke test failed: prefix suggestions not found\n", stderr)
            Foundation.exit(1)
        }

        let importURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("LexiLensImportSmoke-\(UUID().uuidString).json")
        try """
        [
          {
            "id": "margin-of-safety",
            "query": "margin of safety",
            "traditionalChinese": "安全邊際",
            "englishDefinition": "A buffer between estimated value and purchase price.",
            "sourceLabel": "Smoke Test",
            "sources": ["Smoke JSON"]
          }
        ]
        """.write(to: importURL, atomically: true, encoding: .utf8)
        let imported = try DictionaryImporter().entries(from: importURL)
        try index.importEntries(imported)
        guard index.entry(matching: "margin of safety")?.translation == "安全邊際" else {
            fputs("SQLite smoke test failed: imported entry not found\n", stderr)
            Foundation.exit(1)
        }

        let csvURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("LexiLensECDICTSmoke-\(UUID().uuidString).csv")
        try """
        \u{FEFF}word,phonetic,definition,translation,pos,collins,oxford,tag,bnc,frq,exchange,detail,audio
        durable,/ˈdʊrəbəl/,"able to withstand wear, pressure, or damage","耐用的；持久的；质量稳定",adjective,1,1,,12000,10,,,
        """.write(to: csvURL, atomically: true, encoding: .utf8)
        let csvEntries = try DictionaryImporter().entries(from: csvURL)
        try index.importEntries(csvEntries)
        guard index.entry(matching: "durable")?.translation == "耐用的；持久的；品質穩定" else {
            fputs("SQLite smoke test failed: ECDICT CSV entry not found\n", stderr)
            Foundation.exit(1)
        }

        let cedictURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("LexiLensCEDICTSmoke-\(UUID().uuidString).u8")
        try """
        # CC-CEDICT smoke sample
        中國 中国 [Zhong1 guo2] /China/Middle Kingdom/
        測試詞條甲 测试词条甲 [ce4 shi4 ci2 tiao2 jia3] /temporary import smoke entry/
        """.write(to: cedictURL, atomically: true, encoding: .utf8)
        let cedictEntries = try DictionaryImporter().entries(from: cedictURL)
        try index.importEntries(cedictEntries)
        guard index.entry(matching: "測試詞條甲")?.definition == "temporary import smoke entry" else {
            fputs("SQLite smoke test failed: CC-CEDICT entry not found\n", stderr)
            Foundation.exit(1)
        }

        DispatchQueue.concurrentPerform(iterations: 200) { iteration in
            let prefix = iteration.isMultiple(of: 2) ? "du" : "comp"
            _ = index.suggestions(matching: prefix, limit: 8)
            _ = index.entry(matching: iteration.isMultiple(of: 3) ? "durable" : "compound interest")
        }

        try index.resetToSeedEntries()
        guard index.entry(matching: "測試詞條甲") == nil else {
            fputs("SQLite smoke test failed: reset did not remove CC-CEDICT entry\n", stderr)
            Foundation.exit(1)
        }

        Foundation.exit(0)
    } catch {
        fputs("SQLite smoke test failed: \(error)\n", stderr)
        Foundation.exit(1)
    }
}

@main
struct LexiLensApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = LexiLensStore()
    @StateObject private var menuBarController = MenuBarController()
    private let localLookupServer = LocalLookupHTTPServer()

    init() {
        runLookupSmokeTestIfRequested()
        localLookupServer.start()
    }

    var body: some Scene {
        WindowGroup("LexiLens", id: "main") {
            ContentView(store: store)
                .frame(minWidth: 980, minHeight: 680)
                .onAppear {
                    appDelegate.configure(store: store)
                    menuBarController.configure(store: store)
                    localLookupServer.start(store: store)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Quick Lookup") {
                    store.performLookup(store.submittedQuery)
                }
                .keyboardShortcut(store.quickLookupShortcut.key, modifiers: store.quickLookupShortcut.modifiers)

                Button("Save Word") {
                    store.toggleSelectedLookupSaved()
                }
                .keyboardShortcut(store.saveWordShortcut.key, modifiers: store.saveWordShortcut.modifiers)

                Button("Reset Local Dictionary") {
                    store.resetLocalDictionary()
                }
                .keyboardShortcut(store.resetDictionaryShortcut.key, modifiers: store.resetDictionaryShortcut.modifiers)
                .disabled(store.dictionaryWorkPhase.isWorking)
            }
        }

        Settings {
            SettingsView(store: store)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private weak var store: LexiLensStore?

    func configure(store: LexiLensStore) {
        self.store = store
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleURLEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        focusMainWindow()
        return false
    }

    @objc private func handleURLEvent(_ event: NSAppleEventDescriptor, withReplyEvent replyEvent: NSAppleEventDescriptor) {
        guard
            let rawURL = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
            let url = URL(string: rawURL)
        else {
            Task { @MainActor in
                self.focusMainWindow()
            }
            return
        }

        Task { @MainActor in
            self.store?.handleDeepLink(url)
            self.focusMainWindow()
        }
    }

    @MainActor
    private func focusMainWindow() {
        let mainWindow = NSApp.windows.first { window in
            window.title == "LexiLens" || String(describing: type(of: window)).contains("SwiftUI")
        }
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
