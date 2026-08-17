import SwiftUI
import AppKit

struct FlashcardReviewModalView: View {
    let entries: [LookupEntry]
    @ObservedObject var store: LexiLensStore
    let onClose: () -> Void

    @State private var currentIndex = 0
    @State private var isFlipped = false
    @AppStorage(LexiLensPreferences.flashcardClozeModeKey) private var isClozeMode = false
    @AppStorage(LexiLensPreferences.flashcardAutoPronounceKey) private var autoPronounce = false
    @State private var isCompleted = false
    @State private var ratingHistory: [String: Int] = [:]
    @State private var keyMonitor: Any?

    private var currentEntry: LookupEntry? {
        guard !entries.isEmpty && currentIndex < entries.count else { return nil }
        return entries[currentIndex]
    }

    private var progressFraction: Double {
        guard !entries.isEmpty else { return 1.0 }
        return Double(currentIndex + (isCompleted ? 1 : 0)) / Double(entries.count)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header Bar
            headerBar
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 14)

            // Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(LexiLensTheme.line.opacity(0.5))
                        .frame(height: 4)

                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [LexiLensTheme.teal, Color.cyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * CGFloat(progressFraction), height: 4)
                        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: progressFraction)
                }
            }
            .frame(height: 4)

            // Main Card Stage
            if isCompleted {
                completionView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            } else if let entry = currentEntry {
                cardStage(for: entry)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
            } else {
                emptyStateView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 640, minHeight: 520)
        .background(LexiLensTheme.window)
        .onAppear {
            setupKeyboardMonitor()
            if autoPronounce, let entry = currentEntry {
                store.playPronunciation(for: entry.query)
            }
        }
        .onDisappear {
            removeKeyboardMonitor()
        }
    }

    // MARK: - Header
    private var headerBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Image(systemName: "rectangle.stack.badge.play.fill")
                        .foregroundStyle(LexiLensTheme.teal)
                    Text(store.language == .traditionalChinese ? "單字翻卡複習" : "Flashcard Review")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)
                }
                Text(
                    isCompleted
                        ? (store.language == .traditionalChinese ? "複習已全部完成" : "All cards completed")
                        : "\(currentIndex + 1) / \(entries.count) " + (store.language == .traditionalChinese ? "張單字卡" : "cards")
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(LexiLensTheme.muted)
            }

            Spacer()

            if !isCompleted {
                Toggle(store.language == .traditionalChinese ? "克漏字" : "Cloze", isOn: $isClozeMode)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 11, weight: .medium))
                    .help(store.language == .traditionalChinese ? "在正面隱藏單字全稱，測試主動回憶" : "Hide word on front to test active recall")

                Toggle(store.language == .traditionalChinese ? "自動發音" : "Auto Audio", isOn: $autoPronounce)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .font(.system(size: 11, weight: .medium))
                    .help(store.language == .traditionalChinese ? "切換至下一張卡片時自動發音" : "Automatically pronounce word on new card")
            }

            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(LexiLensTheme.muted)
            }
            .buttonStyle(.plain)
            .help(store.language == .traditionalChinese ? "結束複習 (Esc)" : "Exit Review (Esc)")
        }
    }

    // MARK: - Card Stage
    private func cardStage(for entry: LookupEntry) -> some View {
        VStack(spacing: 16) {
            ZStack {
                // Back Side of Card
                cardBack(for: entry)
                    .opacity(isFlipped ? 1.0 : 0.0)
                    .rotation3DEffect(
                        .degrees(isFlipped ? 0 : -180),
                        axis: (x: 0.0, y: 1.0, z: 0.0),
                        perspective: 0.7
                    )

                // Front Side of Card
                cardFront(for: entry)
                    .opacity(isFlipped ? 0.0 : 1.0)
                    .rotation3DEffect(
                        .degrees(isFlipped ? 180 : 0),
                        axis: (x: 0.0, y: 1.0, z: 0.0),
                        perspective: 0.7
                    )
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isFlipped)
            .onTapGesture {
                flipCard()
            }

            // Bottom Actions & Controls
            if isFlipped {
                ratingButtons(for: entry)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                frontActions(for: entry)
                    .transition(.opacity)
            }
        }
    }

    // MARK: - Card Front
    private func cardFront(for entry: LookupEntry) -> some View {
        let metadata = store.savedMetadata(for: entry.id)

        return VStack(spacing: 20) {
            // Top badges
            HStack {
                if !metadata.tag.isEmpty {
                    Text(metadata.tag)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.teal)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(LexiLensTheme.tealSoft)
                        .clipShape(Capsule())
                }

                if !entry.partOfSpeech.isEmpty {
                    Text(entry.partOfSpeech)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.muted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(LexiLensTheme.line.opacity(0.4))
                        .clipShape(Capsule())
                }

                Spacer()

                Button {
                    store.playPronunciation(for: entry.query)
                } label: {
                    Label(store.language == .traditionalChinese ? "發音 (P)" : "Audio (P)", systemImage: "speaker.wave.2.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.teal)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(LexiLensTheme.tealSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // Main Query Text
            VStack(spacing: 8) {
                if isClozeMode {
                    Text(clozePrompt(for: entry))
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .foregroundStyle(LexiLensTheme.teal)
                        .multilineTextAlignment(.center)
                } else {
                    Text(entry.query)
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(LexiLensTheme.ink)
                        .multilineTextAlignment(.center)
                }

                if !entry.phonetic.isEmpty {
                    Text(entry.phonetic)
                        .font(.system(size: 16, weight: .medium, design: .serif))
                        .foregroundStyle(LexiLensTheme.muted)
                }
            }

            // Example context if available
            if let example = entry.examples.first {
                VStack(spacing: 4) {
                    Text("“\(highlightQueryInExample(example.english, query: entry.query))”")
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .foregroundStyle(LexiLensTheme.ink.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(LexiLensTheme.panelSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Spacer()

            // Flip Hint
            HStack(spacing: 6) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 12))
                Text(store.language == .traditionalChinese ? "點擊卡片或按 Space 鍵翻轉查看釋義" : "Click card or press Space to reveal answer")
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(LexiLensTheme.muted)
            .padding(.bottom, 6)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1.5)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 4)
    }

    // MARK: - Card Back
    private func cardBack(for entry: LookupEntry) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header in back
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.query)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(LexiLensTheme.ink)
                        if !entry.phonetic.isEmpty {
                            Text("\(entry.phonetic) · \(entry.partOfSpeech)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(LexiLensTheme.muted)
                        }
                    }

                    Spacer()

                    Button {
                        store.playPronunciation(for: entry.query)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LexiLensTheme.teal)
                            .padding(8)
                            .background(LexiLensTheme.tealSoft)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                Divider()

                // Primary Translation
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.language == .traditionalChinese ? "中文釋義" : "Translation")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(LexiLensTheme.teal)
                        .textCase(.uppercase)

                    Text(entry.translation)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)
                }

                // Definition
                if !entry.definition.isEmpty && entry.definition != entry.translation {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.language == .traditionalChinese ? "詳細定義" : "Definition")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(LexiLensTheme.muted)
                            .textCase(.uppercase)

                        Text(entry.definition)
                            .font(.system(size: 13))
                            .lineSpacing(3)
                            .foregroundStyle(LexiLensTheme.ink)
                    }
                }

                // Examples
                if !entry.examples.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.language == .traditionalChinese ? "例句對照" : "Examples")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(LexiLensTheme.muted)
                            .textCase(.uppercase)

                        ForEach(entry.examples.prefix(2)) { ex in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("• \(ex.english)")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(LexiLensTheme.ink)
                                if !ex.chinese.isEmpty {
                                    Text("  \(ex.chinese)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(LexiLensTheme.muted)
                                }
                            }
                        }
                    }
                }

                // Source Label
                if !entry.sourceLabel.isEmpty {
                    HStack {
                        Spacer()
                        Text(entry.sourceLabel)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(LexiLensTheme.muted)
                    }
                }
            }
            .padding(28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(LexiLensTheme.teal.opacity(0.4), lineWidth: 1.5)
        )
        .shadow(color: LexiLensTheme.teal.opacity(0.12), radius: 14, x: 0, y: 4)
    }

    // MARK: - Front Actions
    private func frontActions(for entry: LookupEntry) -> some View {
        HStack(spacing: 12) {
            Button {
                goToPreviousCard()
            } label: {
                Label(store.language == .traditionalChinese ? "上一張 (←)" : "Prev (←)", systemImage: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .disabled(currentIndex == 0)

            Button {
                flipCard()
            } label: {
                Label(store.language == .traditionalChinese ? "翻轉查看答案 (Space)" : "Reveal Answer (Space)", systemImage: "arrow.2.circlepath")
                    .font(.system(size: 14, weight: .bold))
                    .frame(minWidth: 190)
            }
            .buttonStyle(.borderedProminent)
            .tint(LexiLensTheme.teal)

            Button {
                goToNextCard()
            } label: {
                Label(store.language == .traditionalChinese ? "下一張 (→)" : "Next (→)", systemImage: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .disabled(currentIndex >= entries.count - 1)
        }
    }

    // MARK: - SM-2 Rating Buttons (Back)
    private func ratingButtons(for entry: LookupEntry) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                // 1: Again (Quality 1)
                RatingButton(
                    key: "1",
                    label: store.language == .traditionalChinese ? "忘記重來" : "Again",
                    sublabel: store.language == .traditionalChinese ? "明天複習" : "< 1d",
                    color: Color.red
                ) {
                    rateCurrentCard(quality: 1)
                }

                // 2: Hard (Quality 3)
                RatingButton(
                    key: "2",
                    label: store.language == .traditionalChinese ? "困難" : "Hard",
                    sublabel: store.language == .traditionalChinese ? "勉強記得" : "1~2d",
                    color: LexiLensTheme.amber
                ) {
                    rateCurrentCard(quality: 3)
                }

                // 3: Good (Quality 4)
                RatingButton(
                    key: "3",
                    label: store.language == .traditionalChinese ? "良好" : "Good",
                    sublabel: store.language == .traditionalChinese ? "順利回想" : "3~6d",
                    color: LexiLensTheme.teal
                ) {
                    rateCurrentCard(quality: 4)
                }

                // 4: Easy (Quality 5)
                RatingButton(
                    key: "4",
                    label: store.language == .traditionalChinese ? "容易" : "Easy",
                    sublabel: store.language == .traditionalChinese ? "完全掌握" : "7d+",
                    color: Color.blue
                ) {
                    rateCurrentCard(quality: 5)
                }
            }

            Text(store.language == .traditionalChinese ? "鍵盤按 1 ~ 4 鍵即可快速評分並進入下一張" : "Press 1 ~ 4 on keyboard to rate & next")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(LexiLensTheme.muted)
        }
    }

    // MARK: - Completion View
    private var completionView: some View {
        VStack(spacing: 24) {
            Spacer()

            ZStack {
                Circle()
                    .fill(LexiLensTheme.tealSoft)
                    .frame(width: 96, height: 96)

                Image(systemName: "trophy.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(LexiLensTheme.teal)
            }

            VStack(spacing: 8) {
                Text(store.language == .traditionalChinese ? "🎉 恭喜！本次複習已完成" : "🎉 Great Job! Review Completed")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(LexiLensTheme.ink)

                Text(store.language == .traditionalChinese ? "您已完成今日待複習的所有單字卡，記憶曲線已更新！" : "You have completed all review flashcards for today!")
                    .font(.system(size: 14))
                    .foregroundStyle(LexiLensTheme.muted)
            }

            // Stats breakdown
            HStack(spacing: 24) {
                ReviewStatBadge(
                    title: store.language == .traditionalChinese ? "複習單字" : "Reviewed",
                    value: "\(entries.count)",
                    color: LexiLensTheme.teal
                )
                ReviewStatBadge(
                    title: store.language == .traditionalChinese ? "完全掌握" : "Easy/Good",
                    value: "\(ratingHistory.values.filter { $0 >= 4 }.count)",
                    color: Color.green
                )
                ReviewStatBadge(
                    title: store.language == .traditionalChinese ? "需再加強" : "Need Practice",
                    value: "\(ratingHistory.values.filter { $0 < 4 }.count)",
                    color: LexiLensTheme.amber
                )
            }
            .padding(.vertical, 8)

            Spacer()

            HStack(spacing: 16) {
                Button {
                    currentIndex = 0
                    isFlipped = false
                    isCompleted = false
                    ratingHistory.removeAll()
                } label: {
                    Label(store.language == .traditionalChinese ? "再複習一次" : "Review Again", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)

                Button {
                    onClose()
                } label: {
                    Label(store.language == .traditionalChinese ? "完成並返回生字庫" : "Finish & Return", systemImage: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(LexiLensTheme.teal)
            }
            .padding(.bottom, 24)
        }
        .padding(32)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "rectangle.stack")
                .font(.system(size: 40))
                .foregroundStyle(LexiLensTheme.muted)
            Text(store.language == .traditionalChinese ? "沒有需要複習的單字" : "No words due for review")
                .font(.system(size: 16, weight: .semibold))
            Button(store.language == .traditionalChinese ? "關閉" : "Close", action: onClose)
                .buttonStyle(.bordered)
        }
    }

    // MARK: - Logic & Actions
    private func flipCard() {
        isFlipped.toggle()
    }

    private func goToPreviousCard() {
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        isFlipped = false
        if autoPronounce, let entry = currentEntry {
            store.playPronunciation(for: entry.query)
        }
    }

    private func goToNextCard() {
        if currentIndex >= entries.count - 1 {
            isCompleted = true
        } else {
            currentIndex += 1
            isFlipped = false
            if autoPronounce, let entry = currentEntry {
                store.playPronunciation(for: entry.query)
            }
        }
    }

    private func rateCurrentCard(quality: Int) {
        guard let entry = currentEntry else { return }
        store.recordSM2Review(for: entry.id, quality: quality)
        ratingHistory[entry.id] = quality

        goToNextCard()
    }

    private func clozePrompt(for entry: LookupEntry) -> String {
        let q = entry.query
        if q.count <= 2 {
            return String(repeating: "_ ", count: q.count).trimmingCharacters(in: .whitespaces)
        }
        let first = String(q.prefix(1))
        let underscores = String(repeating: "_ ", count: q.count - 1)
        return "\(first) \(underscores)".trimmingCharacters(in: .whitespaces)
    }

    private func highlightQueryInExample(_ text: String, query: String) -> String {
        if isClozeMode {
            let pattern = "(?i)\\b" + NSRegularExpression.escapedPattern(for: query) + "\\b"
            if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
                let range = NSRange(text.startIndex..<text.endIndex, in: text)
                return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "[ ______ ]")
            }
        }
        return text
    }

    // MARK: - Keyboard Handling
    private func setupKeyboardMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Handle Escape
            if event.keyCode == 53 { // ESC
                onClose()
                return nil
            }

            // If completed, let default handling proceed
            if isCompleted { return event }

            // Handle Space (keyCode 49)
            if event.keyCode == 49 {
                flipCard()
                return nil
            }

            // Handle 'P' or 'p' for Pronounce (keyCode 35)
            if event.charactersIgnoringModifiers?.lowercased() == "p" {
                if let entry = currentEntry {
                    store.playPronunciation(for: entry.query)
                }
                return nil
            }

            // Handle Left Arrow (123) / Right Arrow (124)
            if event.keyCode == 123 { // Left Arrow
                goToPreviousCard()
                return nil
            }
            if event.keyCode == 124 { // Right Arrow
                goToNextCard()
                return nil
            }

            // If flipped, handle 1, 2, 3, 4 for rating
            if isFlipped {
                switch event.charactersIgnoringModifiers {
                case "1":
                    rateCurrentCard(quality: 1)
                    return nil
                case "2":
                    rateCurrentCard(quality: 3)
                    return nil
                case "3":
                    rateCurrentCard(quality: 4)
                    return nil
                case "4":
                    rateCurrentCard(quality: 5)
                    return nil
                default:
                    break
                }
            }

            return event
        }
    }

    private func removeKeyboardMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }
}

// MARK: - Subcomponents
private struct RatingButton: View {
    let key: String
    let label: String
    let sublabel: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    Text(key)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(color.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text(label)
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(color)

                Text(sublabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(LexiLensTheme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(LexiLensTheme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ReviewStatBadge: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(LexiLensTheme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}
