import SwiftUI

struct ContentView: View {
    @SceneStorage("selectedNavigation") private var selectedNavigation = NavigationItem.quickLookup.rawValue
    @State private var inspectorTab = "Session"
    @ObservedObject var store: LexiLensStore

    private var selected: NavigationItem {
        NavigationItem(rawValue: selectedNavigation) ?? .quickLookup
    }

    var body: some View {
        VStack(spacing: 0) {
            TitleBarView(store: store)
                .zIndex(2)

            HStack(spacing: 0) {
                SidebarView(selectedNavigation: $selectedNavigation, language: store.language)

                DetailView(
                    selection: selected,
                    store: store
                )

                InspectorView(
                    selectedTab: $inspectorTab,
                    store: store
                )
            }
            .zIndex(1)
        }
        .overlay(alignment: .top) {
            if !store.lookupSuggestions.isEmpty {
                LookupSuggestionsPanel(store: store)
                    .frame(width: 444)
                    .frame(maxHeight: 272)
                    .padding(.top, 112)
                    .zIndex(10)
            }
        }
        .background(LexiLensTheme.window)
        .foregroundStyle(LexiLensTheme.ink)
        .preferredColorScheme(store.themeMode.colorScheme)
        .onReceive(NotificationCenter.default.publisher(for: .lexiLensShouldShowQuickLookup)) { _ in
            selectedNavigation = NavigationItem.quickLookup.rawValue
        }
        .onReceive(NotificationCenter.default.publisher(for: .lexiLensShouldShowSettings)) { _ in
            selectedNavigation = NavigationItem.settings.rawValue
        }
    }
}
