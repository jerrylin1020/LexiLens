import Foundation

struct GeminiProvider: CLIProvider {
    let kind: CLIProviderKind = .gemini

    func arguments(prompt: String) -> [String] {
        ["-p", prompt]
    }

    func parseOutput(_ stdout: String) -> String {
        CLIOutputCleaner.clean(stdout)
    }
}
