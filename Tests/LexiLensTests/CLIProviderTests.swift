import XCTest
@testable import LexiLens

final class CLIProviderTests: XCTestCase {
    func testClaudeArgumentsUsePrintMode() {
        let args = ClaudeCodeProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["-p", "解讀 moat", "--output-format", "text"])
    }

    func testCodexArgumentsUseExec() {
        let args = CodexProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["exec", "解讀 moat"])
    }

    func testGeminiArgumentsUsePrompt() {
        let args = GeminiProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["-p", "解讀 moat"])
    }

    func testPromptIsSingleArgvElementNotSplit() {
        let malicious = "moat; rm -rf ~ `echo hi`"
        let args = ClaudeCodeProvider().arguments(prompt: malicious)
        XCTAssertTrue(args.contains(malicious))
        XCTAssertEqual(args.filter { $0 == malicious }.count, 1)
    }

    func testParseOutputCleansEachProvider() {
        XCTAssertEqual(ClaudeCodeProvider().parseOutput("\u{1B}[0m答案\n"), "答案")
        XCTAssertEqual(CodexProvider().parseOutput("  答案  "), "答案")
        XCTAssertEqual(GeminiProvider().parseOutput("\n答案\n"), "答案")
    }
}
