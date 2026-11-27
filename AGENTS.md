# AGENTS.md

Instructions for AI coding agents (Claude Code, Codex, and others) working on
this repository. People: [CONTRIBUTING.md](CONTRIBUTING.md) has the same
rules.

## What this is

Windows notifications for AI coding agents. Each tool's own hook runs
`src/notify.ps1`, an adapter turns the hook input into one common event, and
the event becomes a Windows notification (or goes to a user's own display).
Windows PowerShell 5.1, no dependencies.

| Path | Role |
|---|---|
| `src/notify.ps1` | Entry point for every hook: adapter → common event → dedupe → notification or display inbox. |
| `src/adapters/<tool>.ps1` | One per tool. Defines `Convert-HookEvent($Data, $EventName)`. |
| `src/claude-shape.ps1` | Shared parser for tools that use Claude Code's hook format. |
| `src/common.ps1` | Config, UI text, the link allowlist (`Test-SafeLink`), dedupe, display hand-over. |
| `src/strings.psd1` | UI text in English and Korean. |
| `install.ps1`, `uninstall.ps1`, `tools/setup-common.ps1` | The table of tools and how hooks are merged into each tool's settings. |
| `.claude-plugin/`, `hooks/hooks.json` | The Claude Code plugin. |
| `docs/events.md`, `docs/tools.md` | The event format, and what each tool reports. |
| `examples/console-display.ps1` | A minimal display. |
| `tools/guard.ps1`, `tools/test.ps1`, `tools/test-install.ps1` | The checks CI runs. |
| `tests/payloads/`, `tests/cases.ps1` | Sample hook inputs and what must come out. |

## Rules (CI fails otherwise)

- No network access, no downloads, nothing that runs text as code.
- `Start-Process` only on a line marked `# guard: <reason>`.
- `.ps1` and `.psd1` files are UTF-8 **with BOM**. When you write one, keep
  the BOM.
- Target Windows PowerShell 5.1. Do not use `??`, `?.`, the ternary
  operator, `&&`/`||` between commands, or `ConvertFrom-Json -AsHashtable`.

## Never

- Print anything from `notify.ps1` or an adapter, on stdout or stderr, or
  exit with anything but 0. Tools read hook output and exit codes as
  instructions to the agent.
- Let `notify.ps1` fail the agent. Keep the outer `try`/`catch`.
- Put commands, paths, prompts or a tool's permission message into an
  event. Approval alerts carry the tool's name only.
- Hook an event that gates an action (a pre-tool or pre-prompt check).
- Widen the link allowlist in `src/common.ps1` without also updating
  `README.md`, `README.ko.md`, `docs/events.md` and `SECURITY.md`.
- Claim an adapter works with the real tool unless it was run by that tool.
  `docs/tools.md` records how each one was tested.
- Touch the real `~/.claude`, `~/.codex` or any other tool's settings while
  testing. Use `-UserHome` with a copy, and set `AGENT_NOTIFY_HOME` to a
  temp folder.

## Before you say you are done

- These three end with `OK`:
  `tools\guard.ps1`, `tools\test.ps1`, `tools\test-install.ps1`
  (each run with `powershell -NoProfile -ExecutionPolicy Bypass -File`).
- If you changed `.claude-plugin/` or `hooks/`, `claude plugin validate .`
  passes.
- A new or changed adapter has sample inputs in `tests/payloads/` and cases
  in `tests/cases.ps1`.
- User-visible changes are in both READMEs and in `CHANGELOG.md` under
  `[Unreleased]`.
