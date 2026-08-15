import XCTest
@testable import LexiLens

final class CLIProviderTests: XCTestCase {
    func testClaudeArgumentsUsePrintMode() {
        let args = ClaudeCodeProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["-p", "解讀 moat", "--output-format", "text"])
    }

    func testAntigravityArguments() {
        let args = AntigravityProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["-p", "解讀 moat", "--output-format", "text", "--disable-slash-commands", "--effort", "low"])
    }

    func testCodexArgumentsUseExecJSON() {
        let args = CodexProvider().arguments(prompt: "解讀 moat")
        XCTAssertEqual(args, ["exec", "--skip-git-repo-check", "--json", "解讀 moat"])
    }

    func testCodexParsesAgentMessageFromJSONL() {
        let stdout = """
        {"type":"thread.started","thread_id":"x"}
        {"type":"turn.started"}
        {"type":"item.completed","item":{"id":"item_0","type":"agent_message","text":"護城河指競爭優勢。"}}
        {"type":"turn.completed","usage":{"output_tokens":51}}
        """
        XCTAssertEqual(CodexProvider().parseOutput(stdout), "護城河指競爭優勢。")
    }

    func testPromptIsSingleArgvElementNotSplit() {
        let malicious = "moat; rm -rf ~ `echo hi`"
        let args = ClaudeCodeProvider().arguments(prompt: malicious)
        XCTAssertTrue(args.contains(malicious))
        XCTAssertEqual(args.filter { $0 == malicious }.count, 1)
    }

    func testClaudeParseOutputCleansANSI() {
        XCTAssertEqual(ClaudeCodeProvider().parseOutput("\u{1B}[0m答案\n"), "答案")
    }
}
