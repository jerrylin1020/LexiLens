import XCTest
@testable import LexiLens

final class SubprocessRunnerTests: XCTestCase {
    func testCapturesStdout() async throws {
        let runner = SubprocessRunner()
        let out = try await runner.run(
            executablePath: "/bin/echo",
            arguments: ["hello world"],
            prompt: "hello world",
            timeout: .seconds(5)
        )
        XCTAssertEqual(out.trimmingCharacters(in: .whitespacesAndNewlines), "hello world")
    }

    func testTimeoutThrows() async {
        let runner = SubprocessRunner()
        do {
            _ = try await runner.run(
                executablePath: "/bin/sleep",
                arguments: ["5"],
                prompt: "",
                timeout: .milliseconds(300)
            )
            XCTFail("expected timeout")
        } catch {
            XCTAssertEqual(error as? CLIRunnerError, .timedOut)
        }
    }
}
