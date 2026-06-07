import SwiftUI

enum LexiLensTheme {
    static let window = Color(red: 0.984, green: 0.984, blue: 0.98)
    static let sidebar = Color(red: 0.969, green: 0.973, blue: 0.969)
    static let panel = Color.white
    static let panelSoft = Color(red: 0.957, green: 0.965, blue: 0.961)
    static let ink = Color(red: 0.09, green: 0.125, blue: 0.114)
    static let muted = Color(red: 0.408, green: 0.451, blue: 0.435)
    static let line = Color(red: 0.851, green: 0.875, blue: 0.863)
    static let teal = Color(red: 0.043, green: 0.478, blue: 0.459)
    static let tealSoft = Color(red: 0.89, green: 0.953, blue: 0.945)
    static let amber = Color(red: 0.769, green: 0.482, blue: 0.114)
    static let amberSoft = Color(red: 1.0, green: 0.949, blue: 0.867)
}

extension View {
    func lexCard() -> some View {
        self
            .background(LexiLensTheme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(LexiLensTheme.line, lineWidth: 1)
            )
    }
}
