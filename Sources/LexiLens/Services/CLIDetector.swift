import Foundation

struct CLIDetector {
    private let searchDirectories: [String]
    private let fileExists: (String) -> Bool

    /// Common locations a CLI may be installed, beyond the inherited PATH.
    static let defaultSearchDirectories: [String] = {
        let home = NSHomeDirectory()
        var dirs = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "\(home)/.local/bin",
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
        for dir in searchDirectories {
            let candidate = "\(dir)/\(kind.binaryName)"
            if fileExists(candidate) {
                return candidate
            }
        }
        return nil
    }

    func availableKinds() -> [CLIProviderKind] {
        CLIProviderKind.allCases.filter { locate($0) != nil }
    }
}
