import SwiftUI
import AppKit

enum LexiLensTheme {
    static let window = dynamicColor(
        light: NSColor(calibratedRed: 0.984, green: 0.984, blue: 0.98, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.12, green: 0.125, blue: 0.12, alpha: 1.0)
    )

    static let sidebar = dynamicColor(
        light: NSColor(calibratedRed: 0.969, green: 0.973, blue: 0.969, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.095, green: 0.10, blue: 0.095, alpha: 1.0)
    )

    static let panel = dynamicColor(
        light: NSColor.white,
        dark: NSColor(calibratedRed: 0.17, green: 0.175, blue: 0.17, alpha: 1.0)
    )

    static let panelSoft = dynamicColor(
        light: NSColor(calibratedRed: 0.957, green: 0.965, blue: 0.961, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.22, green: 0.225, blue: 0.22, alpha: 1.0)
    )

    static let ink = dynamicColor(
        light: NSColor(calibratedRed: 0.09, green: 0.125, blue: 0.114, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.95, green: 0.96, blue: 0.95, alpha: 1.0)
    )

    static let muted = dynamicColor(
        light: NSColor(calibratedRed: 0.408, green: 0.451, blue: 0.435, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.68, green: 0.72, blue: 0.70, alpha: 1.0)
    )

    static let line = dynamicColor(
        light: NSColor(calibratedRed: 0.851, green: 0.875, blue: 0.863, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.28, green: 0.30, blue: 0.29, alpha: 1.0)
    )

    static let teal = dynamicColor(
        light: NSColor(calibratedRed: 0.043, green: 0.478, blue: 0.459, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.22, green: 0.78, blue: 0.74, alpha: 1.0)
    )

    static let tealSoft = dynamicColor(
        light: NSColor(calibratedRed: 0.89, green: 0.953, blue: 0.945, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.10, green: 0.26, blue: 0.24, alpha: 1.0)
    )

    static let amber = dynamicColor(
        light: NSColor(calibratedRed: 0.769, green: 0.482, blue: 0.114, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.96, green: 0.72, blue: 0.32, alpha: 1.0)
    )

    static let amberSoft = dynamicColor(
        light: NSColor(calibratedRed: 1.0, green: 0.949, blue: 0.867, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.25, green: 0.19, blue: 0.10, alpha: 1.0)
    )

    private static func dynamicColor(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            let match = appearance.bestMatch(from: [.aqua, .darkAqua])
            return match == .darkAqua ? dark : light
        }))
    }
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
