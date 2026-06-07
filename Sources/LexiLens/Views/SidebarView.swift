import SwiftUI

struct SidebarView: View {
    @Binding var selectedNavigation: String
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("LexiLens")
                    .font(.system(size: 17, weight: .bold))
                    .padding(.horizontal, 4)

                VStack(spacing: 4) {
                    ForEach(NavigationItem.allCases) { item in
                        SidebarRow(
                            item: item,
                            isSelected: selectedNavigation == item.rawValue,
                            language: language
                        )
                        .onTapGesture {
                            selectedNavigation = item.rawValue
                        }
                    }
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.text(.browserHelperActive, language))
                    .font(.system(size: 13, weight: .semibold))
                Text(L10n.text(.browserHelperDescription, language))
                    .font(.system(size: 12))
                    .lineSpacing(3)
                    .foregroundStyle(LexiLensTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .lexCard()
        }
        .padding(16)
        .frame(width: 190)
        .background(LexiLensTheme.sidebar)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(LexiLensTheme.line)
                .frame(width: 1)
        }
    }
}

struct SidebarRow: View {
    let item: NavigationItem
    let isSelected: Bool
    let language: AppLanguage

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: item.systemImage)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 16)
            Text(L10n.nav(item, language))
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(isSelected ? LexiLensTheme.teal : Color(red: 0.247, green: 0.29, blue: 0.275))
        .frame(height: 34)
        .padding(.horizontal, 10)
        .background(isSelected ? LexiLensTheme.tealSoft : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
    }
}
