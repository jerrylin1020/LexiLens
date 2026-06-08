import XCTest
@testable import LexiLens

final class ContextExplanationServiceTests: XCTestCase {
    private func makeService(runner: CLIProcessRunner) -> ContextExplanationService {
        ContextExplanationService(provider: ClaudeCodeProvider(), runner: runner)
    }

    func testReturnsCleanedExplanationOnSuccess() async {
        let runner = FakeRunner(result: .success("\u{1B}[0m這裡指長期競爭優勢。"))
        let service = makeService(runner: runner)
        let result = await service.explain(word: "moat", sentence: "The company has a wide moat.")
        XCTAssertEqual(result, .explained("這裡指長期競爭優勢。"))
    }

    func testPromptContainsWordAndSentenceAsData() async {
        let runner = FakeRunner(result: .success("ok"))
        let service = makeService(runner: runner)
        _ = await service.explain(word: "moat", sentence: "wide moat here")
        XCTAssertTrue(runner.lastPrompt?.contains("moat") == true)
        XCTAssertTrue(runner.lastPrompt?.contains("wide moat here") == true)
        XCTAssertTrue(runner.lastPrompt?.contains("選取的詞") == true)
    }

    func testCacheAvoidsSecondRun() async {
        let runner = FakeRunner(result: .success("答案"))
        let service = makeService(runner: runner)
        _ = await service.explain(word: "moat", sentence: "wide moat")
        _ = await service.explain(word: "moat", sentence: "wide moat")
        XCTAssertEqual(runner.callCount, 1)
    }

    func testTimeoutDegrades() async {
        let runner = FakeRunner(result: .failure(CLIRunnerError.timedOut))
        let service = makeService(runner: runner)
        let result = await service.explain(word: "moat", sentence: "wide moat")
        XCTAssertEqual(result, .timedOut)
    }

    func testFailureDegrades() async {
        let runner = FakeRunner(result: .failure(CLIRunnerError.nonZeroExit(1)))
        let service = makeService(runner: runner)
        let result = await service.explain(word: "moat", sentence: "wide moat")
        XCTAssertEqual(result, .failed)
    }

    func testEmptyOutputDegrades() async {
        let runner = FakeRunner(result: .success("   \n"))
        let service = makeService(runner: runner)
        let result = await service.explain(word: "moat", sentence: "wide moat")
        XCTAssertEqual(result, .failed)
    }
}

private final class FakeRunner: CLIProcessRunner, @unchecked Sendable {
    let result: Result<String, Error>
    private(set) var callCount = 0
    private(set) var lastPrompt: String?

    init(result: Result<String, Error>) { self.result = result }

    func run(executablePath: String, arguments: [String], prompt: String, timeout: Duration) async throws -> String {
        callCount += 1
        lastPrompt = prompt
        return try result.get()
    }
}
