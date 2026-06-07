import SwiftUI

struct BrowserPreviewView: View {
    let language: AppLanguage

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                MockWindowLights()
                    .frame(width: 80, alignment: .leading)
                Text("https://example.com/long-term-investing")
                    .font(.system(size: 12))
                    .foregroundStyle(LexiLensTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 28)
                    .padding(.horizontal, 12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(LexiLensTheme.line)
                    )
                Spacer().frame(width: 42)
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Color(red: 0.973, green: 0.976, blue: 0.973))
            .overlay(alignment: .bottom) {
                Rectangle().fill(LexiLensTheme.line).frame(height: 1)
            }

            ZStack(alignment: .topTrailing) {
                ArticleView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

                TranslationPopover(language: language)
                    .padding(.top, 128)
                    .padding(.trailing, 26)
            }
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.12))
        )
        .shadow(color: Color(red: 0.094, green: 0.141, blue: 0.133).opacity(0.18), radius: 35, y: 24)
    }
}

private struct ArticleView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("The quiet advantage of long-term investing")
                .font(.system(size: 30, weight: .bold))
                .lineSpacing(2)
                .padding(.bottom, 1)

            Text("Investors often underestimate how much patience changes the outcome. A modest return can become powerful when it is allowed to build over many years.")

            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("The key force is ")
                Text("compound interest")
                    .foregroundStyle(Color(red: 0.082, green: 0.239, blue: 0.227))
                    .padding(.horizontal, 3)
                    .background(Color(red: 0.8, green: 0.933, blue: 0.918))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                Text(", where each period's gains become part of the base that earns the next round of returns.")
            }

            Text("This effect is easy to miss in the first few years, but it becomes more visible as time passes and reinvested gains begin to carry more of the work.")
        }
        .font(.system(size: 17))
        .lineSpacing(7)
        .foregroundStyle(Color(red: 0.18, green: 0.22, blue: 0.208))
        .padding(.top, 42)
        .padding(.leading, 52)
        .padding(.trailing, 44)
        .frame(maxWidth: 620, alignment: .leading)
    }
}

private struct TranslationPopover: View {
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 12) {
                Text("compound interest")
                    .font(.system(size: 19, weight: .bold))
                    .lineLimit(2)
                Spacer()
                Text(L10n.text(.aiContext, language))
                    .font(.system(size: 11))
                    .foregroundStyle(LexiLensTheme.teal)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(LexiLensTheme.tealSoft)
                    .clipShape(Capsule())
            }

            Text("複利；利滾利")
                .font(.system(size: 17, weight: .bold))

            Text("在這段文章裡，它指投資收益重新投入後，下一期會以更大的本金繼續產生報酬。")
                .font(.system(size: 13))
                .lineSpacing(4)
                .foregroundStyle(Color(red: 0.239, green: 0.286, blue: 0.271))

            HStack(spacing: 8) {
                PopoverButton(title: language == .english ? "Save" : "儲存", isPrimary: true)
                PopoverButton(title: language == .english ? "Speak" : "發音")
                PopoverButton(title: language == .english ? "Open" : "開啟")
            }
            .padding(.top, 3)
        }
        .padding(14)
        .frame(width: 310)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(red: 0.043, green: 0.478, blue: 0.459).opacity(0.22))
        )
        .shadow(color: Color(red: 0.094, green: 0.141, blue: 0.133).opacity(0.22), radius: 24, y: 18)
    }
}

private struct PopoverButton: View {
    let title: String
    var isPrimary = false

    var body: some View {
        Button {} label: {
            Text(title)
                .font(.system(size: 12, weight: isPrimary ? .semibold : .regular))
                .frame(height: 30)
                .padding(.horizontal, 10)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isPrimary ? .white : LexiLensTheme.ink)
        .background(isPrimary ? LexiLensTheme.teal : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isPrimary ? LexiLensTheme.teal : LexiLensTheme.line)
        )
    }
}
