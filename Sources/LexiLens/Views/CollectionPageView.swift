import SwiftUI
import AppKit
import ApplicationServices
import UniformTypeIdentifiers

struct CollectionPageView: View {
    let title: String
    let subtitle: String
    let items: [DeckItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 34, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(LexiLensTheme.muted)
            }
            .padding(.bottom, 4)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(items) { item in
                    DeckItemView(item: item)
                }
            }
        }
    }
}

struct LookupCollectionPageView: View {
    let title: String
    let subtitle: String
    let entries: [LookupEntry]
    @ObservedObject var store: LexiLensStore
    var trailingAction: (title: String, action: () -> Void)?
    var entryAction: LookupSummaryCard.Action = .none

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 34, weight: .bold))
                    Text(subtitle)
                        .font(.system(size: 15))
                        .foregroundStyle(LexiLensTheme.muted)
                }
                Spacer()
                if let trailingAction {
                    Button(trailingAction.title, action: trailingAction.action)
                        .font(.system(size: 13, weight: .semibold))
                        .buttonStyle(.bordered)
                }
            }
            .padding(.bottom, 4)

            if entries.isEmpty {
                EmptyCollectionState(title: L10n.text(.noSavedWords, store.language), subtitle: L10n.text(.saveLookupHint, store.language))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 12)], spacing: 12) {
                    ForEach(entries) { entry in
                        LookupSummaryCard(
                            entry: entry,
                            isSelected: store.selectedLookupID == entry.id,
                            action: entryAction,
                            actionHandler: {
                                switch entryAction {
                                case .none:
                                    break
                                case .removeSaved:
                                    store.removeSaved(entry.id)
                                }
                            }
                        )
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) {
                            store.selectLookup(entry.id, recordHistory: false)
                            NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
                        }
                        .onTapGesture(count: 1) {
                            store.selectLookup(entry.id, recordHistory: false)
                        }
                        .help(store.language == .traditionalChinese ? "點擊選取，按兩下進入快速查詢" : "Click to select, double-click to open Quick Lookup")
                    }
                }
            }
        }
    }
}

struct SavedWordsPageView: View {
    let title: String
    let subtitle: String
    @ObservedObject var store: LexiLensStore

    @State private var searchText = ""
    @State private var selectedTag = ""
    @State private var exportMessage: String?
    @State private var isFlashcardModalPresented = false
    @State private var isInlineReviewing = false
    @State private var reviewIndex = 0
    @State private var isAnswerVisible = false
    @State private var reviewModeOnlyDue = true

    private var filteredEntries: [LookupEntry] {
        store.filteredSavedEntries(searchText: searchText, tag: selectedTag.isEmpty ? nil : selectedTag)
    }

    private var reviewEntries: [LookupEntry] {
        let entries = store.savedEntries
        if reviewModeOnlyDue {
            let due = entries.filter { store.isDueForReview(for: $0.id) }
            return due.sorted {
                let meta0 = store.savedMetadata(for: $0.id)
                let meta1 = store.savedMetadata(for: $1.id)
                if meta0.nextReviewDate == meta1.nextReviewDate {
                    return meta0.savedAt < meta1.savedAt
                }
                return meta0.nextReviewDate < meta1.nextReviewDate
            }
        } else {
            return entries.sorted {
                let meta0 = store.savedMetadata(for: $0.id)
                let meta1 = store.savedMetadata(for: $1.id)
                return meta0.nextReviewDate < meta1.nextReviewDate
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 34, weight: .bold))
                    Text(subtitle)
                        .font(.system(size: 15))
                        .foregroundStyle(LexiLensTheme.muted)
                }
                Spacer()

                Picker("", selection: $reviewModeOnlyDue) {
                    Text(store.language == .traditionalChinese ? "僅到期單字" : "Due Only").tag(true)
                    Text(store.language == .traditionalChinese ? "全部單字" : "All Words").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .disabled(store.savedEntries.isEmpty)

                Button {
                    isFlashcardModalPresented = true
                } label: {
                    Label(store.language == .traditionalChinese ? "🗂️ 翻卡複習" : "🗂️ Flashcard", systemImage: "rectangle.stack.badge.play.fill")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(LexiLensTheme.teal)
                .disabled(reviewEntries.isEmpty)

                Menu {
                    Button {
                        syncToAnki()
                    } label: {
                        Label(store.language == .traditionalChinese ? "同步至 Anki (AnkiConnect)" : "Sync to Anki (AnkiConnect)", systemImage: "arrow.triangle.2.circlepath")
                    }

                    Button {
                        exportAnkiTSV()
                    } label: {
                        Label(store.language == .traditionalChinese ? "匯出 Anki 牌組檔 (.tsv)" : "Export Anki Deck (.tsv)", systemImage: "square.and.arrow.up")
                    }

                    Divider()

                    Button {
                        exportSavedWords()
                    } label: {
                        Label(store.language == .traditionalChinese ? "匯出通用 CSV (.csv)" : "Export Standard CSV (.csv)", systemImage: "doc.text")
                    }
                } label: {
                    Label(store.language == .traditionalChinese ? "匯出 / Anki" : "Export / Anki", systemImage: "square.and.arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                }
                .menuStyle(.borderedButton)
                .disabled(store.savedEntries.isEmpty)
            }
            .padding(.bottom, 4)

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(LexiLensTheme.muted)
                    TextField(
                        "",
                        text: $searchText,
                        prompt: Text(store.language == .traditionalChinese ? "搜尋已存單字" : "Search saved words")
                            .foregroundColor(LexiLensTheme.muted)
                    )
                        .textFieldStyle(.plain)
                        .foregroundStyle(LexiLensTheme.ink)
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(LexiLensTheme.line))

                Picker("", selection: $selectedTag) {
                    Text(store.language == .traditionalChinese ? "全部標籤" : "All Tags").tag("")
                    ForEach(store.savedWordTags, id: \.self) { tag in
                        Text(tag).tag(tag)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
            }

            if let exportMessage {
                Text(exportMessage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(8)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            if isInlineReviewing, !reviewEntries.isEmpty {
                SavedWordsReviewPanel(
                    entry: reviewEntries[min(reviewIndex, reviewEntries.count - 1)],
                    index: min(reviewIndex, reviewEntries.count - 1),
                    count: reviewEntries.count,
                    isAnswerVisible: $isAnswerVisible,
                    store: store,
                    onPrevious: previousReviewCard,
                    onNext: nextReviewCard,
                    onClose: {
                        isInlineReviewing = false
                        isAnswerVisible = false
                    }
                )
            }

            if store.savedEntries.isEmpty {
                EmptyCollectionState(title: L10n.text(.noSavedWords, store.language), subtitle: L10n.text(.saveLookupHint, store.language))
            } else if filteredEntries.isEmpty {
                EmptyCollectionState(
                    title: store.language == .traditionalChinese ? "找不到符合的單字" : "No matching saved words",
                    subtitle: store.language == .traditionalChinese ? "調整搜尋或標籤篩選。" : "Adjust the search text or tag filter."
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 12)], spacing: 12) {
                    ForEach(filteredEntries) { entry in
                        SavedWordCard(entry: entry, store: store)
                    }
                }
            }
        }
        .sheet(isPresented: $isFlashcardModalPresented) {
            FlashcardReviewModalView(
                entries: reviewEntries,
                store: store,
                onClose: {
                    isFlashcardModalPresented = false
                }
            )
        }
    }

    private func syncToAnki() {
        Task {
            do {
                let result = try await AnkiExportService.syncToAnkiConnect(
                    entries: store.savedEntries,
                    metadata: store.savedWordMetadata
                )
                exportMessage = result.message
            } catch {
                exportMessage = store.language == .traditionalChinese ? "Anki 同步失敗 (請確認 Anki 及 AnkiConnect 已開啟)：\(error.localizedDescription)" : "Anki sync failed (Ensure Anki with AnkiConnect is running): \(error.localizedDescription)"
            }
        }
    }

    private func exportAnkiTSV() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.tabSeparatedText, .plainText]
        panel.nameFieldStringValue = "LexiLens_Anki_Deck.tsv"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = AnkiExportService.generateAnkiTSV(entries: store.savedEntries, metadata: store.savedWordMetadata)
            try data.write(to: url, options: .atomic)
            exportMessage = store.language == .traditionalChinese ? "已匯出 Anki 牌組至 \(url.lastPathComponent)" : "Exported Anki Deck to \(url.lastPathComponent)"
        } catch {
            exportMessage = store.language == .traditionalChinese ? "匯出失敗：\(error.localizedDescription)" : "Export failed: \(error.localizedDescription)"
        }
    }

    private func exportSavedWords() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "LexiLens Saved Words.csv"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try store.savedWordsCSVData().write(to: url, options: .atomic)
            exportMessage = store.language == .traditionalChinese ? "已匯出到 \(url.lastPathComponent)" : "Exported to \(url.lastPathComponent)"
        } catch {
            exportMessage = store.language == .traditionalChinese ? "匯出失敗：\(error.localizedDescription)" : "Export failed: \(error.localizedDescription)"
        }
    }

    private func startReview() {
        reviewIndex = 0
        isAnswerVisible = false
        isInlineReviewing = true
    }

    private func previousReviewCard() {
        reviewIndex = max(reviewIndex - 1, 0)
        isAnswerVisible = false
    }

    private func nextReviewCard() {
        if reviewIndex >= reviewEntries.count - 1 {
            isInlineReviewing = false
            isAnswerVisible = false
            exportMessage = store.language == .traditionalChinese ? "🎉 恭喜！您已完成今日的單字複習！" : "🎉 Congratulations! You have completed today's review!"
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                if exportMessage?.hasPrefix("🎉") == true {
                    exportMessage = nil
                }
            }
        } else {
            reviewIndex += 1
            isAnswerVisible = false
        }
    }
}

