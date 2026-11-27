# Tests install.ps1 and uninstall.ps1 against a made-up profile folder:
#   - every tool's settings get the hooks, and the user's own entries stay
#   - installing twice changes nothing the second time
#   - the installed commands really run, through each kind of shell the
#     tools use, and produce an event while printing nothing
#   - uninstalling gives back settings equal to the originals
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\test-install.ps1
# Nothing outside a temporary folder is touched and nothing is shown on
# screen (the test acts as a display, like tools\test.ps1).
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
. (Join-Path $PSScriptRoot 'setup-common.ps1')
$payloads = Join-Path $root 'tests\payloads'

$work = Join-Path ([IO.Path]::GetTempPath()) ('agent-notify-install-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$userHome = Join-Path $work 'home'
$installDir = Join-Path $work 'data\agent-notify\app'
$env:AGENT_NOTIFY_HOME = Join-Path $work 'data\agent-notify'
$inbox = Join-Path $env:AGENT_NOTIFY_HOME 'inbox'
New-Item -ItemType Directory -Force -Path $inbox | Out-Null
[IO.File]::WriteAllText((Join-Path $env:AGENT_NOTIFY_HOME 'config.json'), '{ "language": "en", "dedupeSeconds": 0 }')

$script:Failed = 0
$script:Checks = 0
function Assert([bool]$Condition, [string]$What) {
  $script:Checks++
  if ($Condition) {
    Write-Host "ok    $What"
  } else {
    $script:Failed++
    Write-Host "FAIL  $What"
  }
}

function Set-Text([string]$Path, [string]$Text) {
  New-Item -ItemType Directory -Force -Path (Split-Path -Path $Path -Parent) | Out-Null
  [IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding $false))
}

# Same JSON, whatever the formatting.
function Get-Canonical([string]$Path) {
  return (ConvertTo-PrettyJson (Read-JsonFile $Path))
}

function Invoke-Setup([string]$Script, [string[]]$More) {
  $list = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $root $Script),
    '-UserHome', $userHome, '-InstallDir', $installDir, '-Yes') + $More
  $out = & powershell.exe @list 2>&1
  return (@($out) -join "`n")
}

