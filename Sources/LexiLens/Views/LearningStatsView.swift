import SwiftUI

struct LearningStatsView: View {
    @ObservedObject var store: LexiLensStore
    @State private var isFlashcardModalPresented = false

    private var reviewEntries: [LookupEntry] {
        let due = store.savedEntries.filter { store.isDueForReview(for: $0.id) }
        if !due.isEmpty {
            return due.sorted {
                let meta0 = store.savedMetadata(for: $0.id)
                let meta1 = store.savedMetadata(for: $1.id)
                if meta0.nextReviewDate == meta1.nextReviewDate {
                    return meta0.savedAt < meta1.savedAt
                }
                return meta0.nextReviewDate < meta1.nextReviewDate
            }
        } else {
            return store.savedEntries
        }
    }

    private var reviewButtonTitle: String {
        if dueCount > 0 {
            return store.language == .traditionalChinese ? "🗂️ 翻卡複習 (\(dueCount))" : "🗂️ Review Due (\(dueCount))"
        } else {
            return store.language == .traditionalChinese ? "🗂️ 翻卡複習" : "🗂️ Flashcard Review"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.language == .traditionalChinese ? "學習統計與進度" : "Learning Stats & Progress")
                            .font(.system(size: 22, weight: .bold))
                        Text(store.language == .traditionalChinese ? "追蹤每日查詞、單字掌握度與記憶曲線。" : "Track your daily lookups, vocabulary mastery, and memory curve.")
                            .font(.system(size: 13))
                            .foregroundStyle(LexiLensTheme.muted)
                    }
                    Spacer()
                    Button {
                        isFlashcardModalPresented = true
                    } label: {
                        Label(
                            reviewButtonTitle,
                            systemImage: "rectangle.stack.badge.play.fill"
                        )
                        .font(.system(size: 13, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(LexiLensTheme.teal)
                    .disabled(store.savedEntries.isEmpty)
                    .help(store.savedEntries.isEmpty ? (store.language == .traditionalChinese ? "尚無收藏單字，請先於查詢中加入生字庫" : "No saved words in deck yet") : "")
                }

                // 4 Summary Metrics
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(
                        title: store.language == .traditionalChinese ? "已收錄單字" : "Saved Words",
                        value: "\(store.savedEntries.count)",
                        subtitle: store.language == .traditionalChinese ? "目前字卡庫" : "Total in deck",
                        icon: "star.fill",
                        color: LexiLensTheme.teal,
                        action: store.savedEntries.isEmpty ? nil : { isFlashcardModalPresented = true }
                    )
                    StatCard(
                        title: store.language == .traditionalChinese ? "已熟悉詞彙" : "Mastered",
                        value: "\(familiarCount)",
                        subtitle: "\(masteryPercentage)% " + (store.language == .traditionalChinese ? "掌握率" : "mastery"),
                        icon: "checkmark.seal.fill",
                        color: Color.green
                    )
                    StatCard(
                        title: store.language == .traditionalChinese ? "今日待複習" : "Due Today",
                        value: "\(dueCount)",
                        subtitle: store.language == .traditionalChinese ? "SM-2 週期到期" : "SM-2 interval due",
                        icon: "clock.badge.exclamationmark",
                        color: dueCount > 0 ? LexiLensTheme.amber : LexiLensTheme.muted,
                        action: store.savedEntries.isEmpty ? nil : { isFlashcardModalPresented = true }
                    )
                    StatCard(
                        title: store.language == .traditionalChinese ? "今日查詞量" : "Today's Lookups",
                        value: "\(todayLookups)",
                        subtitle: store.language == .traditionalChinese ? "日常閱讀積累" : "Daily lookups",
                        icon: "magnifyingglass",
                        color: Color.blue
                    )
                }

                // Contribution Heatmap (16 weeks / ~112 days)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(store.language == .traditionalChinese ? "學習打卡熱力圖 (最近 16 週)" : "Activity Heatmap (Past 16 Weeks)", systemImage: "flame.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(LexiLensTheme.teal)
                        Spacer()
                        Text(store.language == .traditionalChinese ? "顏色越深代表當日學習越活躍" : "Darker cells represent more daily activity")
                            .font(.system(size: 11))
                            .foregroundStyle(LexiLensTheme.muted)
                    }