struct SavedWordsReviewPanel: View {
    let entry: LookupEntry
    let index: Int
    let count: Int
    @Binding var isAnswerVisible: Bool
    @ObservedObject var store: LexiLensStore
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onClose: () -> Void

    @AppStorage(LexiLensPreferences.flashcardClozeModeKey) private var isClozeMode = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(store.language == .traditionalChinese ? "複習模式 (SM-2)" : "Review Mode (SM-2)", systemImage: "rectangle.stack")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LexiLensTheme.teal)

                Toggle(store.language == .traditionalChinese ? "克漏字模式" : "Cloze Mode", isOn: $isClozeMode)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.leading, 8)

                Spacer()
                Text("\(index + 1) / \(count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.muted)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .foregroundStyle(LexiLensTheme.muted)
            }

            if isClozeMode && !isAnswerVisible {
                VStack(alignment: .leading, spacing: 8) {
                    Text(clozeQueryPrompt(for: entry))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(LexiLensTheme.teal)
                    Text("💡 提示：" + (entry.partOfSpeech.isEmpty ? "" : "[\(entry.partOfSpeech)] ") + entry.translation)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(LexiLensTheme.muted)
                }
            } else {
                Text(entry.query)
                    .font(.system(size: 28, weight: .bold))
            }

            if isAnswerVisible {
                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.translation)
                        .font(.system(size: 18, weight: .bold))
                    Text(entry.definition)
                        .font(.system(size: 13))
                        .lineSpacing(4)
                        .foregroundStyle(LexiLensTheme.muted)
                    if !entry.examples.isEmpty {
                        Divider().padding(.vertical, 2)
                        ForEach(entry.examples.prefix(2)) { ex in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("• " + ex.english)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(LexiLensTheme.ink)
                                Text("  " + ex.chinese)
                                    .font(.system(size: 12))
                                    .foregroundStyle(LexiLensTheme.muted)
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(store.language == .traditionalChinese ? "先回想意思，再顯示答案。" : "Recall the meaning, then reveal the answer.")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.muted)
            }

            HStack(spacing: 8) {
                Button(store.language == .traditionalChinese ? "上一張" : "Previous", action: onPrevious)
                    .disabled(index == 0)
                Button(isAnswerVisible ? (store.language == .traditionalChinese ? "隱藏答案" : "Hide Answer") : (store.language == .traditionalChinese ? "顯示答案" : "Reveal Answer")) {
                    isAnswerVisible.toggle()
                }
                .buttonStyle(.borderedProminent)
                Button(store.language == .traditionalChinese ? "下一張" : "Next", action: onNext)
                    .disabled(index >= count - 1)
                Spacer()
            }
            .font(.system(size: 12, weight: .semibold))

            if isAnswerVisible {
                Divider()
                    .padding(.vertical, 4)

                HStack(spacing: 8) {
                    Text(store.language == .traditionalChinese ? "記憶成效評分：" : "Recall Quality:")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.muted)

                    Button(action: {
                        store.recordSM2Review(for: entry.id, quality: 1)
                        onNext()
                    }) {
                        Text(store.language == .traditionalChinese ? "🔴 重來" : "🔴 Again")
                    }
                    .buttonStyle(.bordered)
                    .help(store.language == .traditionalChinese ? "完全忘記或答錯，明天再次複習" : "Forgot or incorrect, review again tomorrow")

                    Button(action: {
                        store.recordSM2Review(for: entry.id, quality: 3)
                        onNext()
                    }) {
                        Text(store.language == .traditionalChinese ? "🟡 困難" : "🟡 Hard")
                    }
                    .buttonStyle(.bordered)
                    .help(store.language == .traditionalChinese ? "勉強答對，間隔維持不變" : "Correct with difficulty, keep interval short")

                    Button(action: {
                        store.recordSM2Review(for: entry.id, quality: 4)
                        onNext()
                    }) {
                        Text(store.language == .traditionalChinese ? "🔵 良好" : "🔵 Good")
                    }
                    .buttonStyle(.bordered)
                    .help(store.language == .traditionalChinese ? "正確答對，延長複習間隔" : "Correct with some effort, extend interval")

                    Button(action: {
                        store.recordSM2Review(for: entry.id, quality: 5)
                        onNext()
                    }) {
                        Text(store.language == .traditionalChinese ? "🟢 簡單" : "🟢 Easy")
                    }
                    .buttonStyle(.bordered)
                    .help(store.language == .traditionalChinese ? "輕鬆答對，大幅延長複習間隔" : "Correct instantly, significantly extend interval")
                }
                .font(.system(size: 12, weight: .semibold))
            }
        }
        .padding(16)
        .background(LexiLensTheme.amberSoft)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LexiLensTheme.amber.opacity(0.35))
        )
    }

    private func clozeQueryPrompt(for entry: LookupEntry) -> String {
        let word = entry.query
        if let example = entry.examples.first?.english, !example.isEmpty {
            let pattern = "(?i)\\b\(NSRegularExpression.escapedPattern(for: word))\\b"
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(example.startIndex..<example.endIndex, in: example)
                let cloze = regex.stringByReplacingMatches(in: example, options: [], range: range, withTemplate: "[ ________ ]")
                if cloze != example {
                    return cloze
                }
            }
        }
        if word.count <= 3 {
            return "[ ___ ]"
        } else {
            let first = word.prefix(1)
            let last = word.suffix(1)
            return "\(first)_____\(last)"
        }
    }
}