function Get-Events {
  $events = @(Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File | Sort-Object Name | ForEach-Object {
    [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json
  })
  Get-ChildItem -LiteralPath $inbox -File | Remove-Item -Force
  return ,$events
}

# --- A profile with every tool, some with settings of their own -------------
$original = [ordered]@{
  '.claude\settings.json' = '{ "env": { "X": "1" }, "hooks": { "Stop": [ { "hooks": [ { "type": "command", "command": "echo user-hook" } ] } ] }, "model": "opus" }'
  '.cursor\hooks.json' = '{ "version": 1, "hooks": { "stop": [ { "command": "echo mine" } ] } }'
  '.gemini\settings.json' = '{ "theme": "dark" }'
  '.factory\settings.json' = '{ "hooks": { "Stop": [ { "hooks": [ { "type": "command", "command": "echo factory" } ] } ] } }'
  '.augment\settings.json' = '{}'
}
foreach ($rel in $original.Keys) { Set-Text (Join-Path $userHome $rel) $original[$rel] }
foreach ($dir in '.codex', '.qwen', '.copilot', 'Documents\Cline\Hooks') {
  New-Item -ItemType Directory -Force -Path (Join-Path $userHome $dir) | Out-Null
}
Set-Text (Join-Path $userHome 'Documents\Cline\Hooks\UserPromptSubmit.ps1') "# the user's own hook`r`n'{`"cancel`":false}'`r`n"
$before = @{}
foreach ($rel in $original.Keys) { $before[$rel] = Get-Canonical (Join-Path $userHome $rel) }

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\agent-notify.display', [ref]$created)
if (-not $created) {
  Write-Host 'A display is running (it holds Local\agent-notify.display). Close it and run the tests again.'
  exit 1
}

try {
  # --- Preview changes nothing ---------------------------------------------
  [void](Invoke-Setup 'install.ps1' @('-WhatIf'))
  Assert (-not (Test-Path -LiteralPath $installDir)) 'install -WhatIf copies nothing'
  Assert ((Get-Canonical (Join-Path $userHome '.claude\settings.json')) -eq $before['.claude\settings.json']) 'install -WhatIf leaves settings alone'

  # --- Install ---------------------------------------------------------------
  $out = Invoke-Setup 'install.ps1' @()
  Assert (Test-Path -LiteralPath (Join-Path $installDir 'notify.ps1')) 'scripts copied'
  Assert (Test-Path -LiteralPath (Join-Path $installDir 'adapters\claude.ps1')) 'adapters copied'

  $tools = Get-ToolTable $userHome $installDir $false
  foreach ($name in $tools.Keys) {
    Assert (Test-ToolInstalled $tools[$name]) "$name hooks installed"
  }

  $claude = Read-JsonFile (Join-Path $userHome '.claude\settings.json')
  Assert ($claude.model -eq 'opus' -and $claude.env.X -eq '1') 'claude: other settings kept'
  Assert (@($claude.hooks.Stop).Count -eq 2 -and $claude.hooks.Stop[0].hooks[0].command -eq 'echo user-hook') 'claude: the user''s own Stop hook kept, ours added after it'
  Assert ($claude.hooks.PreToolUse[0].matcher -eq 'AskUserQuestion|ExitPlanMode') 'claude: PreToolUse limited to questions and plans'
  Assert ($claude.hooks.Stop[1].hooks[0].async -eq $true) 'claude: hooks are async'
  $cursor = Read-JsonFile (Join-Path $userHome '.cursor\hooks.json')
  Assert (@($cursor.hooks.stop).Count -eq 2 -and $cursor.hooks.stop[0].command -eq 'echo mine') 'cursor: the user''s own stop hook kept'
  $gemini = Read-JsonFile (Join-Path $userHome '.gemini\settings.json')
  Assert ($gemini.theme -eq 'dark' -and $gemini.hooks.AfterAgent) 'gemini: other settings kept'
  $copilot = Read-JsonFile (Join-Path $userHome '.copilot\hooks\agent-notify.json')
  Assert ($copilot.version -eq 1 -and $copilot.hooks.agentStop[0].powershell -like '*-EventName agentStop') 'copilot: own hooks file, event name passed'
  Assert (Test-Path -LiteralPath (Join-Path $userHome 'Documents\Cline\Hooks\UserPromptSubmit.ps1')) 'cline: the user''s own script kept'
  Assert (@(Get-ChildItem -Path $userHome -Recurse -Filter '*.agent-notify-*.bak').Count -eq $original.Count) 'a backup next to each settings file that existed'

  # --- Installing again adds nothing -----------------------------------------
  $snapshot = @{}
  Get-ChildItem -Path $userHome -Recurse -File | ForEach-Object { $snapshot[$_.FullName] = (Get-FileHash -LiteralPath $_.FullName).Hash }
  [void](Invoke-Setup 'install.ps1' @())
  $same = $true
  $now = @(Get-ChildItem -Path $userHome -Recurse -File)
  if ($now.Count -ne $snapshot.Count) { $same = $false }
  foreach ($f in $now) {
    if ($snapshot[$f.FullName] -ne (Get-FileHash -LiteralPath $f.FullName).Hash) { $same = $false }
  }
  Assert $same 'installing twice changes no file the second time'

  # --- The installed commands run and print nothing --------------------------
  # Tools that run the command through cmd.exe (or Git Bash): double quotes.
  foreach ($case in @(
      @('claude', $claude.hooks.Stop[1].hooks[0].command, 'claude.stop.json', 'done'),
      @('codex', (Read-JsonFile (Join-Path $userHome '.codex\hooks.json')).hooks.Stop[0].hooks[0].command, 'codex.stop.json', 'done'),
      @('qwen', (Read-JsonFile (Join-Path $userHome '.qwen\settings.json')).hooks.Notification[0].hooks[0].command, 'qwen.permission.json', 'approval'),
      @('droid', (Read-JsonFile (Join-Path $userHome '.factory\settings.json')).hooks.Stop[1].hooks[0].command, 'droid.stop.json', 'done'),
      @('auggie', (Read-JsonFile (Join-Path $userHome '.augment\settings.json')).hooks.Stop[0].hooks[0].command, 'auggie.stop.json', 'done'))) {
    $printed = & cmd.exe /d /c ('{0} < "{1}"' -f $case[1], (Join-Path $payloads $case[2])) 2>&1
    $events = Get-Events
    Assert ($events.Count -eq 1 -and $events[0].kind -eq $case[3] -and $events[0].source -eq $case[0] -and -not $printed -and $LASTEXITCODE -eq 0) "$($case[0]): installed command, run by cmd.exe -> $($case[3]) event, no output"
  }
  # Tools that run the command through PowerShell: single quotes.
  foreach ($case in @(
      @('cursor', $cursor.hooks.stop[1].command, 'cursor.stop.json', 'done'),
      @('copilot', $copilot.hooks.notification[0].powershell, 'copilot.permission.json', 'approval'),
      @('gemini', $gemini.hooks.AfterAgent[0].hooks[0].command, 'gemini.afteragent.json', 'done'))) {
    $text = [IO.File]::ReadAllText((Join-Path $payloads $case[2]))
    $printed = $text | & powershell.exe -NoProfile -NonInteractive -Command $case[1] 2>&1
    $events = Get-Events
    Assert ($events.Count -eq 1 -and $events[0].kind -eq $case[3] -and $events[0].source -eq $case[0] -and -not $printed -and $LASTEXITCODE -eq 0) "$($case[0]): installed command, run by PowerShell -> $($case[3]) event, no output"
  }
  # Cline runs the script file and reads the JSON it prints.
  $text = [IO.File]::ReadAllText((Join-Path $payloads 'cline.taskcomplete.json'))
  $printed = $text | & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $userHome 'Documents\Cline\Hooks\TaskComplete.ps1') 2>&1
  $events = Get-Events
  Assert ($events.Count -eq 1 -and $events[0].kind -eq 'done' -and $events[0].source -eq 'cline') 'cline: TaskComplete.ps1 -> done event'
  Assert ((@($printed) -join '').Trim() -eq '{"cancel":false}') 'cline: the script prints exactly {"cancel":false}'

  # --- Uninstall gives the originals back -----------------------------------
  [void](Invoke-Setup 'uninstall.ps1' @('-WhatIf'))
  Assert (Test-Path -LiteralPath $installDir) 'uninstall -WhatIf deletes nothing'
  [void](Invoke-Setup 'uninstall.ps1' @())
  foreach ($rel in $original.Keys) {
    Assert ((Get-Canonical (Join-Path $userHome $rel)) -eq $before[$rel]) "uninstall: $rel is back to the original"
  }
  Assert (-not (Test-Path -LiteralPath (Join-Path $userHome '.copilot\hooks\agent-notify.json'))) 'uninstall: copilot hooks file deleted'
  Assert (-not (Test-Path -LiteralPath (Join-Path $userHome 'Documents\Cline\Hooks\TaskComplete.ps1'))) 'uninstall: cline script deleted'
  Assert (Test-Path -LiteralPath (Join-Path $userHome 'Documents\Cline\Hooks\UserPromptSubmit.ps1')) 'uninstall: the user''s own cline script kept'
  Assert (-not (Test-Path -LiteralPath $installDir)) 'uninstall: scripts deleted'
  $left = $false
  foreach ($name in $tools.Keys) { if (Test-ToolInstalled $tools[$name]) { $left = $true } }
  Assert (-not $left) 'uninstall: no agent-notify hook left anywhere'

  # --- Special files ---------------------------------------------------------
  # Factory: with a hooks.json of the user's, ours go there (an event in
  # hooks.json replaces the same event in settings.json).
  Set-Text (Join-Path $userHome '.factory\hooks.json') '{ "Stop": [ { "hooks": [ { "type": "command", "command": "echo f2" } ] } ] }'
  # A settings file with comments is not plain JSON: it must be left alone.
  $jsonc = "{`n  // my comment`n  `"theme`": `"dark`"`n}`n"
  Set-Text (Join-Path $userHome '.gemini\settings.json') $jsonc
  # A Cline script of the user's with our name is not ours to replace.
  Set-Text (Join-Path $userHome 'Documents\Cline\Hooks\TaskComplete.ps1') "# mine`r`n'{`"cancel`":false}'`r`n"
  $out = Invoke-Setup 'install.ps1' @('-Target', 'droid,gemini,cline')
  $fh = Read-JsonFile (Join-Path $userHome '.factory\hooks.json')
  Assert (@($fh.Stop).Count -eq 2 -and $fh.Notification) 'droid: hooks go into an existing hooks.json'
  Assert ([IO.File]::ReadAllText((Join-Path $userHome '.gemini\settings.json')) -eq $jsonc) 'a settings file with comments is left untouched'
  Assert ($out -like '*could not read*') 'and the installer says so'
  Assert ([IO.File]::ReadAllText((Join-Path $userHome 'Documents\Cline\Hooks\TaskComplete.ps1')) -like '# mine*') 'cline: an existing script of the user''s is not replaced'
} finally {
  $mutex.ReleaseMutex()
  $mutex.Dispose()
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Failed) {
  Write-Host ('test-install: {0} of {1} failed' -f $script:Failed, $script:Checks)
  exit 1
}
Write-Host ('test-install: OK ({0} checks)' -f $script:Checks)