                    HeatmapGrid(dailyStats: store.dailyStats, language: store.language)
                }
                .padding(16)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(LexiLensTheme.line, lineWidth: 1)
                )

                // Mastery Breakdown Card
                VStack(alignment: .leading, spacing: 14) {
                    Text(store.language == .traditionalChinese ? "單字熟練度分佈" : "Vocabulary Mastery Breakdown")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)

                    VStack(spacing: 10) {
                        MasteryBar(
                            title: store.language == .traditionalChinese ? "🟢 已熟悉 (Familiar)" : "🟢 Familiar",
                            count: familiarCount,
                            total: max(1, store.savedEntries.count),
                            color: LexiLensTheme.teal
                        )
                        MasteryBar(
                            title: store.language == .traditionalChinese ? "🟡 複習中 (Reviewing)" : "🟡 Reviewing",
                            count: reviewCount,
                            total: max(1, store.savedEntries.count),
                            color: LexiLensTheme.amber
                        )
                        MasteryBar(
                            title: store.language == .traditionalChinese ? "⚪️ 新加入 (New)" : "⚪️ New",
                            count: newCount,
                            total: max(1, store.savedEntries.count),
                            color: LexiLensTheme.muted
                        )
                    }
                }
                .padding(16)
                .background(LexiLensTheme.panel)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(LexiLensTheme.line, lineWidth: 1)
                )
            }
            .padding(24)
        }
        .background(LexiLensTheme.window)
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

    private var familiarCount: Int {
        store.savedEntries.filter { store.savedMetadata(for: $0.id).reviewState == .familiar }.count
    }

    private var reviewCount: Int {
        store.savedEntries.filter { store.savedMetadata(for: $0.id).reviewState == .review }.count
    }

    private var newCount: Int {
        store.savedEntries.filter { store.savedMetadata(for: $0.id).reviewState == .new }.count
    }

    private var dueCount: Int {
        store.savedEntries.filter { store.isDueForReview(for: $0.id) }.count
    }

    private var masteryPercentage: Int {
        guard !store.savedEntries.isEmpty else { return 0 }
        return Int(Double(familiarCount) / Double(store.savedEntries.count) * 100)
    }

    private var todayLookups: Int {
        store.dailyStats[DailyLearningRecord.todayKey()]?.lookupCount ?? 0
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) {
                    cardContent
                }
                .buttonStyle(.plain)
            } else {
                cardContent
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.muted)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(color)
            }
            Text(value)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(LexiLensTheme.ink)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(LexiLensTheme.muted)
        }
        .padding(14)
        .background(LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(LexiLensTheme.line, lineWidth: 1)
        )
    }
}

private struct HeatmapGrid: View {
    let dailyStats: [String: DailyLearningRecord]
    let language: AppLanguage

    private let weeks = 16
    private let daysPerWeek = 7

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        HStack(spacing: 3) {
            ForEach(0..<weeks, id: \.self) { week in
                VStack(spacing: 3) {
                    ForEach(0..<daysPerWeek, id: \.self) { dayOfWeek in
                        let offset = (weeks - 1 - week) * 7 + (6 - dayOfWeek)
                        if let date = calendar.date(byAdding: .day, value: -offset, to: today) {
                            let key = formatDate(date)
                            let record = dailyStats[key]
                            let score = (record?.lookupCount ?? 0) + (record?.wordsSaved ?? 0) * 2 + (record?.reviewsCompleted ?? 0) * 2
                            HeatmapCell(score: score, date: date, record: record, language: language)
                        }
                    }
                }
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

private struct HeatmapCell: View {
    let score: Int
    let date: Date
    let record: DailyLearningRecord?
    let language: AppLanguage

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(cellColor)
            .frame(width: 12, height: 12)
            .help(tooltipText)
    }

    private var cellColor: Color {
        if score == 0 {
            return LexiLensTheme.panelSoft
        } else if score < 3 {
            return LexiLensTheme.teal.opacity(0.3)
        } else if score < 6 {
            return LexiLensTheme.teal.opacity(0.55)
        } else if score < 10 {
            return LexiLensTheme.teal.opacity(0.8)
        } else {
            return LexiLensTheme.teal
        }
    }

    private var tooltipText: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        let dateStr = formatter.string(from: date)
        let lCount = record?.lookupCount ?? 0
        let sCount = record?.wordsSaved ?? 0
        let rCount = record?.reviewsCompleted ?? 0

        if language == .traditionalChinese {
            return "\(dateStr): 查詢 \(lCount) 次, 儲存 \(sCount) 個單字, 複習 \(rCount) 次"
        } else {
            return "\(dateStr): \(lCount) lookups, \(sCount) saved, \(rCount) reviews"
        }
    }
}

private struct MasteryBar: View {
    let title: String
    let count: Int
    let total: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.ink)
                Spacer()
                Text("\(count) (\(Int(Double(count) / Double(total) * 100))%)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(color)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(LexiLensTheme.panelSoft)
                        .frame(height: 8)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color)
                        .frame(width: max(4, geo.size.width * CGFloat(Double(count) / Double(total))), height: 8)
                }
            }
            .frame(height: 8)
        }
    }
}
