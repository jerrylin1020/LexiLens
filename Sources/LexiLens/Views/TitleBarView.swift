import SwiftUI
import AppKit

struct TitleBarView: View {
    @ObservedObject var store: LexiLensStore
    @State private var searchText = "compound interest"

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                Button {
                    store.goBack()
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(store.canGoBack ? LexiLensTheme.panelSoft : Color.clear)
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(store.canGoBack ? LexiLensTheme.ink : LexiLensTheme.muted.opacity(0.35))
                    }
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!store.canGoBack)
                .help(store.language == .traditionalChinese ? "返回上一個單字 (⌘[)" : "Back to previous word (⌘[)")
                .keyboardShortcut("[", modifiers: .command)

                Button {
                    store.goForward()
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(store.canGoForward ? LexiLensTheme.panelSoft : Color.clear)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(store.canGoForward ? LexiLensTheme.ink : LexiLensTheme.muted.opacity(0.35))
                    }
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!store.canGoForward)
                .help(store.language == .traditionalChinese ? "前進下一個單字 (⌘])" : "Forward to next word (⌘])")
                .keyboardShortcut("]", modifiers: .command)
            }
            .frame(width: 86, alignment: .leading)

            VStack(spacing: 0) {
                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .medium))
                    TitleBarSearchField(
                        text: $searchText,
                        placeholder: L10n.text(.searchPlaceholder, store.language),
                        onSubmit: {
                            if store.highlightedSuggestionID != nil {
                                store.selectHighlightedSuggestion()
                            } else {
                                submitLookup()
                            }
                        },
                        onMoveDown: {
                            guard !store.lookupSuggestions.isEmpty else { return false }
                            store.moveSuggestionSelection(delta: 1)
                            return true
                        },
                        onMoveUp: {
                            guard !store.lookupSuggestions.isEmpty else { return false }
                            store.moveSuggestionSelection(delta: -1)
                            return true
                        }
                    )
                        .onChange(of: searchText) { _, newValue in
                            store.updateSuggestions(for: newValue)
                        }
                        .onChange(of: store.selectedLookupID) { _, _ in
                            searchText = store.selectedLookup.query
                        }
                        .onChange(of: store.submittedQuery) { _, newValue in
                            if !newValue.isEmpty {
                                searchText = newValue
                            }
                        }
                    Button {
                        submitLookup()
                    } label: {
                        Image(systemName: "arrow.forward.circle.fill")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LexiLensTheme.teal)
                    .help(L10n.text(.runMockLookup, store.language))
                }
                .foregroundStyle(LexiLensTheme.muted)
                .frame(width: 420, height: 32)
                .padding(.horizontal, 12)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(LexiLensTheme.line)
                )
            }
            .frame(width: 444, alignment: .top)
            .overlay(alignment: .top) {
                if !store.lookupSuggestions.isEmpty {
                    LookupSuggestionsPanel(store: store)
                        .frame(width: 444)
                        .offset(y: 36)
                        .zIndex(100)
                }
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Menu {
                    ForEach(AppThemeMode.allCases) { mode in
                        Button {
                            store.themeMode = mode
                        } label: {
                            HStack {
                                Label(mode.title(for: store.language), systemImage: mode.icon)
                                if store.themeMode == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: store.themeMode.icon)
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 28, height: 28)
                        .foregroundStyle(LexiLensTheme.ink)
                        .background(LexiLensTheme.panelSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .menuStyle(.borderlessButton)
                .frame(width: 28, height: 28)
                .help(store.language == .traditionalChinese ? "切換深淺色外觀" : "Change appearance (Light / Dark / System)")

                ToolbarIconButton(systemImage: "square.and.arrow.up", accessibilityLabel: L10n.text(.share, store.language))
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .zIndex(20)
        .background(LexiLensTheme.window)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(LexiLensTheme.line)
                .frame(height: 1)
        }
    }

    private func submitLookup() {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.clearSuggestions()
        store.performLookup(trimmed)
    }
}

private struct TitleBarSearchField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void
    let onMoveDown: () -> Bool
    let onMoveUp: () -> Bool

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.isEditable = true
        field.isSelectable = true
        field.font = .systemFont(ofSize: 13)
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
        context.coordinator.onMoveDown = onMoveDown
        context.coordinator.onMoveUp = onMoveUp

        if let editor = field.currentEditor() as? NSTextView {
            context.coordinator.applySelectionStyle(to: editor)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            onSubmit: onSubmit,
            onMoveDown: onMoveDown,
            onMoveUp: onMoveUp
        )
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        var onSubmit: () -> Void
        var onMoveDown: () -> Bool
        var onMoveUp: () -> Bool

        init(
            text: Binding<String>,
            onSubmit: @escaping () -> Void,
            onMoveDown: @escaping () -> Bool,
            onMoveUp: @escaping () -> Bool
        ) {
            self.text = text
            self.onSubmit = onSubmit
            self.onMoveDown = onMoveDown
            self.onMoveUp = onMoveUp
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
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)):
                text.wrappedValue = (control as? NSTextField)?.stringValue ?? text.wrappedValue
                onSubmit()
                applySelectionStyle(to: textView)
                return true
            case #selector(NSResponder.moveDown(_:)):
                return onMoveDown()
            case #selector(NSResponder.moveUp(_:)):
                return onMoveUp()
            default:
                return false
            }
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

struct LookupSuggestionsPanel: View {
    @ObservedObject var store: LexiLensStore

    var body: some View {
        VStack(spacing: 0) {
            ForEach(store.lookupSuggestions) { entry in
                let isHighlighted = entry.id == store.highlightedSuggestionID
                Button {
                    store.selectSuggestion(entry)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "text.magnifyingglass")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(LexiLensTheme.teal)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.query)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(LexiLensTheme.ink)
                                .lineLimit(1)
                            Text(entry.translation)
                                .font(.system(size: 12))
                                .foregroundStyle(LexiLensTheme.muted)
                                .lineLimit(1)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .background(isHighlighted ? LexiLensTheme.tealSoft : Color.clear)
                }
                .buttonStyle(.plain)

                if entry.id != store.lookupSuggestions.last?.id {
                    Rectangle()
                        .fill(LexiLensTheme.line)
                        .frame(height: 1)
                        .padding(.leading, 40)
                }
            }
        }
        .background(LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
        .shadow(color: .black.opacity(0.16), radius: 18, y: 8)
    }
}

struct MockLookupSuggestions: View {
    @ObservedObject var store: LexiLensStore

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(SampleData.lookupEntries) { entry in
                Button {
                    store.selectLookup(entry.id)
                } label: {
                    Text(entry.query)
                        .font(.system(size: 12))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                .foregroundStyle(store.selectedLookupID == entry.id ? LexiLensTheme.teal : LexiLensTheme.muted)
                .background(store.selectedLookupID == entry.id ? LexiLensTheme.tealSoft : LexiLensTheme.panelSoft)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(store.selectedLookupID == entry.id ? Color(red: 0.725, green: 0.871, blue: 0.855) : LexiLensTheme.line))
            }
        }
    }
}

struct MockWindowLights: View {
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(red: 1.0, green: 0.38, blue: 0.35))
            Circle().fill(Color(red: 1.0, green: 0.741, blue: 0.18))
            Circle().fill(Color(red: 0.157, green: 0.784, blue: 0.251))
        }
        .frame(width: 52, height: 12)
    }
}

struct ToolbarIconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 32, height: 30)
        }
        .buttonStyle(.plain)
        .foregroundStyle(LexiLensTheme.ink)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
        .accessibilityLabel(accessibilityLabel)
    }
}
