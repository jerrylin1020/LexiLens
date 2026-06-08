import Foundation

/// Which local AI CLI to use for context explanation.
enum CLIProviderKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case claudeCode
    case codex
    case gemini

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .codex: "Codex CLI"
        case .gemini: "Gemini CLI"
        }
    }

    /// Binary name searched on PATH and in common install locations.
    var binaryName: String {
        switch self {
        case .claudeCode: "claude"
        case .codex: "codex"
        case .gemini: "gemini"
        }
    }
}

/// Builds the one-shot command for a CLI and parses its stdout.
/// Pure logic — no process execution lives here.
protocol CLIProvider: Sendable {
    var kind: CLIProviderKind { get }
    /// Arguments passed after the executable path. The prompt is passed as a
    /// single argv element (never concatenated into a shell string), so
    /// webpage-supplied text cannot break out into shell commands.
    func arguments(prompt: String) -> [String]
    /// Extracts the answer text from raw stdout.
    func parseOutput(_ stdout: String) -> String
}

/// Strips ANSI escape codes and trims blank lines/whitespace from CLI stdout.
enum CLIOutputCleaner {
    static func clean(_ raw: String) -> String {
        let withoutANSI = raw.replacingOccurrences(
            of: "\u{1B}\\[[0-9;]*[A-Za-z]",
            with: "",
            options: .regularExpression
        )
        return withoutANSI.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
