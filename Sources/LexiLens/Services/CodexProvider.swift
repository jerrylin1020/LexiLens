import Foundation

struct CodexProvider: CLIProvider {
    let kind: CLIProviderKind = .codex

    func arguments(prompt: String) -> [String] {
        // --skip-git-repo-check: we run in a temp dir, which Codex otherwise
        // refuses as untrusted. --json: emit JSONL events so we can extract just
        // the agent's final message instead of scraping the noisy banner output.
        ["exec", "--skip-git-repo-check", "--json", prompt]
    }

    func parseOutput(_ stdout: String) -> String {
        // Find the last `agent_message` item in the JSONL event stream.
        var answer: String?
        for line in stdout.split(separator: "\n", omittingEmptySubsequences: true) {
            guard
                let data = line.data(using: .utf8),
                let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                let item = object["item"] as? [String: Any],
                item["type"] as? String == "agent_message",
                let text = item["text"] as? String
            else { continue }
            answer = text
        }
        return CLIOutputCleaner.clean(answer ?? "")
    }
}