struct SavedWordCard: View {
    let entry: LookupEntry
    @ObservedObject var store: LexiLensStore

    private var isSelected: Bool {
        store.selectedLookupID == entry.id
    }

    private var tagBinding: Binding<String> {
        Binding(
            get: { store.savedMetadata(for: entry.id).tag },
            set: { store.updateSavedTag(for: entry.id, tag: $0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Main Top Word Body (Interactive / Double-clickable)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(entry.query)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)
                        .lineLimit(1)

                    Button {
                        store.playPronunciation(for: entry.query)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LexiLensTheme.teal)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Circle())
                    .help(L10n.text(.playPronunciation, store.language))

                    Spacer()

                    Text(entry.sourceLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(LexiLensTheme.teal)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(LexiLensTheme.tealSoft)
                        .clipShape(Capsule())
                }

                Text(entry.translation)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if !entry.contextMeaning.isEmpty && !entry.contextMeaning.hasPrefix("在當前文章中作為") {
                    Text(entry.contextMeaning)
                        .font(.system(size: 12))
                        .lineSpacing(2)
                        .foregroundStyle(LexiLensTheme.muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !entry.definition.isEmpty && entry.definition != entry.translation {
                    Text(entry.definition)
                        .font(.system(size: 12))
                        .lineSpacing(2)
                        .foregroundStyle(LexiLensTheme.muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .padding(14)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                store.selectLookup(entry.id, recordHistory: false)
                NotificationCenter.default.post(name: .lexiLensShouldShowQuickLookup, object: nil)
            }
            .onTapGesture(count: 1) {
                store.selectLookup(entry.id, recordHistory: false)
            }
            .help(store.language == .traditionalChinese ? "點擊選取，按兩下進入快速查詢" : "Click to select, double-click to open Quick Lookup")

            Divider()

            // Unified Bottom Action / Tag Bar
            HStack(spacing: 8) {
                ReviewStatePill(state: store.savedMetadata(for: entry.id).reviewState, language: store.language)

                HStack(spacing: 6) {
                    Image(systemName: "tag")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.teal)

                    HighContrastTextField(
                        text: tagBinding,
                        placeholder: store.language == .traditionalChinese ? "加入標籤" : "Add tag"
                    )
                    .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 8)
                .frame(height: 28)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(LexiLensTheme.line.opacity(0.8), lineWidth: 1)
                )

                Button {
                    store.removeSaved(entry.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(LexiLensTheme.muted)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(LexiLensTheme.line.opacity(0.8), lineWidth: 1)
                )
                .help(store.language == .traditionalChinese ? "從已存單字刪除" : "Remove from saved words")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? LexiLensTheme.tealSoft.opacity(0.4) : LexiLensTheme.panelSoft)
        }
        .background(isSelected ? LexiLensTheme.tealSoft.opacity(0.2) : LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? LexiLensTheme.teal : LexiLensTheme.line, lineWidth: isSelected ? 1.5 : 1)
        )
        .shadow(color: Color.black.opacity(isSelected ? 0.06 : 0.03), radius: 4, x: 0, y: 2)
    }
}

struct HighContrastTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let textView = NSTextView()
        let placeholderLabel = NSTextField(labelWithString: placeholder)

        context.coordinator.textView = textView
        context.coordinator.placeholderLabel = placeholderLabel

        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.drawsBackground = false
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.font = .systemFont(ofSize: 12, weight: .semibold)
        textView.textColor = .labelColor
        textView.insertionPointColor = .systemTeal
        textView.selectedTextAttributes = [
            .backgroundColor: NSColor.systemBlue,
            .foregroundColor: NSColor.white
        ]

        placeholderLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        placeholderLabel.textColor = .secondaryLabelColor

        textView.translatesAutoresizingMaskIntoConstraints = false
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(placeholderLabel)
        container.addSubview(textView)

        NSLayoutConstraint.activate([
            placeholderLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            placeholderLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            textView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            textView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            textView.heightAnchor.constraint(equalToConstant: 18)
        ])

        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        if context.coordinator.textView?.string != text {
            context.coordinator.textView?.string = text
        }
        context.coordinator.placeholderLabel?.stringValue = placeholder
        context.coordinator.placeholderLabel?.isHidden = !text.isEmpty
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        @Binding var text: String
        weak var textView: NSTextView?
        weak var placeholderLabel: NSTextField?

        init(text: Binding<String>) {
            _text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text = textView.string
            placeholderLabel?.isHidden = !textView.string.isEmpty
        }
    }
}

struct ReviewStatePill: View {
    let state: SavedWordReviewState
    let language: AppLanguage

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var title: String {
        switch (state, language) {
        case (.new, .traditionalChinese): "新"
        case (.review, .traditionalChinese): "複習"
        case (.familiar, .traditionalChinese): "熟悉"
        case (.new, .english): "New"
        case (.review, .english): "Review"
        case (.familiar, .english): "Familiar"
        }
    }

    private var color: Color {
        switch state {
        case .new: LexiLensTheme.muted
        case .review: LexiLensTheme.amber
        case .familiar: LexiLensTheme.teal
        }
    }
}

struct LookupSummaryCard: View {
    enum Action {
        case none
        case removeSaved
    }

