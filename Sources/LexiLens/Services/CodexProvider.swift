import Foundation

struct CodexProvider: CLIProvider {
    let kind: CLIProviderKind = .codex

    func arguments(prompt: String) -> [String] {
        ["exec", prompt]
    }

    func parseOutput(_ stdout: String) -> String {
        CLIOutputCleaner.clean(stdout)
    }
}
