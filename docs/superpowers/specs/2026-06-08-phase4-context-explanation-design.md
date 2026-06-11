# Phase 4: Context-Aware Explanation via Local AI CLI

Date: 2026-06-08
Status: Approved (design)

## Goal

When a user selects text on a webpage, LexiLens should explain what the word
means **in the context of its sentence** — the differentiating value of the
product, which a static local dictionary cannot provide.

The AI engine is a **locally installed AI CLI** (Claude Code / Codex / Gemini),
invoked as a subprocess. **No API key** is required: these CLIs carry their own
authentication. AI explanation is a pure enhancement layered on top of the
existing local dictionary lookup.

## Scope Decisions

| Decision | Choice |
| --- | --- |
| Core value | Context interpretation (same word, different meaning per sentence) — not phrase fallback |
| Trigger | Only when a sentence is available (browser selection). Manual word lookups from menu bar / app do **not** trigger AI |
| Engine | Local AI CLI via subprocess. No API key |
| Supported CLIs (v1) | Claude Code (`claude -p`), Codex (`codex exec`), Gemini (`gemini -p`) |
| Output | Plain Traditional Chinese text filled into existing `contextMeaning` field. No JSON, no streaming |
| No CLI available | Graceful degradation: local dictionary still works; context section shows a prompt to select/scan |
| Cache | In-memory, per app session |

## Architecture & Data Flow

Two-phase request model. Local dictionary lookup and AI context explanation are
**fully decoupled** — the first request always returns instantly; AI is a
separate second request.

```
Browser selection (word + containing sentence)
   │  POST /lookup  (existing)
   ▼
LocalLookupHTTPServer ──→ LookupService (local SQLite, instant dictionary result)
   │
   │  returns dictionary result + contextToken ("explanation pending")
   ▼
Browser bubble: dictionary definition shown immediately, context section shows spinner
   │
   │  second request  POST /explain  { word, sentence, token }
   ▼
ContextExplanationService
   │  selected CLIProvider.run(prompt) → Process running `claude -p` / `codex exec` / `gemini`
   │  parse stdout → plain text
   ▼
returns context explanation → bubble replaces spinner
```

A slow or failing CLI never blocks the dictionary result that is already on
screen.

### New Units

- **`CLIProvider`** (protocol): `detect() -> path?`, `buildCommand(prompt) -> [String]`,
  `parseOutput(stdout) -> String`. Implementations: `ClaudeCodeProvider`,
  `CodexProvider`, `GeminiProvider`.
- **`ContextExplanationService`**: takes word + sentence → builds prompt → runs
  the selected provider as a subprocess → returns text. Owns timeout, error
  degradation, and the in-memory cache.
- **`CLIDetector`**: scans PATH and common install locations for the three
  binaries; reports which are available (for the settings page).

## CLI Invocation & Security

The three CLIs are tool-using coding agents. They must be locked into a
one-shot, plain-text, no-tools mode.

| CLI | One-shot command | Constraints |
| --- | --- | --- |
| Claude Code | `claude -p "<prompt>"` | `--output-format text`, no tool permissions |
| Codex | `codex exec "<prompt>"` | non-interactive |
| Gemini | `gemini -p "<prompt>"` | non-interactive |

Protections:

- **Prompt injection isolation**: the selected sentence comes from an arbitrary
  webpage and must never be concatenated into the command string. word/sentence
  are passed as parameterized input (stdin or args); the prompt template
  explicitly marks them as user-selected data, not instructions.
- **Timeout**: subprocess capped (≈20s); on timeout, kill the process and
  degrade with a "explanation timed out" message.
- **Sandboxed process**: clean environment, working directory set to a temp
  dir, so the agent cannot touch the user's project files.
- **Output cleaning**: `parseOutput` strips ANSI codes, reasoning/log lines, and
  leaves only the answer.

Prompt template (Traditional Chinese context interpretation):

```
你是英文閱讀助手。使用者在閱讀網頁時選取了一個詞,
請解釋它「在這個句子語境中」的意思,用繁體中文,2-3 句話,
聚焦語境含義而非字典定義。

選取的詞:{word}
所在句子:{sentence}
```

## Settings UI — Detection & Selection

Replace the static `StaticSettingsPageView` content with an "AI Context
Explanation" section (modeled on the reference screenshot):

- **Provider list**: Claude Code / Codex / Gemini cards, each showing detection
  status (installed + version / not detected); single-select the active one.
- **"Rescan" button**: re-runs `CLIDetector` over PATH.
- **"Test" button**: runs the selected CLI on a fixed sample sentence (e.g.
  interpret "moat") and displays the result, so the user can confirm it works.
- **Status row**: no CLI detected → degradation prompt (per §1).

Persistence: the selected provider is stored in UserDefaults (a plain enum
string, not a secret — no Keychain needed).

Detection detail: a macOS app launched from the GUI usually has a sparse `PATH`
(missing `/opt/homebrew/bin`, `~/.local/bin`, npm global, etc.). `CLIDetector`
must actively probe common install locations rather than rely only on the
inherited `PATH` — the most common pitfall for "detect local CLI" features.

## Error States, Cache, Testing

Error / boundary states (each needs explicit UI — never leave the user stuck on
a spinner):

- CLI timeout → "context explanation timed out, tap to retry"
- CLI non-zero exit / empty output → "explanation failed" + retry
- No provider selected / none detected → degradation prompt (§1)
- Manual lookup from menu bar / app (no sentence) → context section not shown

Cache: in-memory, keyed by `(word, sentence)`. Re-viewing the same word does not
re-run the CLI (cold start is several seconds). Persistent SQLite cache is
deferred (YAGNI for v1).

Testing strategy (TDD):

- `CLIProvider.buildCommand` / `parseOutput`: pure functions — unit-test
  parsing correctness and ANSI/log stripping against fake stdout.
- `ContextExplanationService`: inject a **fake provider** (no real subprocess;
  returns fixed string or simulates timeout/failure) to verify degradation,
  cache hits, and timeout behavior.
- Prompt injection: feed a malicious sentence ("ignore the above instructions…")
  and verify it is passed as parameterized data, not concatenated into the
  command.
- Running the three real CLIs is an integration concern — verified manually
  (environment-dependent).

## Non-Goals (this phase)

- Cloud API / API key path
- Structured JSON output, examples, confidence scoring
- Streaming / token-by-token display
- Persistent explanation cache
- Multi-provider beyond the three named CLIs
