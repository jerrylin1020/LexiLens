import SwiftUI
import AppKit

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

            shortcutsHintRow
        }
        .textSelection(.enabled)
        .padding(12)
        .frame(width: 340)
        .foregroundStyle(LexiLensTheme.ink)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LexiLensTheme.window)
                .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
        .preferredColorScheme(store.themeMode.colorScheme)
        .onReceive(NotificationCenter.default.publisher(for: .lexiLensTriggerContextExplanation)) { _ in
            if case .result(let match) = store.lookupPhase, store.selectedCLIProvider != nil, explanationText == nil && !isExplaining {
                triggerExplanation(word: match.entry.query)
            }
        }
    }
    
    private var shortcutsHintRow: some View {
        HStack(spacing: 6) {
            Text("Space \(store.language == .traditionalChinese ? "發音" : "Audio")")
            Text("•")
            Text("S \(store.language == .traditionalChinese ? "收藏" : "Save")")
            Text("•")
            Text("↵ \(store.language == .traditionalChinese ? "詳細" : "Detail")")
            Text("•")
            Text("Esc \(store.language == .traditionalChinese ? "關閉" : "Close")")
        }
        .font(.system(size: 9, weight: .medium))
        .foregroundStyle(LexiLensTheme.muted.opacity(0.85))
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 2)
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
            
            // Details Button (Open main window)
            Button {
                openMainWindow()
            } label: {
                Text(store.language == .traditionalChinese ? "詳細資訊" : "Details")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
            .disabled(!hasResult)
        }
    }
    
    private func openMainWindow() {
        onClose()
        NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
        if let window = NSApp.windows.first(where: { $0.title == "LexiLens" }) {
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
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
