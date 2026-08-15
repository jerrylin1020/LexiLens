import Foundation

/// Which local AI CLI to use for context explanation.
enum CLIProviderKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case antigravity
    case claudeCode
    case codex

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .antigravity: "Antigravity (AGY)"
        case .claudeCode: "Claude Code"
        case .codex: "Codex CLI"
        }
    }

    /// Binary name searched on PATH and in common install locations.
    var binaryName: String {
        switch self {
        case .antigravity: "agy"
        case .claudeCode: "claude"
        case .codex: "codex"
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