    let entry: LookupEntry
    let isSelected: Bool
    var action: Action = .none
    var actionHandler: () -> Void = {}
    var pronunciationAction: (() -> Void)?
    var language: AppLanguage = .english

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.query)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(LexiLensTheme.ink)
                    .lineLimit(1)
                Spacer()
                if let pronunciationAction {
                    Button(action: pronunciationAction) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 26)
                            .foregroundStyle(LexiLensTheme.teal)
                            .background(LexiLensTheme.tealSoft)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text(.playPronunciation, language))
                }
                Text(entry.sourceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Capsule())
                if action == .removeSaved {
                    Button {
                        actionHandler()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 26, height: 26)
                            .foregroundStyle(LexiLensTheme.muted)
                            .background(LexiLensTheme.panelSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Remove from saved words")
                }
            }

            Text(entry.translation)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LexiLensTheme.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if !entry.contextMeaning.isEmpty && !entry.contextMeaning.hasPrefix("在當前文章中作為") {
                Text(entry.contextMeaning)
                    .font(.system(size: 12))
                    .lineSpacing(2)
                    .foregroundStyle(LexiLensTheme.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !entry.definition.isEmpty && entry.definition != entry.translation {
                Text(entry.definition)
                    .font(.system(size: 12))
                    .lineSpacing(2)
                    .foregroundStyle(LexiLensTheme.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .padding(14)
        .background(isSelected ? LexiLensTheme.tealSoft : LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isSelected ? LexiLensTheme.teal : LexiLensTheme.line)
        )
    }
}

extension Sequence where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

struct EmptyCollectionState: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(LexiLensTheme.muted)
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(LexiLensTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .lexCard()
    }
}

struct StaticSettingsPageView: View {
    @ObservedObject var store: LexiLensStore
    private let localLookupURL = "http://127.0.0.1:17625"
    private let chromeExtensionVersion = "0.1.21"
    private let chromeExtensionPath = "/Users/jerrylin/Documents/GitHub/LexiLens/browser-extension/chrome"

    @State private var availableKinds: [CLIProviderKind] = []
    @State private var testOutput: String?
    @State private var isTesting = false

