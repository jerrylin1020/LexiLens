import Foundation

struct AntigravityProvider: CLIProvider {
    let kind: CLIProviderKind = .antigravity

    func arguments(prompt: String) -> [String] {
        ["-p", prompt, "--output-format", "text", "--disable-slash-commands", "--effort", "low"]
    }

    func parseOutput(_ stdout: String) -> String {
        CLIOutputCleaner.clean(stdout)
    }
}
