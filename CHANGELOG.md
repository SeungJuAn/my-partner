# Changelog

All notable changes to agent-notify are listed here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-11-27

First release.

### Added

- One common event for every tool: `done`, `approval`, `question`, `error`
  and `working`. Format: `docs/events.md`.
- Adapters that turn each tool's own hook into that event:
  - Claude Code (also covers Devin and Continue, which run its hooks)
  - Codex
  - GitHub Copilot CLI
  - Cursor
  - Gemini CLI
  - Qwen Code
  - Factory Droid
  - Cline
  - Auggie

  Only the Claude Code adapter has been tested with the real tool. The
  others were written from the tools' documentation and tested with sample
  inputs. `docs/tools.md` says what each tool reports.
- Windows notifications for done, approval, question and error. A click opens
  the project in VS Code (Claude Code) or the thread in the Codex app.
- Displays: a program of your own can take the events instead of the
  notification. `examples/console-display.ps1` is a complete one.
- `install.ps1` and `uninstall.ps1`:
  - Find the supported tools, and preview every change with `-WhatIf`.
  - Back up each settings file before editing it.
  - Leave alone any settings file that is not plain JSON.
  - Remove exactly the entries they added.
- Claude Code plugin (`.claude-plugin/`, `hooks/hooks.json`).
- `config.json` settings. English and Korean text.
- Safety:
  - Hooks print nothing and always exit 0.
  - Only allowed links can be opened.
  - Approval notifications show the tool's name only.
  - The same event twice within two seconds is shown once.
  - CI runs `tools/guard.ps1`, `tools/test.ps1` and `tools/test-install.ps1`.
  - `tools/hash.ps1` writes the release hashes.

[Unreleased]: https://github.com/SeungJuAn/my-partner/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/SeungJuAn/my-partner/releases/tag/v0.1.0