    private func rescanProviders() {
        availableKinds = CLIDetector().availableKinds()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.text(.settingsTitle, store.language))
                    .font(.system(size: 34, weight: .bold))
                Text(L10n.text(.settingsSubtitle, store.language))
                    .font(.system(size: 15))
                    .foregroundStyle(LexiLensTheme.muted)
            }

            DefinitionCard(title: store.language == .traditionalChinese ? "外觀與語言" : "Appearance & Language") {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.language == .traditionalChinese ? "外觀主題模式" : "Theme Mode")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LexiLensTheme.ink)
                        ThemeSegmentedControl(themeMode: $store.themeMode, language: store.language)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.language == .traditionalChinese ? "介面顯示語言" : "Interface Language")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LexiLensTheme.ink)
                        LanguageSegmentedControl(language: $store.language)
                    }
                }
            }

            SetupChecklistPanel(
                store: store,
                expectedExtensionVersion: chromeExtensionVersion,
                extensionPath: chromeExtensionPath
            )

            DefinitionCard(title: L10n.text(.lookup, store.language)) {
                VStack(spacing: 12) {
                    ToggleRow(title: L10n.text(.useLocalDictionaryFirst, store.language), subtitle: L10n.text(.useLocalDictionaryFirstSubtitle, store.language), isOn: $store.useLocalDictionaryFirst)
                    ToggleRow(title: L10n.text(.explainSelectedContext, store.language), subtitle: L10n.text(.explainSelectedContextSubtitle, store.language), isOn: $store.explainSelectedContext)
                }
            }

            DefinitionCard(title: store.language == .traditionalChinese ? "語音與剪貼簿" : "Speech & Clipboard") {
                VStack(spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.language == .traditionalChinese ? "發音口音偏好" : "Pronunciation Accent")
                                .font(.system(size: 13, weight: .semibold))
                            Text(store.language == .traditionalChinese ? "選擇單字發音時的英文口音 (美音 / 英音 / 澳音)。" : "Choose the voice accent for word pronunciation.")
                                .font(.system(size: 11))
                                .foregroundStyle(LexiLensTheme.muted)
                        }
                        Spacer()
                        Picker("", selection: $store.speechAccent) {
                            ForEach(SpeechAccent.allCases) { accent in
                                Text(accent.displayName).tag(accent)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 180)
                    }

                    Divider()

                    ToggleRow(
                        title: store.language == .traditionalChinese ? "複製單字自動查詞 (Clipboard Auto-Lookup)" : "Clipboard Auto-Lookup",
                        subtitle: store.language == .traditionalChinese ? "在任何 App 中按 ⌘C 複製英文單字時，自動載入並在背景查詢。" : "Automatically lookup words copied to clipboard across apps.",
                        isOn: $store.clipboardAutoLookup
                    )
                }
            }

            DefinitionCard(title: store.language == .traditionalChinese ? "字典查詢優先順序" : "Dictionary Priority Order") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(store.language == .traditionalChinese ? "查詢時會依此順序逐一檢索字典資料來源：" : "Lookups will query dictionary sources in this order:")
                        .font(.system(size: 11))
                        .foregroundStyle(LexiLensTheme.muted)

                    ForEach(Array(store.dictionaryOrder.enumerated()), id: \.element) { index, kind in
                        HStack(spacing: 10) {
                            Text("\(index + 1).")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(LexiLensTheme.teal)
                                .frame(width: 18, alignment: .leading)

                            Text(kind.displayName)
                                .font(.system(size: 13, weight: .semibold))

                            Spacer()

                            Button {
                                moveDictionaryOrder(from: index, delta: -1)
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 11, weight: .bold))
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                            .disabled(index == 0)

                            Button {
                                moveDictionaryOrder(from: index, delta: 1)
                            } label: {
                                Image(systemName: "arrow.down")
                                    .font(.system(size: 11, weight: .bold))
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                            .disabled(index == store.dictionaryOrder.count - 1)
                        }
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(LexiLensTheme.panelSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
            }

            DefinitionCard(title: store.language == .traditionalChinese ? "快捷鍵" : "Keyboard Shortcuts") {
                VStack(alignment: .leading, spacing: 12) {
                    Text(store.language == .traditionalChinese ? "點右側快捷鍵即可選擇組合；「開啟 Menu Bar 查詢」是全系統 hotkey。" : "Choose a shortcut from the right. Show Menu Bar Lookup is a global hotkey.")
                        .font(.system(size: 11))
                        .foregroundStyle(LexiLensTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "快速查詢" : "Quick Lookup",
                        selection: $store.quickLookupShortcut
                    )
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "儲存目前單字" : "Save Current Word",
                        selection: $store.saveWordShortcut
                    )
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "重設本機字典" : "Reset Local Dictionary",
                        selection: $store.resetDictionaryShortcut
                    )
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "開啟 Menu Bar 查詢" : "Show Menu Bar Lookup",
                        selection: $store.menuBarLookupShortcut
                    )
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "查詢選取文字" : "Lookup Selected Text",
                        selection: $store.selectedTextLookupShortcut
                    )
                    ShortcutPickerRow(
                        title: store.language == .traditionalChinese ? "OCR 螢幕框選查詞" : "OCR Screen Capture Lookup",
                        selection: $store.ocrLookupShortcut
                    )
                }
            }

            DefinitionCard(title: store.language == .traditionalChinese ? "瀏覽器與工具列" : "Browser & Menu Bar") {
                VStack(alignment: .leading, spacing: 10) {
                    IntegrationStatusRow(
                        systemImage: "menubar.rectangle",
                        title: store.language == .traditionalChinese ? "Menu Bar 快速查詢" : "Menu Bar Quick Lookup",
                        subtitle: store.language == .traditionalChinese ? "已啟用，可從 macOS 選單列輸入單字查詢。" : "Enabled. Lookup words from the macOS menu bar.",
                        status: store.language == .traditionalChinese ? "已可用" : "Ready",
                        isReady: true
                    )
                    IntegrationStatusRow(
                        systemImage: "network",
                        title: store.language == .traditionalChinese ? "本機查詢服務" : "Local Lookup Service",
                        subtitle: store.language == .traditionalChinese ? "Chrome extension 和 Menu Bar 會透過 \(localLookupURL) 查詢本機字典。" : "Chrome extension and Menu Bar lookup use \(localLookupURL) for local dictionary results.",
                        status: store.language == .traditionalChinese ? "執行中" : "Running",
                        isReady: true
                    )
                    IntegrationStatusRow(
                        systemImage: "safari",
                        title: store.language == .traditionalChinese ? "Safari / Chrome 選取文字查詢" : "Safari / Chrome Selected Text Lookup",
                        subtitle: store.language == .traditionalChinese ? "選取網頁文字後按 hotkey，即可用 Menu Bar 顯示查詢結果。" : "Select webpage text and press the hotkey to show the result in the Menu Bar popover.",
                        status: store.language == .traditionalChinese ? "已可用" : "Ready",
                        isReady: true
                    )
                    IntegrationStatusRow(
                        systemImage: "safari",
                        title: store.language == .traditionalChinese ? "網頁點擊浮窗翻譯" : "In-page Click Translation",
                        subtitle: store.language == .traditionalChinese ? "Chrome extension 可在網頁選字後顯示本機字典浮窗。" : "Chrome extension can show local dictionary popovers after webpage selection.",
                        status: store.language == .traditionalChinese ? "已可用" : "Ready",
                        isReady: true
                    )
                    ChromeExtensionInstallBox(
                        version: chromeExtensionVersion,
                        path: chromeExtensionPath,
                        lastPingAt: store.lastChromeExtensionPingAt,
                        detectedVersion: store.lastChromeExtensionVersion,
                        language: store.language
                    )
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.language == .traditionalChinese ? "網頁浮窗觸發方式" : "Web Popover Trigger")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(LexiLensTheme.ink.opacity(0.78))
                        WebSelectionTriggerControl(mode: $store.webSelectionTriggerMode, language: store.language)
                        
                        Toggle(
                            store.language == .traditionalChinese ? "查詞時自動朗讀發音 (Auto-Pronounce)" : "Auto-pronounce on word lookup",
                            isOn: $store.autoPronounceOnLookup
                        )
                        .toggleStyle(.checkbox)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LexiLensTheme.ink)
                        .padding(.top, 4)
                    }
                    .padding(.top, 4)
                }
            }

            DefinitionCard(title: L10n.text(.dictionaryImport, store.language)) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.text(.importDictionarySubtitle, store.language))
                        .font(.system(size: 12))
                        .foregroundStyle(LexiLensTheme.muted)
                    HStack(spacing: 10) {
                        Button {
                            openDictionaryImportPanel()
                        } label: {
                            Label(L10n.text(.importDictionary, store.language), systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.dictionaryWorkPhase.isWorking)

                        Button(role: .destructive) {
                            store.resetLocalDictionary()
                        } label: {
                            Label(L10n.text(.resetDictionary, store.language), systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.dictionaryWorkPhase.isWorking)

                    }

                    if store.dictionaryWorkPhase.isWorking {
                        VStack(alignment: .leading, spacing: 6) {
                            ProgressView()
                                .progressViewStyle(.linear)
                                .frame(maxWidth: 360)
                            Text(store.dictionaryWorkPhase.message)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(LexiLensTheme.teal)
                        }
                    }

                    if let importStatus = store.importStatus {
                        Text(importStatus)
                            .font(.system(size: 12))
                            .foregroundStyle(importStatus.hasPrefix("Import failed") ? Color.red.opacity(0.85) : LexiLensTheme.muted)
                            .lineLimit(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    ImportedDictionariesList(dictionaries: store.importedDictionaries, language: store.language)
                }
            }

            DefinitionCard(title: L10n.text(.privacy, store.language)) {
                VStack(spacing: 12) {
                    PermissionStatusPanel(language: store.language)
                    ToggleRow(title: L10n.text(.saveReadingHistory, store.language), subtitle: L10n.text(.saveReadingHistorySubtitle, store.language), isOn: $store.saveReadingHistory)
                    ToggleRow(title: L10n.text(.shareDiagnostics, store.language), subtitle: L10n.text(.shareDiagnosticsSubtitle, store.language), isOn: $store.shareDiagnostics)
                }
            }

            DefinitionCard(title: "AI 語境解讀") {
                contextExplanationSection
            }
        }
        .onAppear { rescanProviders() }
    }

    private var contextExplanationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("選取網頁文字時,用本機 AI CLI 解讀它在句中的意思。免 API key。")
                .font(.system(size: 12))
                .foregroundStyle(LexiLensTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(CLIProviderKind.allCases) { kind in
                let isAvailable = availableKinds.contains(kind)
                HStack(spacing: 10) {
                    Image(systemName: store.selectedCLIProvider == kind ? "largecircle.fill.circle" : "circle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(store.selectedCLIProvider == kind ? LexiLensTheme.teal : (isAvailable ? LexiLensTheme.ink : LexiLensTheme.muted))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kind.displayName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isAvailable ? LexiLensTheme.ink : LexiLensTheme.muted)
                        Text(isAvailable ? "已偵測到" : "未偵測到")
                            .font(.system(size: 11))
                            .foregroundStyle(isAvailable ? LexiLensTheme.teal : LexiLensTheme.muted)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    guard isAvailable else { return }
                    store.selectedCLIProvider = kind
                }
            }

            HStack(spacing: 8) {
                Button("重新掃描") { rescanProviders() }
                    .buttonStyle(.bordered)
                Button(isTesting ? "測試中…" : "測試") { runTest() }
                    .buttonStyle(.bordered)
                    .disabled(store.selectedCLIProvider == nil || isTesting)
            }
            .controlSize(.small)

            HStack {
                Text(store.language == .traditionalChinese ? "觸發快捷鍵" : "Trigger Shortcut")
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                Spacer()
                TextField(
                    "",
                    text: Binding(
                        get: { store.contextExplanationHotkey },
                        set: { store.contextExplanationHotkey = ContextExplanationHotkey.normalize($0) }
                    ),
                    prompt: Text("e").foregroundColor(LexiLensTheme.muted)
                )
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .foregroundStyle(LexiLensTheme.ink)
                .frame(width: 44, height: 28)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(LexiLensTheme.line, lineWidth: 1)
                )
            }
            Text(store.language == .traditionalChinese ? "在選字氣泡中按此鍵(或點按鈕)才會呼叫 AI 解讀，平常不會用到 AI。" : "Press this key in the popover (or click button) to request AI explanation.")
                .font(.system(size: 11))
                .foregroundStyle(LexiLensTheme.muted)

            if availableKinds.isEmpty {
                Text("未偵測到任何支援的 AI CLI(Claude Code / Codex)。安裝後點「重新掃描」。")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let testOutput {
                Text(testOutput)
                    .font(.system(size: 11))
                    .foregroundStyle(LexiLensTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LexiLensTheme.panelSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(LexiLensTheme.line)
                    )
            }
        }
    }

    private func runTest() {
        guard let kind = store.selectedCLIProvider, let path = CLIDetector().locate(kind) else { return }
        isTesting = true
        testOutput = nil
        let provider: CLIProvider
        switch kind {
        case .antigravity: provider = AntigravityProvider()
        case .claudeCode: provider = ClaudeCodeProvider()
        case .codex: provider = CodexProvider()
        }
        let service = ContextExplanationService(provider: provider, runner: SubprocessRunner(), executablePath: path)
        Task { @MainActor in
            let result = await service.explain(word: "moat", sentence: "The company has a wide economic moat.")
            switch result {
            case .explained(let t): testOutput = "✅ \(t)"
            case .timedOut: testOutput = "⏱ 測試逾時"
            case .failed: testOutput = "❌ 測試失敗"
            case .unavailable: testOutput = "未選擇可用的 CLI"
            }
            isTesting = false
        }
    }

    private func moveDictionaryOrder(from index: Int, delta: Int) {
        let newIndex = index + delta
        guard newIndex >= 0 && newIndex < store.dictionaryOrder.count else { return }
        var list = store.dictionaryOrder
        let item = list.remove(at: index)
        list.insert(item, at: newIndex)
        store.dictionaryOrder = list
    }

    private func openDictionaryImportPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.text(.importDictionary, store.language)
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.json, .commaSeparatedText, .plainText, .text, UTType(filenameExtension: "u8") ?? .plainText]

        if panel.runModal() == .OK, let url = panel.url {
            store.importDictionary(from: url)
        }
    }
}

