import Foundation

struct CLIDetector {
    private let searchDirectories: [String]
    private let fileExists: (String) -> Bool

    /// Common locations a CLI may be installed, beyond the inherited PATH.
    static let defaultSearchDirectories: [String] = {
        let home = NSHomeDirectory()
        var dirs = [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "\(home)/.npm-global/bin",
            "\(home)/.bun/bin"
        ]
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            dirs.append(contentsOf: path.split(separator: ":").map(String.init))
        }
        return dirs
    }()

    init(
        searchDirectories: [String] = CLIDetector.defaultSearchDirectories,
        fileExists: @escaping (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) {
        self.searchDirectories = searchDirectories
        self.fileExists = fileExists
    }

    /// Returns the absolute path to the CLI binary, or nil if not found.
    func locate(_ kind: CLIProviderKind) -> String? {
        let binaryNames: [String]
        switch kind {
        case .antigravity:
            binaryNames = ["agy", "antigravity"]
        case .claudeCode:
            binaryNames = ["claude"]
        case .codex:
            binaryNames = ["codex"]
        }

        for dir in searchDirectories {
            for name in binaryNames {
                let candidate = "\(dir)/\(name)"
                if fileExists(candidate) {
                    return candidate
                }
            }
        }
        return nil
    }

    func availableKinds() -> [CLIProviderKind] {
        CLIProviderKind.allCases.filter { locate($0) != nil }
    }
}
