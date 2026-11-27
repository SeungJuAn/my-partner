# Supported tools

Each tool has an adapter in `src/adapters/`. The adapter turns the tool's own
hook input into one of five events: `done`, `approval`, `question`, `error`
and `working` (see [events.md](events.md)).

Checked against each tool's documentation and source in November 2026.

## What each tool reports

| Tool | `-Target` | Done | Approval | Question | Error | Working | Tested with |
|---|---|:-:|:-:|:-:|:-:|:-:|---|
| Claude Code (CLI, VS Code extension) | `claude` | ✅ | ✅ | ✅ | ✅ | ✅ | the real tool |
| Codex (CLI, desktop app, IDE extension) | `codex` | ✅ | ✅ | — | — | ✅ | sample inputs |
| GitHub Copilot CLI | `copilot` | ✅ | ✅ | ✅ | ✅ | — | sample inputs |
| Cursor | `cursor` | ✅ | — | — | ✅ | — | sample inputs |
| Gemini CLI | `gemini` | ✅ | ✅ | — | — | — | sample inputs |
| Qwen Code | `qwen` | ✅ | ✅ | — | ✅ | ✅ | sample inputs |
| Factory Droid | `droid` | ✅ | ✅ | ✅ | — | — | sample inputs |
| Cline (VS Code extension) | `cline` | ✅ | — | — | — | — | sample inputs |
| Auggie (Augment CLI) | `auggie` | ✅ | — | — | ✅ | ✅ | sample inputs |
| Devin, Continue | (use Claude Code's hooks) | ✅ | ✅ | ✅ | ✅ | ✅ | sample inputs |

A dash means the tool has no hook for that moment, or its hook is one
agent-notify does not use (the reasons are below).

**"Tested with" is the honest part of this table.**

- **The real tool:** the hooks were run by the tool itself on a Windows PC.
  For Claude Code this covers done, approval, question, plan and working.
  Its error event (`StopFailure`) and the MCP question event
  (`Notification` `elicitation_dialog`) were tested with sample inputs only.
- **Sample inputs:** the adapter was written from the tool's documentation or
  source and tested with made-up hook inputs (`tests/payloads`). The
  installer was tested against made-up settings files, and each installed
  command was really run through the shell that the tool uses
  (`tools/test-install.ps1`). Nobody has yet confirmed these adapters with
  the tool itself. If you use one, please tell us how it went in an issue.

## Rules every adapter follows

Many tools read a hook's output or exit code as an instruction. Printed text
can end up in the model's context (Claude Code, Codex, Qwen Code, Kiro), be
sent as a user message (Copilot) or count as a failed hook (Codex). An exit
code of 2 means "block" or "keep working" almost everywhere. So:

- `notify.ps1` prints nothing, on stdout or stderr, and always exits 0.
- agent-notify hooks only events that inform. It never hooks an event that
  gates an action, such as Copilot's `preToolUse` or Cursor's
  `beforeShellExecution`, where a script error could deny the tool.
- `working` is hooked only where the hook runs in the background. In the
  other tools the agent waits for the hook, and each prompt would start
  about half a second later.
- Approval alerts show the tool's name only, never the command or the
  tool's permission message. Those can hold a token or a password.

## Tool by tool

### Claude Code

- **Where:** `~/.claude/settings.json`, key `hooks`. Or install the plugin
  instead (not both).
- **Hooks:** `Stop`, `StopFailure`, `PermissionRequest`, `UserPromptSubmit`,
  `PreToolUse` for `AskUserQuestion|ExitPlanMode`, and `Notification` for
  `elicitation_dialog`. All run with `async: true`.
- **Good to know:**
  - New hooks are picked up by new sessions.
  - In an interactive session Claude Code runs hooks only after you have
    trusted the folder.
  - A click on the notification opens the project folder in VS Code.
- **Other tools run these hooks too**, because they read Claude Code's
  settings:
  - Cursor: dropped by the adapter (`cursor_version` in the input). Use the
    Cursor adapter instead. Cursor's copy of the `Stop` hook is reported to
    fire twice per turn.
  - Devin (`DEVIN_PROJECT_DIR` is set): shown as Devin.
  - Continue (`CONTINUE_PROJECT_DIR` is set): shown as Continue.

### Codex

- **Where:** `~/.codex/hooks.json` (or `%CODEX_HOME%\hooks.json`), key
  `hooks`. `config.toml` is not touched.
- **Hooks:** `Stop`, `PermissionRequest`, `UserPromptSubmit`, all `async`.
- **Trust:** Codex runs a new or changed hook only after you trust it. In
  the desktop app use Settings → Hooks; in the CLI run `/hooks`. Trust is
  tied to the exact command, so you are asked again after an update that
  changes it.
- **Not used:** `PostModelRequest` could report errors, but it runs on every
  model request.
- **Its own notifications:** Codex has built-in ones (`tui.notifications` in
  the CLI, notification settings in the app). Turn one side off if you get
  two.
- A click on the notification opens the thread in the Codex desktop app, if
  it is installed.

### GitHub Copilot CLI

- **Where:** a file of its own, `~/.copilot/hooks/agent-notify.json` (or
  under `%COPILOT_HOME%`).
- **Hooks:** `agentStop`, `errorOccurred`, and `notification` for
  `permission_prompt|elicitation_dialog`.
- **Good to know:**
  - Copilot CLI reads hooks when it starts: restart it after installing.
  - Recoverable errors are not shown; the agent retries those itself.
  - The documentation's Windows examples use PowerShell 7. Whether Copilot
    runs hooks with Windows PowerShell 5.1 alone is not confirmed.
- **VS Code agent mode** reads the same file. Its documentation lists
  `agentStop` but not `notification` or `errorOccurred`, so expect "done"
  only there. VS Code also has its own setting,
  `chat.notifyWindowOnResponseReceived`.

### Cursor

- **Where:** `~/.cursor/hooks.json`, key `hooks` (with `"version": 1`).
- **Hook:** `stop`. Status `completed` gives "done", `error` gives "error",
  and `aborted` (you stopped it) gives nothing.
- **Not available:** Cursor has no hook for approvals or questions.
- **Not used:** `beforeSubmitPrompt` holds the prompt back until the hook
  answers.
- A click on the notification opens the folder through `cursor://file/…`.
  This link is not confirmed with Cursor itself.

### Gemini CLI

- **Where:** `~/.gemini/settings.json`, key `hooks`.
- **Hooks:** `AfterAgent` (done) and `Notification` (`ToolPermission`:
  approval).
- **Good to know:**
  - Gemini CLI waits for its hooks, so each one adds a moment after the
    reply.
  - It reads the hook's stdout and stderr; both stay empty.
  - Hooks do not run in a folder that Gemini CLI does not trust.
- **Not used:** `BeforeAgent` would delay every prompt.

### Qwen Code

- **Where:** `~/.qwen/settings.json`, key `hooks`.
- **Hooks:** `Stop`, `StopFailure`, `UserPromptSubmit`, and `Notification`
  for `permission_prompt`. All `async`.
- **Not available:** its question notification (`elicitation_dialog`) is
  defined but not implemented.

### Factory Droid

- **Where:** `~/.factory/settings.json`, key `hooks`. If you already have a
  `~/.factory/hooks.json`, the hooks go there instead, because an event in
  `hooks.json` replaces the same event in `settings.json`.
- **Hooks:** `Stop`, and `Notification` for
  `permission_prompt|elicitation_dialog`.
- **Good to know:** Droid's `Stop` input has no reply text, so "done" shows
  no preview.

### Cline

- **Where:** a script, `Documents\Cline\Hooks\TaskComplete.ps1`. Cline runs
  scripts named after the event.
- **Hook:** `TaskComplete` (done).
- **Good to know:**
  - If you already have a `TaskComplete.ps1` of your own, the installer
    leaves it alone. Add this line to yours, before the line that prints the
    JSON:

    ```powershell
    try { & "$env:LOCALAPPDATA\agent-notify\app\notify.ps1" -Source cline -EventName TaskComplete | Out-Null } catch { }
    ```
  - Cline uses the literal folder `%USERPROFILE%\Documents`. If OneDrive has
    moved your Documents folder, Cline still looks in the old place, and so
    does the installer.
- **Not available:** the current extension does not call its `Notification`
  hook, so there is no approval or question event.

### Auggie

- **Where:** `~/.augment/settings.json`, key `hooks`.
- **Hooks:** `Stop` (done, or error when the stop cause is `error`),
  `Notification` (type `error`) and `PromptSubmit`. Auggie runs these in the
  background.
- **Not available:** no approval or question event.

## Tools without an adapter

- **Zed, Warp:** they have their own notifications and no hooks.
- **OpenCode, Amp:** they need a plugin written in TypeScript instead of a
  hook command. Not done yet.
- **Antigravity, Kiro, Junie CLI, Aider:** their hooks are incomplete,
  change behaviour through the hook's output, or carry no information.
  Aider, for example, runs a command with no input at all.
- **Roo Code:** archived.

Want one of them? See "Adding a tool" in
[CONTRIBUTING.md](../CONTRIBUTING.md).