private struct SetupChecklistPanel: View {
    @ObservedObject var store: LexiLensStore
    let expectedExtensionVersion: String
    let extensionPath: String
    @State private var now = Date()
    @State private var isAccessibilityTrusted = AXIsProcessTrusted()

    private var language: AppLanguage { store.language }
    private var appInstalled: Bool { FileManager.default.fileExists(atPath: "/Applications/LexiLens.app") }
    private var extensionConnected: Bool {
        guard let lastPingAt = store.lastChromeExtensionPingAt else { return false }
        return now.timeIntervalSince(lastPingAt) < 25
    }
    private var extensionVersionMatches: Bool {
        store.lastChromeExtensionVersion == expectedExtensionVersion
    }
    private var hasImportedDictionary: Bool { !store.importedDictionaries.isEmpty }

    var body: some View {
        DefinitionCard(title: language == .traditionalChinese ? "設定檢查清單" : "Setup Checklist") {
            VStack(alignment: .leading, spacing: 10) {
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "App 已安裝到 /Applications" : "App installed in /Applications",
                    detail: appInstalled ? "/Applications/LexiLens.app" : (language == .traditionalChinese ? "執行 make reinstall 以安裝固定路徑。" : "Run make reinstall to install a stable app path."),
                    isReady: appInstalled,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "本機查詢服務執行中" : "Local lookup server running",
                    detail: "http://127.0.0.1:17625",
                    isReady: true,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "輔助使用權限" : "Accessibility permission",
                    detail: isAccessibilityTrusted ? (language == .traditionalChinese ? "已允許" : "Allowed") : (language == .traditionalChinese ? "需要到隱私權設定開啟。" : "Open Privacy Settings to allow it."),
                    isReady: isAccessibilityTrusted,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "Chrome extension 已連線" : "Chrome extension detected",
                    detail: extensionConnected ? lastExtensionPingText : (language == .traditionalChinese ? "重新載入 extension，並刷新網頁。" : "Reload the extension and refresh a page."),
                    isReady: extensionConnected,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "Chrome extension 版本符合" : "Chrome extension version matches",
                    detail: detectedExtensionVersionText,
                    isReady: extensionVersionMatches,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "已匯入字典" : "Dictionary imported",
                    detail: hasImportedDictionary
                        ? (language == .traditionalChinese ? "\(store.importedDictionaries.count) 本字典" : "\(store.importedDictionaries.count) dictionaries")
                        : (language == .traditionalChinese ? "尚未匯入字典，仍可使用內建 seed entries。" : "No imported dictionary yet; seed entries are still available."),
                    isReady: hasImportedDictionary,
                    language: language
                )
                SetupChecklistRow(
                    title: language == .traditionalChinese ? "Menu Bar hotkey 已設定" : "Menu Bar hotkey configured",
                    detail: store.menuBarLookupShortcut.label,
                    isReady: true,
                    language: language
                )

                HStack(spacing: 10) {
                    Button {
                        isAccessibilityTrusted = AXIsProcessTrusted()
                        now = Date()
                    } label: {
                        Label(language == .traditionalChinese ? "重新檢查" : "Refresh", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(extensionPath, forType: .string)
                    } label: {
                        Label(language == .traditionalChinese ? "複製 extension 路徑" : "Copy extension path", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }
                .controlSize(.small)
                .padding(.top, 2)
            }
        }
        .onAppear {
            isAccessibilityTrusted = AXIsProcessTrusted()
        }
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { value in
            now = value
        }
    }

    private var lastExtensionPingText: String {
        guard let lastPingAt = store.lastChromeExtensionPingAt else {
            return language == .traditionalChinese ? "尚未收到 ping" : "No ping yet"
        }
        let seconds = max(0, Int(now.timeIntervalSince(lastPingAt)))
        return language == .traditionalChinese ? "\(seconds) 秒前" : "\(seconds) seconds ago"
    }

    private var detectedExtensionVersionText: String {
        guard let detected = store.lastChromeExtensionVersion else {
            return language == .traditionalChinese
                ? "預期 v\(expectedExtensionVersion)，尚未偵測到版本。"
                : "Expected v\(expectedExtensionVersion); no detected version yet."
        }
        return language == .traditionalChinese
            ? "偵測 v\(detected)，預期 v\(expectedExtensionVersion)。"
            : "Detected v\(detected); expected v\(expectedExtensionVersion)."
    }
}

private struct SetupChecklistRow: View {
    let title: String
    let detail: String
    let isReady: Bool
    let language: AppLanguage

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isReady ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isReady ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.ink)
                    Text(statusText)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(isReady ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isReady ? LexiLensTheme.tealSoft : Color(red: 1.0, green: 0.91, blue: 0.89))
                        .clipShape(Capsule())
                }
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(LexiLensTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var statusText: String {
        if isReady {
            return language == .traditionalChinese ? "已完成" : "Ready"
        }
        return language == .traditionalChinese ? "需設定" : "Needs setup"
    }
}

private struct PermissionStatusPanel: View {
    let language: AppLanguage
    @State private var isAccessibilityTrusted = AXIsProcessTrusted()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PermissionStatusRow(
                systemImage: "accessibility",
                title: language == .traditionalChinese ? "輔助使用權限" : "Accessibility Permission",
                subtitle: language == .traditionalChinese ? "用於全系統 hotkey 讀取目前選取文字。" : "Used by global hotkeys to read the current selected text.",
                status: isAccessibilityTrusted
                    ? (language == .traditionalChinese ? "已允許" : "Allowed")
                    : (language == .traditionalChinese ? "需要開啟" : "Required"),
                isReady: isAccessibilityTrusted
            )

