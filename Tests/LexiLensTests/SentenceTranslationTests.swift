import Foundation
import XCTest
@testable import LexiLens

final class SentenceTranslationTests: XCTestCase {

    struct MockProcessRunner: CLIProcessRunner {
        let response: String
        let shouldTimeout: Bool
        let shouldFail: Bool

        init(response: String = "", shouldTimeout: Bool = false, shouldFail: Bool = false) {
            self.response = response
            self.shouldTimeout = shouldTimeout
            self.shouldFail = shouldFail
        }

        func run(executablePath: String, arguments: [String], prompt: String, timeout: Duration) async throws -> String {
            if shouldTimeout {
                throw CLIRunnerError.timedOut
            }
            if shouldFail {
                throw CLIRunnerError.nonZeroExit(1)
            }
            return response
        }
    }

    func testBuildTranslationPrompt() {
        let passage = "The startup has eighteen months of runway before the next funding round."
        let prompt = ContextExplanationService.buildTranslationPrompt(passage: passage)

        XCTAssertTrue(prompt.contains("繁體中文"))
        XCTAssertTrue(prompt.contains(passage))
    }

    func testPassageTranslationSuccessAndCache() async {
        let mockOutput = "這間新創在下一輪融資前還有 18 個月的資金跑道。"
        let runner = MockProcessRunner(response: mockOutput)
        let provider = ClaudeCodeProvider()
        let service = ContextExplanationService(provider: provider, runner: runner, executablePath: "/mock/claude")

        let passage = "The startup has eighteen months of runway before the next funding round."
        let result1 = await service.translate(passage: passage)

        switch result1 {
        case .explained(let translation):
            XCTAssertEqual(translation, mockOutput)
        default:
            XCTFail("Expected successful translation")
        }

        // Test cache hit
        let result2 = await service.translate(passage: passage)
        XCTAssertEqual(result1, result2)
    }

    func testPassageTranslationTimeout() async {
        let runner = MockProcessRunner(shouldTimeout: true)
        let provider = ClaudeCodeProvider()
        let service = ContextExplanationService(provider: provider, runner: runner, executablePath: "/mock/claude")

        let result = await service.translate(passage: "Some long English paragraph")
        XCTAssertEqual(result, .timedOut)
    }

    func testPassageTranslationFailure() async {
        let runner = MockProcessRunner(shouldFail: true)
        let provider = ClaudeCodeProvider()
        let service = ContextExplanationService(provider: provider, runner: runner, executablePath: "/mock/claude")

        let result = await service.translate(passage: "Some long English paragraph")
        XCTAssertEqual(result, .failed)
    }
}
