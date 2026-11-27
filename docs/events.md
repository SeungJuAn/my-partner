# Events and displays

agent-notify turns each tool's own hook into one common event. By default it
shows the event as a Windows notification. If you want something else, such
as a desktop pet, a tray icon or a light on your desk, write a **display**:
a program that takes the events instead.

## The event

One JSON object per event, UTF-8 without BOM.

```json
{
  "v": 1,
  "id": "0638990123456789012-3fa9c1",
  "time": "2026-11-27T01:23:45.0000000Z",
  "source": "claude",
  "sourceLabel": "Claude Code",
  "kind": "done",
  "title": "Done",
  "body": "Refactored the config loader and added tests.",
  "project": "my-app",
  "dir": "C:\\work\\my-app",
  "session": "8d1f0c2e-5b7a-4a52-9a3e-2f6f0c1d9b11",
  "transcript": "C:\\Users\\me\\.claude\\projects\\...\\8d1f0c2e.jsonl",
  "tool": "",
  "openLink": "vscode://file/C:/work/my-app",
  "sessionLink": "vscode://anthropic.claude-code/open?session=8d1f0c2e-5b7a-4a52-9a3e-2f6f0c1d9b11"
}
```

| Field | Meaning |
|---|---|
| `v` | Format version. It changes only when a field is removed or changes meaning. New fields may be added at any time, so ignore fields you do not know. |
| `id` | Unique, and sorts by time. It is also the file name. |
| `time` | UTC, ISO 8601. |
| `source` | The adapter: `claude`, `codex`, `copilot`, … (see [tools.md](tools.md)). |
| `sourceLabel` | The tool's name for people: "Claude Code". |
| `kind` | One of the five kinds below. |
| `title`, `body` | Ready-to-show text in the user's language. `body` can be empty. |
| `project`, `dir` | The project folder: its name and its full path. |
| `session` | The tool's session id. Empty when the tool gives none. |
| `transcript` | Path of the session's transcript file. Empty when the tool gives none. |
| `tool` | For `approval`: the name of the tool that waits. Never the command. |
| `openLink` | A link that opens the project in its editor, or empty. |
| `sessionLink` | A link that brings up the session itself, or empty. |

### Kinds

| `kind` | When | Windows notification |
|---|---|---|
| `done` | The agent finished its reply. | yes |
| `approval` | The agent waits for permission to use a tool. | yes |
| `question` | The agent asked the user something, or has a plan to review. | yes |
| `error` | The agent stopped with an error. | yes |
| `working` | The user sent a prompt and the agent started. | no, displays only |

Not every tool can report every kind. [tools.md](tools.md) lists which tool
reports what.

## Writing a display

A display does two things:

1. It holds the named mutex `Local\agent-notify.display` for as long as it
   runs. agent-notify looks for this mutex. While it exists, events go to the
   display and no Windows notification is shown. Set `"toastWithDisplay":
   true` in `config.json` to get both.
2. It reads the `*.json` files in `%LOCALAPPDATA%\agent-notify\inbox`, oldest
   name first, and deletes each one after reading it. Files are written under
   a `.tmp` name first and then renamed, so a `.json` file is always complete.

[examples/console-display.ps1](../examples/console-display.ps1) is a complete
display in about 50 lines. Run it, then use your agent, and the events appear
in the console.

When your display starts, delete the files already in the inbox. They are
from before it ran.

### What a display can do with an event

- **Show it.** `title` and `body` are already short, plain text.
- **Know when the agent works.** A `working` event marks the start. The
  matching `done` or `error` event (same `session`) marks the end. An
  interrupted session sends no end event, so also stop after some time
  without news. `transcript` helps here: its last-write time tells you
  whether the session is still alive.
- **Bring the session up.** Open `sessionLink` if it is set, otherwise
  `openLink`.

### Safety rules for displays

An event file is plain data, but treat it as text from outside:

- Never run anything from an event. Do not pass event text to a shell.
- Open a link only if it matches a shape you expect. agent-notify writes only
  these shapes, and your display should check them again before opening:
  - `vscode://file/<path>`
  - `vscode://anthropic.claude-code/open?session=<uuid>`
  - `codex://threads/<uuid>`
  - `cursor://file/<path>`
- `body` can hold part of the agent's reply. Think about who can see your
  display. `"showResponseText": false` in `config.json` keeps reply and
  question text out of all events.
