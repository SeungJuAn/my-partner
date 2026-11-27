# Contributing

Thanks for helping out. agent-notify runs on other people's PCs, with their
user rights, every time their agent stops. So the bar for every change is
this: someone who has never seen the project can review it in five minutes.

The most useful thing you can send right now is a report: "I used the
`<tool>` adapter with the real tool, and this is what happened." Most
adapters have only been tested with sample inputs so far
([docs/tools.md](docs/tools.md)).

## Rules

- **No network access, no downloads, no new dependencies.**
- **Nothing runs text as code.**
- **Starting a program** needs a `# guard: <reason>` comment on that line,
  and the pull request has to say why.
- **Hooks print nothing and exit 0.** Many tools read a hook's output or
  exit code as an instruction to the agent.
- **Only hook events that inform.** Never an event that gates an action,
  where a script error could deny a tool or hold back a prompt.
- **Approval alerts show the tool's name only.** Never the command, the path
  or the tool's own permission message.
- **Keep it small.** A new feature should be worth the lines it adds.
- **Target Windows PowerShell 5.1**, which is built into Windows. Do not use
  syntax that only PowerShell 7 has: `??`, `?.`, the ternary `a ? b : c`,
  and `&&`/`||` between commands.
- **`.ps1` and `.psd1` files are UTF-8 with BOM**, indented with 2 spaces.
  `.editorconfig` sets this up. Without the BOM, PowerShell 5.1 misreads
  non-ASCII text.
- **What users see comes in English and Korean.** That means
  `src/strings.psd1`, `README.md` and `README.ko.md`.

## Before you open a pull request

Run all three. They show nothing on screen and do not touch your settings:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\guard.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\test.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\test-install.ps1
```

They must end with `guard: OK`, `test: OK` and `test-install: OK`. Close any
display you have running first: the tests act as the display.

Also:

- If you changed `.claude-plugin/` or `hooks/`, run
  `claude plugin validate .`.
- Add a line under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).

To try a hook by hand without touching your own setup:

```powershell
$env:AGENT_NOTIFY_HOME = "$env:TEMP\agent-notify-test"
Get-Content tests\payloads\claude.stop.json -Raw |
  powershell -NoProfile -ExecutionPolicy Bypass -File src\notify.ps1 -Source claude
```

## Adding a tool

A tool can be added if it can run a command when its agent stops, and that
command gets some input about what happened.

1. **Read the tool's hook documentation, or its source.** You need:
   - where the user-level settings live on Windows, and their format
   - the event names
   - what the hook receives
   - what the hook has to print to change nothing
   - whether the agent waits for the hook
2. **Write `src/adapters/<name>.ps1`** (letters and digits only). It defines
   one function:

   ```powershell
   function Convert-HookEvent($Data, [string]$EventName) {
     # $Data: the hook's stdin JSON (or $null). $EventName: from -EventName.
     # Return $null for "no alert", or:
     return @{
       kind = 'done'        # done | approval | question | error | working
       text = ''            # reply, question or error text (may be empty)
       tool = ''            # approval: the tool's name, never the command
       session = ''; cwd = ''; transcript = ''
     }
   }
   ```

   `src/adapters/cursor.ps1` is a short one to copy from. If the tool uses
   Claude Code's format, call `Convert-ClaudeShapeEvent`, as
   `src/adapters/qwen.ps1` does.
3. **Add its name** to `$AgentNotifySourceLabel` in `src/common.ps1`.
4. **Add it to the installer:** one entry in `Get-ToolTable` in
   `tools/setup-common.ps1`. Choose the layout that matches the tool's
   settings file (`nested`, `flat`, `file` or `script`).
5. **Add sample inputs** to `tests/payloads/` and cases to `tests/cases.ps1`.
   Use the tool's real field names. Include one case where a secret in the
   input must not reach the event (`Never`). Add the tool to
   `tools/test-install.ps1`.
6. **Document it** in `docs/tools.md` and in the tables of both READMEs. Say
   whether you tested with the real tool.

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/):
`feat: …`, `fix: …`, `docs: …`, `chore: …`.

## Bugs and ideas

Use the issue forms. Before you post logs or settings, remove anything you
would not share in public, such as user names, project paths or tokens.

Report security problems privately, as described in
[SECURITY.md](SECURITY.md). Do not open an issue for them.

By taking part you agree to the [Code of Conduct](CODE_OF_CONDUCT.md).
