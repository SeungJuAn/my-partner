<div align="center">

<img src="docs/images/logo.png" width="88" alt="">

# agent-notify

**Windows notifications for every AI coding agent.**<br>
Know the moment Claude Code, Codex, Copilot, Cursor or another agent is done, or needs you.

[![guard](https://github.com/SeungJuAn/my-partner/actions/workflows/guard.yml/badge.svg)](https://github.com/SeungJuAn/my-partner/actions/workflows/guard.yml)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)
![dependencies: 0](https://img.shields.io/badge/dependencies-0-2ea44f)
![network: none](https://img.shields.io/badge/network-none-2ea44f)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

English · [한국어](README.ko.md)

</div>

## Why

You give an agent a task, switch to another window, and come back ten
minutes later. It finished nine minutes ago, or it has been waiting for your
approval the whole time. Every tool handles this differently, and most say
nothing at all once you look away.

agent-notify connects to each tool's own hooks and turns them into one kind
of Windows notification. It looks and works the same whichever agent you
use.

## What you get

| | Event | When |
|:-:|---|---|
| <img src="src/icons/done.png" width="40" alt=""> | **Done** | The agent finished its reply. Shows the start of the reply. |
| <img src="src/icons/approval.png" width="40" alt=""> | **Needs approval** | The agent waits for permission. Shows the tool's name only, never the command. |
| <img src="src/icons/question.png" width="40" alt=""> | **Question** | The agent asked you something, or has a plan to review. |
| <img src="src/icons/error.png" width="40" alt=""> | **Error** | The agent stopped with an error, such as a rate limit. |

- 🔔 **One notification style for all tools.** Each one says which project
  and which tool it came from.
- 🎯 **Click to go back.** Opens the project in VS Code (Claude Code) or the
  thread in the Codex app.
- 🧩 **Clean install.** A script finds the tools on your PC and previews
  every change. It makes backups, and its uninstaller removes exactly what
  it added.
- 🔒 **Small and offline.** About 760 lines of PowerShell in `src/`. No
  network access, downloads, administrator rights or dependencies.
- 🎨 **Make it yours.** Don't want plain notifications? agent-notify can
  hand its events to your own program: a desktop pet, a tray icon, a light
  on your desk. See [docs/events.md](docs/events.md).
- 🌐 **English and Korean.** Follows your Windows display language.

## Supported tools

| Tool | Done | Approval | Question | Error |
|---|:-:|:-:|:-:|:-:|
| Claude Code | ✅ | ✅ | ✅ | ✅ |
| Codex | ✅ | ✅ | — | — |
| GitHub Copilot CLI | ✅ | ✅ | ✅ | ✅ |
| Cursor | ✅ | — | — | ✅ |
| Gemini CLI | ✅ | ✅ | — | — |
| Qwen Code | ✅ | ✅ | — | ✅ |
| Factory Droid | ✅ | ✅ | ✅ | — |
| Cline | ✅ | — | — | — |
| Auggie | ✅ | — | — | ✅ |

Devin and Continue run Claude Code's hooks, so they work once Claude Code is
connected. A dash means the tool has no hook for that moment.

> [!IMPORTANT]
> **Only the Claude Code adapter has been tested with the real tool so far.**
> The others were written from each tool's documentation and tested with
> sample inputs. [docs/tools.md](docs/tools.md) has the details for every
> tool. If you try one, please open an issue and tell us how it went.

## Quick start

Read [Before you install](#before-you-install) first. It is short and it
matters.

### All tools: install script

```powershell
git clone https://github.com/SeungJuAn/my-partner
cd my-partner
# Preview: shows what would change and changes nothing
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf
# Install
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

The script lists the tools it found, shows its plan, and asks before
changing anything. To choose tools yourself, add `-Target`, for example
`-Target claude,cursor`. Add `-Yes` to skip the question.

Some tools need one more step from you:

- **Codex** runs new hooks only after you trust them: Settings → Hooks in
  the app, `/hooks` in the CLI.
- **Copilot CLI** reads hooks when it starts: restart it.
- **Claude Code** picks the hooks up in new sessions.

### Claude Code only: plugin

```text
/plugin marketplace add SeungJuAn/my-partner
/plugin install agent-notify@agent-notify
```

In the VS Code extension, type `/plugins` and use the **Marketplaces** and
**Plugins** tabs.

<details>
<summary>What the install script changes</summary>

| Where | What |
|---|---|
| `%LOCALAPPDATA%\agent-notify\app` | A copy of `src/` |
| `~/.claude/settings.json` | Hook entries, with a backup saved next to the file |
| `~/.codex/hooks.json` | Hook entries, with a backup |
| `~/.copilot/hooks/agent-notify.json` | A hooks file of its own |
| `~/.cursor/hooks.json` | Hook entry, with a backup |
| `~/.gemini/settings.json`, `~/.qwen/settings.json`, `~/.augment/settings.json` | Hook entries, with a backup |
| `~/.factory/settings.json` or `hooks.json` | Hook entries, with a backup |
| `Documents\Cline\Hooks\TaskComplete.ps1` | A small script, only if you have none there |

Only the tools found on your PC are touched. Your other settings and hooks
stay as they are. A settings file that is not plain JSON (it has comments,
for example) is left alone, and the script tells you.

At run time agent-notify writes to `%LOCALAPPDATA%\agent-notify`:
`config.json` if you create it, and small marker files in `recent\`.

</details>

## Before you install

> [!WARNING]
> **This runs a script with your user rights every time an agent stops or
> asks you something.** Install it only from this repository, and read the
> code before you install it. Treat forks and re-uploads as untrusted until
> you have read them. This project will never ask you to install with a
> one-liner like `irm … | iex`.

> [!CAUTION]
> **You can get two notifications for one event.** That happens when you
> install both the Claude Code plugin and the script, when you already have
> another notification hook, or when the tool's own notifications are on
> (Codex, VS Code). Keep one.

> [!NOTE]
> **Unofficial.** Not affiliated with, endorsed by, or sponsored by any of
> the tools' makers. Product names are trademarks of their owners and are
> used here only to say what this tool works with.

Good to know:

- **Notifications show the start of the agent's reply and its questions.**
  If you share your screen or present, set `"showResponseText": false`.
  Approval notifications never show commands or paths.
- **Hooks change.** These tools are young and their hook formats move. An
  update on their side can silence an adapter until it is fixed here.
- **Work PCs:** security software may flag PowerShell being started by
  another program. Check with your IT team first.
- **Do not disturb** in Windows hides the notifications.
- **The click opens an editor or app, not a terminal.** For a session in a
  terminal, the notification still tells you which project it was.

## How it works

```mermaid
flowchart LR
    tools["Claude Code · Codex · Copilot<br/>Cursor · Gemini CLI · …"] -->|"the tool's own hook<br/>(JSON on stdin)"| notify["src/notify.ps1"]
    notify --> adapter["src/adapters/*.ps1<br/>(one per tool)"]
    adapter -->|"done · approval · question<br/>error · working"| event["one common event"]
    event -->|default| toast["Windows notification"]
    event -->|"a display is running"| inbox[("inbox/*.json")]
    inbox --> display["your own display<br/>(pet, tray icon, …)"]
```

`notify.ps1` prints nothing and always exits 0, so a problem with a
notification never gets in the agent's way. Events that arrive twice within
two seconds are shown once.

## Make it yours

A **display** is any program that takes the events instead of the Windows
notification. It holds a named mutex while it runs and reads small JSON
files from an inbox folder. That is the whole contract.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File examples\console-display.ps1
```

[examples/console-display.ps1](examples/console-display.ps1) is a working
display in about 50 lines. [docs/events.md](docs/events.md) describes the
event format, including the `working` event that only displays receive.

## Settings

Create `%LOCALAPPDATA%\agent-notify\config.json`. Any key you leave out keeps
its default:

```json
{
  "language": "auto",
  "showResponseText": true,
  "sound": true,
  "toast": true,
  "toastWithDisplay": false,
  "dedupeSeconds": 2,
  "sources": { "cursor": false }
}
```

| Key | Meaning |
|---|---|
| `language` | `auto` (Windows display language), `en` or `ko` |
| `showResponseText` | `false` keeps reply, question and error text out of events |
| `sound` | Play the notification sound |
| `toast` | `false` shows no Windows notifications at all |
| `toastWithDisplay` | `true` shows them even while a display runs |
| `dedupeSeconds` | The same event again within this time is dropped (`0` turns this off) |
| `sources` | Set a tool to `false` to turn it off. Names are in [docs/tools.md](docs/tools.md) |

## Uninstall

- **Script:**
  `powershell -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1`.
  Add `-WhatIf` to preview. Add `-Purge` to also delete your `config.json`.
- **Plugin:** `/plugin uninstall agent-notify`.

## FAQ

<details>
<summary><b>Does it send my code or prompts anywhere?</b></summary>

No. There is no network code in it. The CI check (`tools/guard.ps1`) fails
if any appears. Your prompts are not even put into the events.
</details>

<details>
<summary><b>Why PowerShell and not an .exe?</b></summary>

So you can read exactly what runs on your PC. You would have to trust a
binary as it is. A script you can check line by line. The price is about
half a second of PowerShell start-up per event, in the background.
</details>

<details>
<summary><b>My tool is not in the list.</b></summary>

If it can run a command when the agent stops, it can probably be added.
[CONTRIBUTING.md](CONTRIBUTING.md) explains how to write an adapter. It is
one small file plus sample inputs.
</details>

<details>
<summary><b>Every notification shows up twice.</b></summary>

Two things are announcing the same event: the plugin and the script, an older
hook of your own, or the tool's built-in notifications. Keep one.
</details>

<details>
<summary><b>macOS or Linux?</b></summary>

Not supported. The scripts are Windows PowerShell and the notifications are
Windows toasts.
</details>

## Roadmap

These are ideas, not promises. Open an issue if you want one of them.

- [ ] Confirm each adapter with the real tool
- [ ] OpenCode and Amp (they need a small plugin instead of a hook command)
- [ ] Bring up the terminal window for sessions that run in a terminal
- [ ] winget or Scoop package

## Contributing

Issues and pull requests are welcome, most of all reports of how an adapter
behaves with the real tool. Read [CONTRIBUTING.md](CONTRIBUTING.md) first:
this code runs on other people's PCs, so the rules are strict. To report a
security problem, follow [SECURITY.md](SECURITY.md). Do not open an issue
for it.

## License

[MIT](LICENSE)
