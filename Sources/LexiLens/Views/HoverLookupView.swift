import SwiftUI
import AppKit

struct HoverLookupView: View {
    @ObservedObject var store: LexiLensStore
    let query: String
    let onClose: () -> Void
    
    @State private var isExplaining = false
    @State private var explanationText: String?
    @State private var isTranslatingPassage = false
    @State private var passageTranslationText: String?
    @State private var translationBadge: String = ""
    @State private var isCopied = false
    
    private var isPassage: Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = trimmed.split(whereSeparator: { $0.isWhitespace })
        if words.count >= 3 { return true }
        if trimmed.count > 35 { return true }
        return false
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerRow
            
            Divider()
            
            if isPassage {
                passageContent
                passageActionRow
            } else {
                resultContent
                actionRow
            }

            shortcutsHintRow
        }
        .textSelection(.enabled)
        .padding(12)
        .frame(width: isPassage ? 380 : 340)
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
        .onAppear {
            if isPassage && passageTranslationText == nil && !isTranslatingPassage {
                triggerPassageTranslation()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lexiLensTriggerContextExplanation)) { _ in
            if !isPassage, case .result(let match) = store.lookupPhase, store.selectedCLIProvider != nil, explanationText == nil && !isExplaining {
                triggerExplanation(word: match.entry.query)
            }
        }
    }
    
    private var shortcutsHintRow: some View {
        HStack(spacing: 6) {
            Text("Space \(store.language == .traditionalChinese ? "發音" : "Audio")")
            Text("•")
            if !isPassage {
                Text("S \(store.language == .traditionalChinese ? "收藏" : "Save")")
                Text("•")
                Text("↵ \(store.language == .traditionalChinese ? "詳細" : "Detail")")
                Text("•")
            }
            Text("Esc \(store.language == .traditionalChinese ? "關閉" : "Close")")
        }
        .font(.system(size: 9, weight: .medium))
        .foregroundStyle(LexiLensTheme.muted.opacity(0.85))
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 2)
    }
    
    private var headerRow: some View {
        HStack(spacing: 8) {
            Image(systemName: isPassage ? "sparkles" : "text.magnifyingglass")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(LexiLensTheme.teal)
            Text(isPassage ? (store.language == .traditionalChinese ? "AI 文章／段落翻譯" : "AI Passage Translation") : (store.language == .traditionalChinese ? "選字查詢" : "Hover Lookup"))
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
    private var passageContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                // Badge
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10))
                    Text(translationBadge.isEmpty ? (store.language == .traditionalChinese ? "AI 文章翻譯" : "AI Translation") : "\(translationBadge)")
                        .font(.system(size: 11, weight: .bold))
                    if isTranslatingPassage {
                        ProgressView().controlSize(.mini).padding(.leading, 4)
                    }
                }
                .foregroundStyle(LexiLensTheme.amber)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(LexiLensTheme.amberSoft)
                .clipShape(Capsule())

                // Source text
                Text(query)
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LexiLensTheme.panelSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                
                // Translation text
                if let passageTranslationText {
                    Text(passageTranslationText)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(LexiLensTheme.ink)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if isTranslatingPassage {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(store.language == .traditionalChinese ? "AI 翻譯中..." : "Translating with AI...")
                            .font(.system(size: 12))
                            .foregroundStyle(LexiLensTheme.muted)
                    }
                    .padding(.vertical, 8)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 160)
    }
    
    private var passageActionRow: some View {
        HStack {
            Button {
                guard let text = passageTranslationText, !text.isEmpty else { return }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                isCopied = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    await MainActor.run { isCopied = false }
                }
            } label: {
                Label(
                    isCopied ? (store.language == .traditionalChinese ? "已複製！" : "Copied!") : (store.language == .traditionalChinese ? "複製譯文" : "Copy Translation"),
                    systemImage: isCopied ? "checkmark" : "doc.on.doc"
                )
                .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .disabled(passageTranslationText == nil || isTranslatingPassage)
            
            Button {
                store.playPronunciation(for: query)
            } label: {
                Label(store.language == .traditionalChinese ? "發音" : "Speak", systemImage: "speaker.wave.2.fill")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.bordered)
            
            Spacer()
            
            Button(action: onClose) {
                Text(store.language == .traditionalChinese ? "關閉" : "Close")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.borderedProminent)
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
    
    private func triggerPassageTranslation() {
        isTranslatingPassage = true
        translationBadge = store.language == .traditionalChinese ? "即時快譯" : "Instant"

        // Layer 1: Sub-100ms Instant translation
        Task { @MainActor in
            if let instant = await InstantTranslationService.shared.translate(passage: query) {
                if self.passageTranslationText == nil || self.translationBadge == (self.store.language == .traditionalChinese ? "即時快譯" : "Instant") {
                    self.passageTranslationText = instant
                }
            }
        }

        // Layer 2: High quality AI polish in background
        guard let kind = store.selectedCLIProvider, let path = CLIDetector().locate(kind) else {
            if passageTranslationText == nil {
                passageTranslationText = store.language == .traditionalChinese ? "未設定本機 AI CLI（請至 LexiLens 設定中選取 Antigravity、Claude 或 Codex）。" : "CLI provider not configured."
            }
            isTranslatingPassage = false
            return
        }

        let provider: CLIProvider = {
            switch kind {
            case .antigravity: return AntigravityProvider()
            case .claudeCode: return ClaudeCodeProvider()
            case .codex: return CodexProvider()
            }
        }()

        let service = ContextExplanationService(provider: provider, runner: SubprocessRunner(), executablePath: path)
        Task { @MainActor in
            let result = await service.translate(passage: query)
            switch result {
            case .explained(let t):
                withAnimation(.easeInOut(duration: 0.2)) {
                    passageTranslationText = t
                    translationBadge = kind.displayName
                }
            case .timedOut, .failed, .unavailable:
                // Keep instant translation if AI fails
                if passageTranslationText == nil {
                    passageTranslationText = store.language == .traditionalChinese ? "翻譯失敗，請稍後再試。" : "Translation failed."
                }
            }
            isTranslatingPassage = false
        }
    }
    
    private func triggerExplanation(word: String) {
        guard let kind = store.selectedCLIProvider, let path = CLIDetector().locate(kind) else { return }
        isExplaining = true
        
        let provider: CLIProvider = {
            switch kind {
            case .antigravity: return AntigravityProvider()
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
