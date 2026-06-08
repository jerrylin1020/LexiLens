import Foundation

struct ClaudeCodeProvider: CLIProvider {
    let kind: CLIProviderKind = .claudeCode

    func arguments(prompt: String) -> [String] {
        ["-p", prompt, "--output-format", "text"]
    }

    func parseOutput(_ stdout: String) -> String {
        CLIOutputCleaner.clean(stdout)
    }
}