            PermissionStatusRow(
                systemImage: "applescript",
                title: language == .traditionalChinese ? "自動化權限" : "Automation Permission",
                subtitle: language == .traditionalChinese ? "Chrome / Safari 選取文字查詢會在第一次使用時由 macOS 要求授權。" : "Chrome / Safari selected-text lookup prompts for macOS approval when first used.",
                status: language == .traditionalChinese ? "使用時確認" : "Prompted on use",
                isReady: true
            )

            HStack(spacing: 10) {
                Button {
                    openPrivacySettings()
                } label: {
                    Label(language == .traditionalChinese ? "開啟隱私權設定" : "Open Privacy Settings", systemImage: "gearshape")
                }
                .buttonStyle(.bordered)

                Button {
                    isAccessibilityTrusted = AXIsProcessTrusted()
                } label: {
                    Label(language == .traditionalChinese ? "重新檢查" : "Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.small)
        }
        .padding(10)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
        .onAppear {
            isAccessibilityTrusted = AXIsProcessTrusted()
        }
    }

    private func openPrivacySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation",
            "x-apple.systempreferences:com.apple.preference.security"
        ]

        for value in urls {
            guard let url = URL(string: value) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }
}

private struct PermissionStatusRow: View {
    let systemImage: String
    let title: String
    let subtitle: String
    let status: String
    let isReady: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isReady ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                .frame(width: 24, height: 24)
                .background(isReady ? LexiLensTheme.tealSoft : Color(red: 1.0, green: 0.91, blue: 0.89))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.ink)
                    Text(status)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(isReady ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isReady ? LexiLensTheme.tealSoft : Color(red: 1.0, green: 0.91, blue: 0.89))
                        .clipShape(Capsule())
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(LexiLensTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct ChromeExtensionInstallBox: View {
    let version: String
    let path: String
    let lastPingAt: Date?
    let detectedVersion: String?
    let language: AppLanguage
    @State private var didCopyPath = false
    @State private var now = Date()

    private var isConnected: Bool {
        guard let lastPingAt else { return false }
        return now.timeIntervalSince(lastPingAt) < 25
    }

    private var statusText: String {
        if isConnected {
            return language == .traditionalChinese ? "已連線" : "Connected"
        }
        return language == .traditionalChinese ? "尚未偵測" : "Not detected"
    }

    private var detailText: String {
        guard let lastPingAt else {
            return language == .traditionalChinese
                ? "尚未收到 Chrome extension ping。請確認 extension 已重新載入，並刷新正在測試的網頁。"
                : "No Chrome extension ping received yet. Reload the extension and refresh the page you are testing."
        }

        let seconds = max(0, Int(now.timeIntervalSince(lastPingAt)))
        if isConnected {
            return language == .traditionalChinese
                ? "最近一次 extension ping：\(seconds) 秒前。"
                : "Last extension ping: \(seconds) seconds ago."
        }
        return language == .traditionalChinese
            ? "最後一次 extension ping 已超過 \(seconds) 秒；請刷新網頁或重新載入 extension。"
            : "Last extension ping was \(seconds) seconds ago. Refresh the page or reload the extension."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "puzzlepiece.extension")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.teal)
                Text(language == .traditionalChinese ? "Chrome Extension" : "Chrome Extension")
                    .font(.system(size: 12, weight: .heavy))
                Text("v\(version)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Capsule())
                Text(statusText)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isConnected ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(isConnected ? LexiLensTheme.tealSoft : Color(red: 1.0, green: 0.91, blue: 0.89))
                    .clipShape(Capsule())
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(path, forType: .string)
                    didCopyPath = true
                } label: {
                    Label(
                        didCopyPath
                            ? (language == .traditionalChinese ? "已複製" : "Copied")
                            : (language == .traditionalChinese ? "複製路徑" : "Copy Path"),
                        systemImage: didCopyPath ? "checkmark" : "doc.on.doc"
                    )
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text(language == .traditionalChinese ? "在 chrome://extensions 開啟 Developer mode，按 Load unpacked，選擇此資料夾。" : "Open chrome://extensions, enable Developer mode, click Load unpacked, and choose this folder.")
                .font(.system(size: 11))
                .foregroundStyle(LexiLensTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Text(detailText)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isConnected ? LexiLensTheme.teal : Color(red: 0.72, green: 0.25, blue: 0.21))
                .fixedSize(horizontal: false, vertical: true)

            Text(detectedVersionText)
                .font(.system(size: 11))
                .foregroundStyle(LexiLensTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Text(path)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(LexiLensTheme.ink.opacity(0.76))
                .lineLimit(2)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(LexiLensTheme.line)
                )
        }
        .padding(10)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { value in
            now = value
        }
    }

    private var detectedVersionText: String {
        guard let detectedVersion else {
            return language == .traditionalChinese
                ? "偵測版本：尚未收到。"
                : "Detected version: not received yet."
        }

        return language == .traditionalChinese
            ? "偵測版本：v\(detectedVersion)。"
            : "Detected version: v\(detectedVersion)."
    }
}

private struct WebSelectionTriggerControl: View {
    @Binding var mode: WebSelectionTriggerMode
    let language: AppLanguage

