import SwiftUI

struct DetailView: View {
    let selection: NavigationItem
    @ObservedObject var store: LexiLensStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch selection {
                case .quickLookup:
                    QuickLookupContainerView(store: store)
                case .readingHistory:
                    LookupCollectionPageView(
                        title: L10n.text(.readingHistoryTitle, store.language),
                        subtitle: L10n.text(.readingHistorySubtitle, store.language),
                        entries: store.historyEntries,
                        store: store,
                        trailingAction: (L10n.text(.clearHistory, store.language), store.clearHistory)
                    )
                case .savedWords:
                    SavedWordsPageView(
                        title: L10n.text(.savedWordsTitle, store.language),
                        subtitle: L10n.text(.savedWordsSubtitle, store.language),
                        store: store
                    )
                case .learningStats:
                    LearningStatsView(store: store)
                case .sources:
                    SourcesPageView(store: store)
                case .settings:
                    StaticSettingsPageView(store: store)
                }
            }
            .textSelection(.enabled)
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LexiLensTheme.window)
    }
}

struct QuickLookupContainerView: View {
    @ObservedObject var store: LexiLensStore

    var body: some View {
        switch store.lookupPhase {
        case let .result(match):
            QuickLookupView(
                match: match,
                store: store,
                isSaved: store.savedLookupIDs.contains(match.entry.id),
                onToggleSaved: {
                    store.toggleSaved(match.entry.id)
                }
            )
        case let .loading(query):
            LookupStatusView(
                title: "\(L10n.text(.lookingUp, store.language)) \"\(query)\"",
                subtitle: L10n.text(.checkingSources, store.language),
                systemImage: "magnifyingglass",
                isLoading: true,
                store: store
            )
        case let .notFound(query):
            LookupStatusView(
                title: "\(L10n.text(.noResult, store.language)): \(query)",
                subtitle: L10n.text(.noResultSubtitle, store.language),
                systemImage: "questionmark.folder",
                isLoading: false,
                store: store
            )
        }
    }
}

struct QuickLookupView: View {
    let match: LookupMatch
    @ObservedObject var store: LexiLensStore
    let isSaved: Bool
    let onToggleSaved: () -> Void

    private var entry: LookupEntry {
        match.entry
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(entry.query)
                            .font(.system(size: 34, weight: .bold))
                            .lineLimit(2)
                        Button {
                            store.playPronunciation(for: entry.query)
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(LexiLensTheme.teal)
                        .background(LexiLensTheme.tealSoft)
                        .clipShape(Circle())
                        .help(L10n.text(.playPronunciation, store.language))
                    }
                    if match.showsMatchedQueryNotice {
                        Text(matchNotice)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LexiLensTheme.teal)
                            .lineLimit(2)
                    }
                    Text("\(entry.phonetic) · \(entry.partOfSpeech)")
                        .font(.system(size: 15))
                        .foregroundStyle(LexiLensTheme.muted)
                }

                Spacer()

                Button(action: onToggleSaved) {
                    Label(isSaved ? L10n.text(.saved, store.language) : L10n.text(.saveWord, store.language), systemImage: isSaved ? "star.fill" : "star")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(height: 30)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)
                .foregroundStyle(isSaved ? .white : LexiLensTheme.teal)
                .background(isSaved ? LexiLensTheme.teal : LexiLensTheme.tealSoft)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(isSaved ? LexiLensTheme.teal : Color(red: 0.725, green: 0.871, blue: 0.855))
                )
            }
            .padding(.bottom, 4)

            MockLookupSuggestions(store: store)
                .padding(.bottom, 2)

            DefinitionCard(title: L10n.text(.quickTranslation, store.language)) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(entry.translation)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(LexiLensTheme.ink)

                    StructuredDefinitionView(
                        definition: entry.definition,
                        query: entry.query,
                        onLookupWord: { word in
                            store.performLookup(word)
                        }
                    )

                    FlowLayout(spacing: 8) {
                        ForEach(entry.sourceBadges) { badge in
                            Text(badge.title)
                                .font(.system(size: 12))
                                .foregroundStyle(LexiLensTheme.muted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(LexiLensTheme.panelSoft)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(LexiLensTheme.line))
                        }
                    }
                    .padding(.top, 4)
                }
            }

            DefinitionCard(title: L10n.text(.meaningInArticle, store.language), accent: .context) {
                Text(entry.contextMeaning)
                    .font(.system(size: 15))
                    .lineSpacing(5)
                    .foregroundStyle(LexiLensTheme.ink)
            }

            DefinitionCard(title: L10n.text(.examples, store.language)) {
                VStack(spacing: 10) {
                    ForEach(entry.examples) { example in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(example.english)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(LexiLensTheme.ink)
                            Text(example.chinese)
                                .font(.system(size: 13))
                                .foregroundStyle(LexiLensTheme.muted)
                        }
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(LexiLensTheme.panelSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
        .textSelection(.enabled)
    }

    private var matchNotice: String {
        switch store.language {
        case .traditionalChinese:
            return "已改查 base form：\(match.matchedQuery)（原查詢：\(match.requestedQuery)）"
        case .english:
            return "Showing base form: \(match.matchedQuery) from \(match.requestedQuery)"
        }
    }
}

struct LookupStatusView: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let isLoading: Bool
    @ObservedObject var store: LexiLensStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DefinitionCard(title: L10n.text(.quickTranslation, store.language)) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(LexiLensTheme.tealSoft)
                                .frame(width: 42, height: 42)
                            if isLoading {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: systemImage)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(LexiLensTheme.teal)
                            }
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(title)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(LexiLensTheme.ink)
                            Text(subtitle)
                                .font(.system(size: 14))
                                .foregroundStyle(LexiLensTheme.muted)
                        }
                    }

                    Text(L10n.text(.trySampleLookup, store.language))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LexiLensTheme.muted)

                    MockLookupSuggestions(store: store)
                }
            }
        }
    }
}

enum DefinitionAccent {
    case normal
    case context
}

struct DefinitionCard<Content: View>: View {
    let title: String
    var accent: DefinitionAccent = .normal
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .textCase(.uppercase)
                .foregroundStyle(accent == .context ? LexiLensTheme.amber : LexiLensTheme.muted)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent == .context ? LexiLensTheme.amberSoft : LexiLensTheme.panel)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .leading) {
            if accent == .context {
                Rectangle()
                    .fill(LexiLensTheme.amber)
                    .frame(width: 3)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LexiLensTheme.line)
        )
    }
}
