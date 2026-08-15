import Foundation

enum ContextExplanationResult: Equatable, Sendable {
    case explained(String)
    case timedOut
    case failed
    case unavailable        // no provider selected / not installed
}

enum CLIRunnerError: Error, Equatable {
    case timedOut
    case nonZeroExit(Int32)
    case launchFailed
}

/// Runs a CLI subprocess and returns its stdout. Injectable for testing.
protocol CLIProcessRunner: Sendable {
    func run(executablePath: String, arguments: [String], prompt: String, timeout: Duration) async throws -> String
}

actor ContextExplanationService {
    private let provider: CLIProvider
    private let runner: CLIProcessRunner
    private let executablePath: String?
    private let timeout: Duration
    private var cache: [String: String] = [:]

    init(
        provider: CLIProvider,
        runner: CLIProcessRunner,
        executablePath: String? = nil,
        timeout: Duration = .seconds(40)
    ) {
        self.provider = provider
        self.runner = runner
        self.executablePath = executablePath
        self.timeout = timeout
    }

    func explain(word: String, sentence: String) async -> ContextExplanationResult {
        let key = "\(word)\u{1F}\(sentence)"
        if let cached = cache[key] {
            return .explained(cached)
        }

        // executablePath nil only in tests where the runner ignores it.
        let path = executablePath ?? "/usr/bin/env"
        let prompt = Self.buildPrompt(word: word, sentence: sentence)
        let arguments = provider.arguments(prompt: prompt)

        do {
            let raw = try await runner.run(
                executablePath: path,
                arguments: arguments,
                prompt: prompt,
                timeout: timeout
            )
            let cleaned = provider.parseOutput(raw)
            guard !cleaned.isEmpty else { return .failed }
            cache[key] = cleaned
            return .explained(cleaned)
        } catch CLIRunnerError.timedOut {
            return .timedOut
        } catch {
            return .failed
        }
    }

    func translate(passage: String) async -> ContextExplanationResult {
        let trimmed = passage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failed }

        let key = "translate\u{1F}\(trimmed)"
        if let cached = cache[key] {
            return .explained(cached)
        }

        let path = executablePath ?? "/usr/bin/env"
        let prompt = Self.buildTranslationPrompt(passage: trimmed)
        let arguments = provider.arguments(prompt: prompt)

        do {
            let raw = try await runner.run(
                executablePath: path,
                arguments: arguments,
                prompt: prompt,
                timeout: timeout
            )
            let cleaned = provider.parseOutput(raw)
            guard !cleaned.isEmpty else { return .failed }
            cache[key] = cleaned
            return .explained(cleaned)
        } catch CLIRunnerError.timedOut {
            return .timedOut
        } catch {
            return .failed
        }
    }

    static func buildPrompt(word: String, sentence: String) -> String {
        """
        你是英文閱讀助手。請以繁體中文用 1-2 句話精準解釋「\(word)」在以下句子中的具體意思，並附 1 個實用例句。直接輸出結果，無需多餘客套話。
        詞：\(word)
        句：\(sentence)
        """
    }

    static func buildTranslationPrompt(passage: String) -> String {
        """
        請將以下英文文章／句子翻譯成自然流暢的繁體中文，直接輸出翻譯結果，無需任何開場白或額外說明：
        \(passage)
        """
    }
}

struct SubprocessRunner: CLIProcessRunner {
    func run(executablePath: String, arguments: [String], prompt: String, timeout: Duration) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.temporaryDirectory

        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        let pathDirs = [
            "/opt/homebrew/bin",
            "/opt/homebrew/sbin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin",
            "\(home)/.local/bin",
            "\(home)/.npm-global/bin",
            "\(home)/.bun/bin",
            "\(home)/.cargo/bin"
        ]
        let currentPath = env["PATH"] ?? ""
        let combinedPath = (pathDirs + [currentPath]).joined(separator: ":")
        env["PATH"] = combinedPath
        env["HOME"] = home
        process.environment = env

        let stdoutPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = Pipe()
        // Close stdin so CLIs that read additional input (e.g. `codex exec`)
        // don't block waiting on it.
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw CLIRunnerError.launchFailed
        }

        // Race blocking subprocess I/O against the timeout using a task group.
        // The blocking read runs in a detached task off the cooperative pool so
        // the timeout sleep can actually fire concurrently.
        return try await withThrowingTaskGroup(of: String.self) { group in
            // Blocking work on a background thread
            group.addTask {
                let data = await Task.detached(priority: .userInitiated) {
                    stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                }.value
                process.waitUntilExit()
                guard process.terminationStatus == 0 else {
                    throw CLIRunnerError.nonZeroExit(process.terminationStatus)
                }
                return String(data: data, encoding: .utf8) ?? ""
            }

            // Timeout sentinel
            group.addTask {
                try await Task.sleep(for: timeout)
                // If we reach here, the read hasn't finished — kill the process
                if process.isRunning { process.terminate() }
                throw CLIRunnerError.timedOut
            }

            // Whichever finishes first wins; cancel the other
            do {
                let result = try await group.next()!
                group.cancelAll()
                return result
            } catch {
                group.cancelAll()
                throw error
            }
        }
    }
}