    var body: some View {
        HStack(spacing: 0) {
            ForEach(WebSelectionTriggerMode.allCases) { option in
                Button {
                    mode = option
                } label: {
                    Text(language == .traditionalChinese ? option.traditionalChineseTitle : option.englishTitle)
                        .font(.system(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .foregroundStyle(mode == option ? .white : LexiLensTheme.ink.opacity(0.78))
                        .background(mode == option ? LexiLensTheme.teal : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

private struct ShortcutPickerRow: View {
    let title: String
    @Binding var selection: AppShortcut
    @State private var isRecording = false

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(LexiLensTheme.ink)
            Spacer()
            Button {
                isRecording = true
            } label: {
                Text(isRecording ? "Recording..." : selection.label)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(isRecording ? Color.white : LexiLensTheme.ink)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .frame(width: 134)
            .frame(height: 32)
            .background(isRecording ? LexiLensTheme.teal : LexiLensTheme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isRecording ? LexiLensTheme.teal : LexiLensTheme.line, lineWidth: 1)
            )
            .background(
                ShortcutRecorderRepresentable(isRecording: $isRecording) { shortcut in
                    selection = shortcut
                    isRecording = false
                }
            )
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ShortcutRecorderRepresentable: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onCapture: (AppShortcut) -> Void

    func makeNSView(context: Context) -> RecorderView {
        let view = RecorderView()
        view.onCapture = onCapture
        return view
    }

    func updateNSView(_ nsView: RecorderView, context: Context) {
        nsView.onCapture = onCapture
        if isRecording {
            DispatchQueue.main.async {
                nsView.window?.makeFirstResponder(nsView)
            }
        }
    }

    final class RecorderView: NSView {
        var onCapture: ((AppShortcut) -> Void)?

        override var acceptsFirstResponder: Bool { true }

        override func keyDown(with event: NSEvent) {
            let usefulModifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
            guard !usefulModifiers.isEmpty else {
                NSSound.beep()
                return
            }

            onCapture?(
                AppShortcut(
                    keyCode: UInt32(event.keyCode),
                    modifiers: usefulModifiers,
                    characters: event.charactersIgnoringModifiers ?? ""
                )
            )
        }
    }
}

private struct IntegrationStatusRow: View {
    let systemImage: String
    let title: String
    let subtitle: String
    let status: String
    let isReady: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isReady ? LexiLensTheme.teal : LexiLensTheme.muted)
                .frame(width: 26, height: 26)
                .background(isReady ? LexiLensTheme.tealSoft : LexiLensTheme.panelSoft)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.ink)
                    Text(status)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(isReady ? LexiLensTheme.teal : LexiLensTheme.muted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isReady ? LexiLensTheme.tealSoft : LexiLensTheme.panelSoft)
                        .clipShape(Capsule())
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(LexiLensTheme.muted)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct ImportedDictionariesList: View {
    let dictionaries: [ImportedDictionary]
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(language == .traditionalChinese ? "已匯入字典" : "Imported dictionaries")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(LexiLensTheme.muted)
                .textCase(.uppercase)

            if dictionaries.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "books.vertical")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(LexiLensTheme.muted)
                    Text(language == .traditionalChinese ? "尚未匯入字典" : "No imported dictionaries yet")
                        .font(.system(size: 12))
                        .foregroundStyle(LexiLensTheme.muted)
                }
                .padding(.top, 2)
            } else {
                VStack(spacing: 8) {
                    ForEach(dictionaries) { dictionary in
                        HStack(spacing: 10) {
                            Image(systemName: "books.vertical.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(LexiLensTheme.teal)
                                .frame(width: 24, height: 24)
                                .background(LexiLensTheme.tealSoft)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(dictionary.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(LexiLensTheme.ink)
                                    .lineLimit(1)
                                Text(language == .traditionalChinese ? "\(dictionary.format) · \(dictionary.entryCount.formatted()) 筆詞條" : "\(dictionary.format) · \(dictionary.entryCount.formatted()) entries")
                                    .font(.system(size: 11))
                                    .foregroundStyle(LexiLensTheme.muted)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .background(LexiLensTheme.panelSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(LexiLensTheme.line)
                        )
                    }
                }
            }
        }
        .padding(.top, 4)
    }
}

struct SourcesPageView: View {
    @ObservedObject var store: LexiLensStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.text(.sourcesTitle, store.language))
                    .font(.system(size: 34, weight: .bold))
                Text(L10n.text(.sourcesSubtitle, store.language))
                    .font(.system(size: 15))
                    .foregroundStyle(LexiLensTheme.muted)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                SourceStatusCard(
                    title: L10n.text(.localDictionary, store.language),
                    subtitle: L10n.text(.localDictionarySubtitle, store.language),
                    status: store.useLocalDictionaryFirst ? L10n.text(.preferred, store.language) : L10n.text(.available, store.language),
                    isEnabled: true
                )
                SourceStatusCard(
                    title: L10n.text(.aiContext, store.language),
                    subtitle: L10n.text(.aiContextSubtitle, store.language),
                    status: store.explainSelectedContext ? L10n.text(.enabled, store.language) : L10n.text(.paused, store.language),
                    isEnabled: store.explainSelectedContext
                )
                SourceStatusCard(
                    title: L10n.text(.browserHelper, store.language),
                    subtitle: L10n.text(.browserHelperSubtitle, store.language),
                    status: L10n.text(.prototype, store.language),
                    isEnabled: true
                )
            }

            DefinitionCard(title: L10n.text(.browserSelectionPopover, store.language)) {
                BrowserPreviewView(language: store.language)
                    .frame(height: 520)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: LexiLensStore

    var body: some View {
        ScrollView {
            StaticSettingsPageView(store: store)
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 560, idealWidth: 640, minHeight: 520, idealHeight: 680)
        .background(LexiLensTheme.window)
    }
}

struct ToggleRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ThemeSegmentedControl: View {
    @Binding var themeMode: AppThemeMode
    let language: AppLanguage

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppThemeMode.allCases) { option in
                Button {
                    themeMode = option
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.icon)
                            .font(.system(size: 12))
                        Text(option.title(for: language))
                            .font(.system(size: 13, weight: themeMode == option ? .semibold : .regular))
                    }
                    .foregroundStyle(themeMode == option ? .white : LexiLensTheme.ink)
                    .frame(width: 120, height: 32)
                    .background(themeMode == option ? LexiLensTheme.teal : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
    }
}

struct LanguageSegmentedControl: View {
    @Binding var language: AppLanguage

    var body: some View {
        HStack(spacing: 3) {
            ForEach(AppLanguage.allCases) { option in
                Button {
                    language = option
                } label: {
                    Text(option.displayName)
                        .font(.system(size: 13, weight: language == option ? .semibold : .regular))
                        .foregroundStyle(language == option ? .white : LexiLensTheme.ink)
                        .frame(width: 118, height: 32)
                        .background(language == option ? LexiLensTheme.teal : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
    }
}

struct SourceStatusCard: View {
    let title: String
    let subtitle: String
    let status: String
    let isEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                Text(status)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isEnabled ? LexiLensTheme.teal : LexiLensTheme.muted)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(isEnabled ? LexiLensTheme.tealSoft : LexiLensTheme.panelSoft)
                    .clipShape(Capsule())
            }
            Text(subtitle)
                .font(.system(size: 12))
                .lineSpacing(3)
                .foregroundStyle(LexiLensTheme.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .padding(14)
        .lexCard()
    }
}
