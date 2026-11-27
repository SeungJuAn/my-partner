# Security

agent-notify runs a script every time one of your coding agents stops or
waits for you, with your user rights. A tampered copy could use that to read
your files and credentials. So this project keeps the code small, readable
and checked, and you should install it only from the official repository.

## Supported versions

Only the latest release gets security fixes.

| Version | Supported |
|---|:-:|
| 0.1.x | ✅ |

## Reporting a problem

Use GitHub's private vulnerability reporting: the repository's **Security**
tab → **Report a vulnerability**. Please do not open a public issue for a
security problem.

## Rules the code follows

These are enforced by `tools/guard.ps1`, which runs on every push and pull
request:

- No network access and no downloads (`Invoke-WebRequest`, `WebClient`,
  `HttpClient`, sockets, BITS, …).
- Nothing runs text as code (`Invoke-Expression`, `-EncodedCommand`,
  Base64-decoded scripts, `ScriptBlock::Create`).
- `Start-Process` is allowed only on lines marked `# guard: <reason>`, so
  each use is reviewed. The scripts in `src/` start no program at all.
- Every script parses, and scripts with non-ASCII text keep their UTF-8 BOM.

These are checked by the tests (`tools/test.ps1`,
`tools/test-install.ps1`), which also run on every push and pull request:

- **A hook prints nothing and exits 0.** Many agents treat a hook's output or
  exit code as an instruction, so a notification must never be able to steer
  the agent.
- **Approval notifications show the tool's name only.** The command, the
  path and the tool's own permission message are never shown, because they
  can hold a token or a password. Your prompts are not put into events
  either.
- **The adapter name is letters and digits only.** It becomes a file name,
  so it cannot point outside `src/adapters`.
- **The installer keeps your settings.** It only adds entries, backs up
  every file first, and leaves a file alone when it cannot read it as plain
  JSON. The uninstaller gives back settings equal to the originals.

And by design:

- **A notification can open only four kinds of links:** `vscode://file/…`,
  `vscode://anthropic.claude-code/open?session=<id>`, `codex://threads/<id>`
  and `cursor://file/…`, with no spaces or quotes. Anything else is dropped
  (`Test-SafeLink` in `src/common.ps1`).
- **agent-notify hooks only events that inform.** It never hooks an event
  that decides whether a tool may run.
- **`"showResponseText": false`** keeps reply, question and error text out
  of notifications and events.
- No administrator rights, no services, no scheduled tasks, no start at
  sign-in, no automatic updates.

## What agent-notify reads and writes

- **Reads:** the hook input the tool gives it, and its own `config.json`.
- **Writes:** only inside `%LOCALAPPDATA%\agent-notify`. That is marker files
  in `recent\`, and event files in `inbox\` while a display runs.
- **Displays:** an event file can hold the start of the agent's reply, the
  project path and the path of the session's transcript. Any program running
  as you can read that folder, as it can read the transcripts themselves.
  If you write a display, follow the safety rules in
  [docs/events.md](docs/events.md).

## Verifying what you install

1. Clone from the official repository only. Copies under other names are not
   reviewed.
2. Releases are tags signed by the maintainer:

   ```powershell
   git verify-tag v0.1.0
   ```

3. Each release lists SHA-256 hashes in `SHA256SUMS.txt`:

   ```powershell
   Get-FileHash .\src\notify.ps1 -Algorithm SHA256
   ```

4. Before updating, read what changed:

   ```powershell
   git fetch --tags
   git diff v0.1.0 v0.2.0
   ```

Do not install with a one-line command that pipes a download into
PowerShell (`irm … | iex`); this project never asks you to.

## What it cannot protect against

A program already running on your PC with your user rights can edit these
scripts or show a fake notification. That is outside what any script can
prevent; keep your PC protected by an up-to-date antivirus and OS.

## Maintainer checklist

- Two-factor authentication on the GitHub account (security key or passkey
  where possible).
- Branch protection on `master`: pull requests only, no force-push, status
  check `guard` required.
- Read every pull request line by line. Be most careful with anything that
  starts a program, prints from a hook, reads files outside
  `%LOCALAPPDATA%\agent-notify`, widens the link list, or touches
  `guard.ps1` or the tests.
- Keep zero dependencies.
- Sign release tags (`git tag -s`), publish `SHA256SUMS.txt`
  (`tools/hash.ps1`).
