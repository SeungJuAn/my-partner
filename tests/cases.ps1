# Test cases for tools\test.ps1. Each case feeds one sample hook input
# (tests\payloads) to src\notify.ps1 and says what must come out.
#   Source   adapter name                Event    -EventName, when the tool needs it
#   Payload  file in tests\payloads      Env      environment variables to set
#   Config   config.json text            Times    run it this many times in a row
#   Expect   fields the event must have ("~text" = contains); leave out for "no event"
#   Count    how many events in all      Never    text that must not appear anywhere
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

$sid = '8d1f0c2e-5b7a-4a52-9a3e-2f6f0c1d9b11'

$Cases = @(
  # --- Claude Code ---------------------------------------------------------
  @{ Name = 'claude: Stop -> done, with the start of the reply'
     Source = 'claude'; Payload = 'claude.stop.json'
     Expect = @{ v = '1'; source = 'claude'; sourceLabel = 'Claude Code'; kind = 'done'; title = 'Done'
                 body = '~Refactored the config loader'; project = 'demo'; dir = 'C:\work\demo'; session = $sid } }
  @{ Name = 'claude: session link only inside the VS Code extension'
     Source = 'claude'; Payload = 'claude.stop.json'; Env = @{ CLAUDE_CODE_ENTRYPOINT = 'claude-vscode' }
     Expect = @{ sessionLink = "vscode://anthropic.claude-code/open?session=$sid" } }
  @{ Name = 'claude: no session link in a terminal session'
     Source = 'claude'; Payload = 'claude.stop.json'
     Expect = @{ sessionLink = '' } }
  @{ Name = 'claude: a session id of the wrong shape makes no link'
     Source = 'claude'; Payload = 'claude.stop-badsession.json'; Env = @{ CLAUDE_CODE_ENTRYPOINT = 'claude-vscode' }
     Expect = @{ kind = 'done'; sessionLink = '' } }
  @{ Name = 'claude: project is CLAUDE_PROJECT_DIR, not the subfolder'
     Source = 'claude'; Payload = 'claude.stop-subfolder.json'; Env = @{ CLAUDE_PROJECT_DIR = 'C:\work\demo' }
     Expect = @{ project = 'demo'; dir = 'C:\work\demo' } }
  @{ Name = 'claude: PermissionRequest -> approval, tool name only'
     Source = 'claude'; Payload = 'claude.permission.json'
     Expect = @{ kind = 'approval'; tool = 'Bash'; body = 'Bash is waiting for approval.' }
     Never = @('SECRET123', 'deploy') }
  @{ Name = 'claude: PermissionRequest for a question is left to PreToolUse'
     Source = 'claude'; Payload = 'claude.permission-question.json' }
  @{ Name = 'claude: AskUserQuestion -> question, with the question'
     Source = 'claude'; Payload = 'claude.ask.json'
     Expect = @{ kind = 'question'; title = 'Has a question'; body = 'Which database should we use?' } }
  @{ Name = 'claude: ExitPlanMode -> question (plan), plan text not shown'
     Source = 'claude'; Payload = 'claude.plan.json'
     Expect = @{ kind = 'question'; title = 'Plan ready for review' }
     Never = @('Do this') }
  @{ Name = 'claude: PreToolUse for another tool -> nothing'
     Source = 'claude'; Payload = 'claude.pretool-bash.json' }
  @{ Name = 'claude: UserPromptSubmit -> working, prompt not included'
     Source = 'claude'; Payload = 'claude.prompt.json'
     Expect = @{ kind = 'working'; body = '' }
     Never = @('refactor the config') }
  @{ Name = 'claude: hooks run by Cursor are dropped'
     Source = 'claude'; Payload = 'claude.stop-cursor.json' }
  @{ Name = 'claude: hooks run by Devin are shown as Devin'
     Source = 'claude'; Payload = 'claude.stop.json'; Env = @{ DEVIN_PROJECT_DIR = 'C:\work\demo' }
     Expect = @{ source = 'devin'; sourceLabel = 'Devin'; kind = 'done' } }
  @{ Name = 'claude: hooks run by Continue are shown as Continue'
     Source = 'claude'; Payload = 'claude.stop.json'; Env = @{ CONTINUE_PROJECT_DIR = 'C:\work\demo'; CLAUDE_PROJECT_DIR = 'C:\work\demo' }
     Expect = @{ source = 'continue'; sourceLabel = 'Continue' } }
  @{ Name = 'claude: no input at all, event name given -> plain done'
     Source = 'claude'; Event = 'Stop'
     Expect = @{ kind = 'done'; body = 'The response is ready.' } }

  # --- Codex ---------------------------------------------------------------
  @{ Name = 'codex: Stop -> done'
     Source = 'codex'; Payload = 'codex.stop.json'
     Expect = @{ source = 'codex'; sourceLabel = 'Codex'; kind = 'done'; body = '~Added the endpoint' } }
  @{ Name = 'codex: PermissionRequest -> approval, tool name only'
     Source = 'codex'; Payload = 'codex.permission.json'
     Expect = @{ kind = 'approval'; tool = 'shell' }
     Never = @('SECRET123', 'rm -rf') }
  @{ Name = 'codex: UserPromptSubmit -> working'
     Source = 'codex'; Payload = 'codex.prompt.json'
     Expect = @{ kind = 'working' } }

  @{ Name = 'claude: StopFailure -> error, with the error text'
     Source = 'claude'; Payload = 'claude.stopfailure.json'
     Expect = @{ kind = 'error'; title = 'Stopped with an error'; body = 'API Error: Rate limit reached' } }
  @{ Name = 'claude: Notification elicitation_dialog -> question'
     Source = 'claude'; Payload = 'claude.elicitation.json'
     Expect = @{ kind = 'question'; body = '~which repository' } }

  # --- Qwen Code -----------------------------------------------------------
  @{ Name = 'qwen: Stop -> done'
     Source = 'qwen'; Payload = 'qwen.stop.json'
     Expect = @{ source = 'qwen'; sourceLabel = 'Qwen Code'; kind = 'done'; body = 'Tests are green.' } }
  @{ Name = 'qwen: Notification permission_prompt -> approval, message not shown'
     Source = 'qwen'; Payload = 'qwen.permission.json'
     Expect = @{ kind = 'approval'; body = 'Waiting for your approval.' }
     Never = @('SECRET123', 'deploy') }
  @{ Name = 'qwen: Notification idle_prompt -> nothing'
     Source = 'qwen'; Payload = 'qwen.idle.json' }
  @{ Name = 'qwen: StopFailure with no message -> error code'
     Source = 'qwen'; Payload = 'qwen.stopfailure.json'
     Expect = @{ kind = 'error'; body = '429' } }

  # --- Factory Droid -------------------------------------------------------
  @{ Name = 'droid: Stop -> done (no reply text in its input)'
     Source = 'droid'; Payload = 'droid.stop.json'
     Expect = @{ source = 'droid'; sourceLabel = 'Factory Droid'; kind = 'done'; body = 'The response is ready.' } }
  @{ Name = 'droid: Notification permission_prompt -> approval, message not shown'
     Source = 'droid'; Payload = 'droid.permission.json'
     Expect = @{ kind = 'approval' }
     Never = @('SECRET123') }
  @{ Name = 'droid: Notification elicitation_dialog -> question'
     Source = 'droid'; Payload = 'droid.elicitation.json'
     Expect = @{ kind = 'question'; body = 'Which environment?' } }

  # --- GitHub Copilot ------------------------------------------------------
  @{ Name = 'copilot: agentStop -> done'
     Source = 'copilot'; Event = 'agentStop'; Payload = 'copilot.stop.json'
     Expect = @{ source = 'copilot'; sourceLabel = 'GitHub Copilot'; kind = 'done'; session = $sid; project = 'demo'
                 transcript = 'C:\Users\me\.copilot\session-state\s.jsonl' } }
  @{ Name = 'copilot: notification permission_prompt -> approval, message not shown'
     Source = 'copilot'; Event = 'notification'; Payload = 'copilot.permission.json'
     Expect = @{ kind = 'approval' }
     Never = @('SECRET123', 'deploy') }
  @{ Name = 'copilot: notification elicitation_dialog -> question'
     Source = 'copilot'; Event = 'notification'; Payload = 'copilot.elicitation.json'
     Expect = @{ kind = 'question'; body = 'Which branch should I use?' } }
  @{ Name = 'copilot: notification about a background agent -> nothing'
     Source = 'copilot'; Event = 'notification'; Payload = 'copilot.background.json' }
  @{ Name = 'copilot: errorOccurred -> error'
     Source = 'copilot'; Event = 'errorOccurred'; Payload = 'copilot.error.json'
     Expect = @{ kind = 'error'; body = 'Model request failed' }
     Never = @('at x') }
  @{ Name = 'copilot: a recoverable error -> nothing'
     Source = 'copilot'; Event = 'errorOccurred'; Payload = 'copilot.error-recoverable.json' }

  # --- Cursor --------------------------------------------------------------
  @{ Name = 'cursor: stop (completed) -> done'
     Source = 'cursor'; Event = 'stop'; Payload = 'cursor.stop.json'
     Expect = @{ source = 'cursor'; sourceLabel = 'Cursor'; kind = 'done'; session = $sid; project = 'demo'; dir = 'C:\work\demo' } }
  @{ Name = 'cursor: stop (error) -> error'
     Source = 'cursor'; Event = 'stop'; Payload = 'cursor.stop-error.json'
     Expect = @{ kind = 'error' } }
  @{ Name = 'cursor: stop (aborted by the user) -> nothing'
     Source = 'cursor'; Event = 'stop'; Payload = 'cursor.stop-aborted.json' }
  @{ Name = 'cursor: a workspace root written as /c:/... still gives the project'
     Source = 'cursor'; Event = 'stop'; Payload = 'cursor.stop-slashroot.json'
     Expect = @{ kind = 'done'; project = 'demo' } }

  # --- Gemini CLI ----------------------------------------------------------
  @{ Name = 'gemini: AfterAgent -> done, with the reply'
     Source = 'gemini'; Payload = 'gemini.afteragent.json'
     Expect = @{ source = 'gemini'; sourceLabel = 'Gemini CLI'; kind = 'done'; body = 'Fixed two failing tests.' } }
  @{ Name = 'gemini: Notification ToolPermission -> approval, tool name only'
     Source = 'gemini'; Payload = 'gemini.permission.json'
     Expect = @{ kind = 'approval'; tool = 'Shell'; body = 'Shell is waiting for approval.' }
     Never = @('SECRET123', 'deploy') }

  # --- Cline ---------------------------------------------------------------
  @{ Name = 'cline: TaskComplete -> done, with the result'
     Source = 'cline'; Event = 'TaskComplete'; Payload = 'cline.taskcomplete.json'
     Expect = @{ source = 'cline'; sourceLabel = 'Cline'; kind = 'done'; body = 'Added the login page.'; project = 'demo' } }

  # --- Auggie --------------------------------------------------------------
  @{ Name = 'auggie: Stop (end_turn) -> done'
     Source = 'auggie'; Payload = 'auggie.stop.json'
     Expect = @{ source = 'auggie'; sourceLabel = 'Auggie'; kind = 'done'; session = 'conv-xyz789' } }
  @{ Name = 'auggie: Stop (error) -> error'
     Source = 'auggie'; Payload = 'auggie.stop-error.json'
     Expect = @{ kind = 'error' } }
  @{ Name = 'auggie: Stop (interrupted) -> nothing'
     Source = 'auggie'; Payload = 'auggie.stop-interrupted.json' }
  @{ Name = 'auggie: PromptSubmit -> working, prompt not included'
     Source = 'auggie'; Payload = 'auggie.prompt.json'
     Expect = @{ kind = 'working' }
     Never = @('Fix the tests') }
  @{ Name = 'auggie: Notification error -> error'
     Source = 'auggie'; Payload = 'auggie.notify-error.json'
     Expect = @{ kind = 'error'; body = 'Tool crashed' } }
  @{ Name = 'auggie: Notification info -> nothing'
     Source = 'auggie'; Payload = 'auggie.notify-info.json' }

  # --- Common rules --------------------------------------------------------
  @{ Name = 'common: the same event twice in a row is shown once'
     Source = 'claude'; Payload = 'claude.stop.json'; Times = 2; Count = 1 }
  @{ Name = 'common: dedupeSeconds 0 turns that off'
     Source = 'claude'; Payload = 'claude.stop.json'; Times = 2; Count = 2
     Config = '{ "language": "en", "dedupeSeconds": 0 }' }
  @{ Name = 'common: a tool turned off in config sends nothing'
     Source = 'claude'; Payload = 'claude.stop.json'
     Config = '{ "sources": { "claude": false } }' }
  @{ Name = 'common: showResponseText false keeps the reply out'
     Source = 'claude'; Payload = 'claude.stop.json'
     Config = '{ "language": "en", "showResponseText": false }'
     Expect = @{ kind = 'done'; body = 'The response is ready.' }
     Never = @('Refactored') }
  @{ Name = 'common: Korean text'
     Source = 'claude'; Payload = 'claude.permission.json'
     Config = '{ "language": "ko" }'
     Expect = @{ title = '승인이 필요해요'; body = 'Bash 실행 승인을 기다리고 있어요.' } }
  @{ Name = 'common: an unknown adapter name sends nothing'
     Source = 'nosuchtool'; Payload = 'claude.stop.json' }
  @{ Name = 'common: an adapter name that is not letters and digits sends nothing'
     Source = '..\common'; Payload = 'claude.stop.json' }
)
