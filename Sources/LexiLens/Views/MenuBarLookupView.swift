import SwiftUI
import AppKit

struct MenuBarLookupView: View {
    @ObservedObject var store: LexiLensStore
    let focusRequestID: Int
    let openMainWindowAction: () -> Void
    @State private var keyMonitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "text.magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.teal)
                Text("LexiLens")
                    .font(.system(size: 15, weight: .bold))
                Spacer()

                Button {
                    openMainWindow()
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.plain)
                .help(store.language == .traditionalChinese ? "打開主視窗" : "Open main window")

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(red: 0.8, green: 0.25, blue: 0.25))
                }
                .buttonStyle(.plain)
                .help(store.language == .traditionalChinese ? "結束 LexiLens 應用程式 (⌘Q)" : "Quit LexiLens Application (⌘Q)")

                Menu {
                    Button {
                        openMainWindow()
                    } label: {
                        Label(
                            store.language == .traditionalChinese ? "打開主視窗" : "Open Main Window",
                            systemImage: "arrow.up.forward.app"
                        )
                    }

                    Button {
                        openSettings()
                    } label: {
                        Label(
                            store.language == .traditionalChinese ? "偏好設定…" : "Preferences…",
                            systemImage: "gearshape"
                        )
                    }

                    Divider()

                    Button(role: .destructive) {
                        NSApp.terminate(nil)
                    } label: {
                        Label(
                            store.language == .traditionalChinese ? "結束 LexiLens (Quit)" : "Quit LexiLens",
                            systemImage: "power"
                        )
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.muted)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 20, height: 20)
                .help(store.language == .traditionalChinese ? "選單與結束" : "Menu & Actions")
            }

            HStack(spacing: 8) {
                MenuBarSearchField(
                    text: $store.menuBarQuery,
                    placeholder: store.language == .traditionalChinese ? "輸入單字" : "Lookup word",
                    focusRequestID: focusRequestID,
                    onSubmit: runLookup
                )
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(LexiLensTheme.line, lineWidth: 1)
                )

                Button {
                    runLookup()
                } label: {
                    Image(systemName: "arrow.forward.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(LexiLensTheme.teal)
            }

            if let message = store.menuBarMessage {
                Text(message)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(red: 0.72, green: 0.25, blue: 0.21))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            menuBarResult

            HStack(spacing: 10) {
                Button {
                    store.toggleSelectedLookupSaved()
                } label: {
                    Label(
                        store.savedLookupIDs.contains(store.selectedLookupID)
                            ? (store.language == .traditionalChinese ? "已儲存" : "Saved")
                            : (store.language == .traditionalChinese ? "儲存" : "Save"),
                        systemImage: store.savedLookupIDs.contains(store.selectedLookupID) ? "star.fill" : "star"
                    )
                }
                .buttonStyle(.bordered)

                Spacer()

                Button(store.language == .traditionalChinese ? "詳細資訊" : "Details") {
                    openMainWindow()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 360)
        .foregroundStyle(LexiLensTheme.ink)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LexiLensTheme.window)
        )
        .preferredColorScheme(store.themeMode.colorScheme)
        .textSelection(.enabled)
        .onAppear {
            if keyMonitor == nil {
                keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    if event.keyCode == 53 { // Escape
                        closePopover()
                        return nil
                    }
                    return event
                }
            }
        }
        .onDisappear {
            if let keyMonitor {
                NSEvent.removeMonitor(keyMonitor)
                self.keyMonitor = nil
            }
        }
    }

    @ViewBuilder
    private var menuBarResult: some View {
        switch store.lookupPhase {
        case let .result(match):
            let entry = match.entry
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Text(entry.query)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)
                        .lineLimit(1)
                    Button {
                        store.playPronunciation(for: entry.query)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LexiLensTheme.teal)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Circle())
                    .help(store.language == .traditionalChinese ? "播放發音" : "Play pronunciation")
                    Spacer()
                }
                if match.showsMatchedQueryNotice {
                    Text(matchNotice(for: match))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.teal)
                        .lineLimit(2)
                }
                Text(entry.translation)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.ink)
                    .lineSpacing(3)
                    .lineLimit(3)
                if !entry.phonetic.isEmpty {
                    Text(entry.phonetic)
                        .font(.system(size: 12))
                        .foregroundStyle(LexiLensTheme.muted)
                        .lineLimit(1)
                }
                Text(entry.sourceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .lexCard()
        case let .loading(text):
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("\(store.language == .traditionalChinese ? "查詢中" : "Looking up") \(text)")
                    .font(.system(size: 13, weight: .medium))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .lexCard()
        case let .notFound(text):
            VStack(alignment: .leading, spacing: 5) {
                Text(store.language == .traditionalChinese ? "找不到結果" : "No result found")
                    .font(.system(size: 14, weight: .bold))
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .lexCard()
        }
    }

    private func runLookup() {
        let trimmed = store.menuBarQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.menuBarMessage = nil
        store.menuBarQuery = trimmed
        store.performLookup(trimmed)
    }

    private func openMainWindow() {
        let trimmed = store.menuBarQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != store.submittedQuery {
            store.performLookup(trimmed)
        }
        openMainWindowAction()
    }

    private func openSettings() {
        NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
        NotificationCenter.default.post(name: .lexiLensShouldShowSettings, object: nil)
        if let window = NSApp.windows.first(where: { $0.title == "LexiLens" }) {
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func closePopover() {
        NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
    }

    private func matchNotice(for match: LookupMatch) -> String {
        switch store.language {
        case .traditionalChinese:
            return "已改查 \(match.matchedQuery)，原查詢 \(match.requestedQuery)"
        case .english:
            return "Matched \(match.matchedQuery) from \(match.requestedQuery)"
        }
    }
}

private struct MenuBarSearchField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let focusRequestID: Int
    let onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.isEditable = true
        field.isSelectable = true
        field.font = .systemFont(ofSize: 14, weight: .medium)
        field.textColor = .labelColor
        field.placeholderString = placeholder
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        if field.stringValue != text {
            field.stringValue = text
        }
        field.placeholderString = placeholder
        context.coordinator.text = $text
        context.coordinator.onSubmit = onSubmit

        if context.coordinator.lastFocusRequestID != focusRequestID {
            context.coordinator.lastFocusRequestID = focusRequestID
            DispatchQueue.main.async {
                field.window?.makeFirstResponder(field)
                if let editor = field.currentEditor() as? NSTextView {
                    context.coordinator.applySelectionStyle(to: editor)
                    editor.selectAll(nil)
                }
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSubmit: onSubmit)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        var onSubmit: () -> Void
        var lastFocusRequestID = -1

        init(text: Binding<String>, onSubmit: @escaping () -> Void) {
            self.text = text
            self.onSubmit = onSubmit
        }

        func controlTextDidBeginEditing(_ notification: Notification) {
            guard let editor = notification.userInfo?["NSFieldEditor"] as? NSTextView else { return }
            applySelectionStyle(to: editor)
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                text.wrappedValue = (control as? NSTextField)?.stringValue ?? text.wrappedValue
                onSubmit()
                DispatchQueue.main.async { [self] in
                    self.applySelectionStyle(to: textView)
                }
                return true
            }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                NotificationCenter.default.post(name: .lexiLensShouldCloseMenuBarPopover, object: nil)
                return true
            }
            return false
        }

        func applySelectionStyle(to editor: NSTextView) {
            editor.textColor = .labelColor
            editor.insertionPointColor = .systemTeal
            editor.selectedTextAttributes = [
                .backgroundColor: NSColor.selectedTextBackgroundColor,
                .foregroundColor: NSColor.selectedTextColor
            ]
        }
    }
}
