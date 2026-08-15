import SwiftUI

struct InspectorView: View {
    @Binding var selectedTab: String
    @ObservedObject var store: LexiLensStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SegmentedControl(selectedTab: $selectedTab, language: store.language)

                if selectedTab == "Session" {
                    CurrentLookupPanel(entry: store.selectedLookup, store: store)
                    InspectorLookupDeck(
                        title: L10n.text(.recentLookups, store.language),
                        entries: store.historyEntries,
                        store: store
                    )
                    InspectorDeck(title: L10n.text(.sourcesTitle, store.language), items: SampleData.sources)
                } else {
                    InspectorLookupDeck(
                        title: L10n.text(.savedDeck, store.language),
                        entries: store.savedEntries,
                        store: store,
                        emptyTitle: L10n.text(.noSavedWords, store.language),
                        emptySubtitle: L10n.text(.saveLookupHint, store.language)
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 18)
        }
        .frame(width: 258)
        .background(LexiLensTheme.sidebar)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(LexiLensTheme.line)
                .frame(width: 1)
        }
    }
}

struct CurrentLookupPanel: View {
    let entry: LookupEntry
    @ObservedObject var store: LexiLensStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.text(.currentLookup, store.language))
                .font(.system(size: 13, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(LexiLensTheme.muted)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(entry.query)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)
                        .lineLimit(2)
                    Spacer()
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
                }
                Text(entry.translation)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LexiLensTheme.ink)
                Text(entry.phonetic)
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                Text(entry.sourceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .lexCard()
        }
        .textSelection(.enabled)
    }
}

struct SegmentedControl: View {
    @Binding var selectedTab: String
    let language: AppLanguage
    private let tabs = ["Session", "Deck"]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(tabs, id: \.self) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    Text(tab == "Session" ? L10n.text(.sessionTab, language) : L10n.text(.deckTab, language))
                        .font(.system(size: 12))
                        .foregroundStyle(selectedTab == tab ? LexiLensTheme.ink : LexiLensTheme.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(selectedTab == tab ? LexiLensTheme.panel : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .shadow(color: selectedTab == tab ? .black.opacity(0.08) : .clear, radius: 2, y: 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(LexiLensTheme.panelSoft)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct InspectorDeck: View {
    let title: String
    let items: [DeckItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(LexiLensTheme.muted)

            ForEach(items) { item in
                DeckItemView(item: item)
            }
        }
    }
}

struct InspectorLookupDeck: View {
    let title: String
    let entries: [LookupEntry]
    @ObservedObject var store: LexiLensStore
    var emptyTitle = "No items"
    var emptySubtitle = "Nothing to show yet."

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(LexiLensTheme.muted)

            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text(emptyTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.ink)
                    Text(emptySubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(LexiLensTheme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .lexCard()
            } else {
                ForEach(entries) { entry in
                    DeckItemView(
                        item: DeckItem(title: entry.query, subtitle: entry.translation)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(store.selectedLookupID == entry.id ? LexiLensTheme.teal : Color.clear, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        store.selectLookup(entry.id, recordHistory: true)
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

struct DeckItemView: View {
    let item: DeckItem

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(item.title)
                .font(.system(size: 13, weight: .semibold))
            Text(item.subtitle)
                .font(.system(size: 12))
                .lineSpacing(3)
                .foregroundStyle(LexiLensTheme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .lexCard()
    }
}
