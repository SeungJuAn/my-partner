# Helpers for install.ps1 / uninstall.ps1: the table of supported tools,
# JSON read/write that keeps the user's file readable, backups, and adding
# or removing agent-notify's hook entries in each tool's own format.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

# Every hook agent-notify adds runs <InstallDir>\notify.ps1, and the install
# folder is named agent-notify, so this finds them again.
$HookMarker = '*agent-notify*notify.ps1*'

# --- JSON ------------------------------------------------------------------
function ConvertTo-JsonText([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append('"')
  foreach ($c in $s.ToCharArray()) {
    switch ($c) {
      '"' { [void]$sb.Append('\"') }
      '\' { [void]$sb.Append('\\') }
      "`n" { [void]$sb.Append('\n') }
      "`r" { [void]$sb.Append('\r') }
      "`t" { [void]$sb.Append('\t') }
      "`b" { [void]$sb.Append('\b') }
      "`f" { [void]$sb.Append('\f') }
      default {
        if ([int]$c -lt 0x20) { [void]$sb.AppendFormat('\u{0:x4}', [int]$c) }
        else { [void]$sb.Append($c) }
      }
    }
  }
  [void]$sb.Append('"')
  return $sb.ToString()
}

# Two-space indented JSON. Windows PowerShell's ConvertTo-Json would reflow
# the user's file and escape characters such as < > ' as <.
function ConvertTo-PrettyJson($Value, [int]$Level = 0) {
  $inner = '  ' * ($Level + 1)
  $outer = '  ' * $Level
  if ($null -eq $Value) { return 'null' }
  if ($Value -is [bool]) { if ($Value) { return 'true' } else { return 'false' } }
  if ($Value -is [string] -or $Value -is [char]) { return (ConvertTo-JsonText ([string]$Value)) }
  if ($Value -is [double] -or $Value -is [single]) {
    return $Value.ToString('R', [Globalization.CultureInfo]::InvariantCulture)
  }
  if ($Value -is [int] -or $Value -is [long] -or $Value -is [decimal] -or
      $Value -is [int16] -or $Value -is [byte] -or $Value -is [uint32] -or $Value -is [uint64]) {
    return $Value.ToString([Globalization.CultureInfo]::InvariantCulture)
  }
  if ($Value -is [System.Collections.IDictionary]) {
    if ($Value.Count -eq 0) { return '{}' }
    $items = foreach ($k in $Value.Keys) {
      $inner + (ConvertTo-JsonText ([string]$k)) + ': ' + (ConvertTo-PrettyJson $Value[$k] ($Level + 1))
    }
    return "{`n" + ($items -join ",`n") + "`n$outer}"
  }
  if ($Value -is [System.Collections.IEnumerable]) {
    $list = @($Value)
    if ($list.Count -eq 0) { return '[]' }
    $items = foreach ($v in $list) { $inner + (ConvertTo-PrettyJson $v ($Level + 1)) }
    return "[`n" + ($items -join ",`n") + "`n$outer]"
  }
  if ($Value -is [System.Management.Automation.PSCustomObject]) {
    $props = @($Value.PSObject.Properties)
    if ($props.Count -eq 0) { return '{}' }
    $items = foreach ($p in $props) {
      $inner + (ConvertTo-JsonText $p.Name) + ': ' + (ConvertTo-PrettyJson $p.Value ($Level + 1))
    }
    return "{`n" + ($items -join ",`n") + "`n$outer}"
  }
  return (ConvertTo-JsonText ([string]$Value))
}

# $null when the file is missing; an empty object when it is empty. Throws
# when the file is not plain JSON (comments, for example): the caller then
# leaves that file alone.
function Read-JsonFile([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $raw = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
  if (-not $raw.Trim()) { return [pscustomobject]@{} }
  return ($raw | ConvertFrom-Json)
}

function Write-JsonFile([string]$Path, $Value) {
  $dir = Split-Path -Path $Path -Parent
  if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [IO.File]::WriteAllText($Path, (ConvertTo-PrettyJson $Value) + "`n",
    (New-Object System.Text.UTF8Encoding $false))
}

# Copies the file next to itself as <name>.agent-notify-<time>.bak.
function Backup-File([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  $copy = '{0}.agent-notify-{1}.bak' -f $Path, (Get-Date -Format 'yyyyMMdd-HHmmss')
  Copy-Item -LiteralPath $Path -Destination $copy
  return $copy
}

function Set-JsonProperty($Object, [string]$Name, $Value) {
  if ($Object.PSObject.Properties[$Name]) {
    $Object.$Name = $Value
  } else {
    Add-Member -InputObject $Object -NotePropertyName $Name -NotePropertyValue $Value
  }
}

# --- Hook entries ----------------------------------------------------------
# A hook entry is ours when the command it runs is agent-notify's notify.ps1.
function Test-OurHook($Hook) {
  foreach ($key in 'command', 'powershell', 'bash') {
    if ($Hook -and $Hook.PSObject.Properties[$key] -and
        [string]$Hook.$key -like $HookMarker) { return $true }
  }
  return $false
}

# Layout "nested" (Claude Code and the tools that follow it):
#   <event>: [ { matcher?, hooks: [ <hook> ] } ]
# Layout "flat" (Cursor):
#   <event>: [ <hook> ]
function Test-OurEntry($Entry, [string]$Layout) {
  if ($Layout -eq 'flat') { return (Test-OurHook $Entry) }
  foreach ($h in @($Entry.hooks)) {
    if (Test-OurHook $h) { return $true }
  }
  return $false
}

# The object that maps event names to entries: $Root.<$Key>, or $Root itself
# when $Key is empty. Created when $Create is set.
function Get-HookContainer($Root, [string]$Key, [switch]$Create) {
  if (-not $Key) { return $Root }
  if (-not $Root.PSObject.Properties[$Key] -or $null -eq $Root.$Key) {
    if (-not $Create) { return $null }
    Set-JsonProperty $Root $Key ([pscustomobject]@{})
  }
  return $Root.$Key
}

# Adds one entry per @{ Event; Matcher; Hook } to the container, skipping
# events that already have an agent-notify entry. Returns the events added.
function Add-HookEntries($Container, [object[]]$Entries, [string]$Layout) {
  $added = @()
  foreach ($e in $Entries) {
    $list = @()
    if ($Container.PSObject.Properties[$e.Event]) { $list = @($Container.($e.Event)) }
    if (@($list | Where-Object { Test-OurEntry $_ $Layout }).Count) { continue }
    if ($Layout -eq 'flat') {
      $entry = [ordered]@{}
      foreach ($k in $e.Hook.Keys) { $entry[$k] = $e.Hook[$k] }
      if ($e.Matcher) { $entry.matcher = $e.Matcher }
    } else {
      $entry = [ordered]@{}
      if ($e.Matcher) { $entry.matcher = $e.Matcher }
      $entry.hooks = @([pscustomobject]$e.Hook)
    }
    $list += [pscustomobject]$entry
    Set-JsonProperty $Container $e.Event $list
    $added += $e.Event
  }
  return $added
}

# Removes agent-notify entries; drops events left empty. Returns how many
# entries it removed.
function Remove-HookEntries($Container, [string]$Layout) {
  if (-not $Container) { return 0 }
  $removed = 0
  foreach ($p in @($Container.PSObject.Properties)) {
    if ($p.Value -isnot [System.Collections.IEnumerable] -or $p.Value -is [string]) { continue }
    $list = @($p.Value)
    $keep = @($list | Where-Object { -not (Test-OurEntry $_ $Layout) })
    $removed += $list.Count - $keep.Count
    if ($keep.Count -eq $list.Count) { continue }
    if ($keep.Count -eq 0) {
      $Container.PSObject.Properties.Remove($p.Name)
    } else {
      $Container.($p.Name) = $keep
    }
  }
  return $removed
}

# The command a tool runs for a hook. $Quote is ' for tools that run the
# command through PowerShell and " for cmd.exe and Git Bash.
function Get-HookCommand([string]$InstallDir, [string]$Source, [string]$EventName = '', [string]$Quote = '"') {
  $script = (Join-Path $InstallDir 'notify.ps1') -replace '\\', '/'
  if ($Quote -eq "'") { $script = $script -replace "'", "''" }
  $cmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File {0}{1}{0} -Source {2}' -f $Quote, $script, $Source
  if ($EventName) { $cmd += ' -EventName ' + $EventName }
  return $cmd
}

# --- Supported tools ---------------------------------------------------------
function Test-AnyPath([string[]]$Paths) {
  foreach ($p in $Paths) {
    if ($p -and (Test-Path $p)) { return $true }
  }
  return $false
}

# One entry per tool:
#   Label    name for people
#   Found    it looks installed on this PC
#   Layout   nested | flat   (JSON settings we merge into)
#            file            (a JSON file of our own)
#            script          (script files named after the event)
#   File     the settings file            HooksKey  where its event map is
#   Entries  @{ Event; Matcher; Hook }    Files     for "script": name -> text
#   Notes    printed after installing
# $UserHome is the profile folder; $Probe says whether to look for commands
# and registered apps too (off when a test points $UserHome elsewhere).
function Get-ToolTable([string]$UserHome, [string]$InstallDir, [bool]$Probe = $true) {
  $tools = [ordered]@{}
  function Find-Command([string]$Name) {
    return [bool]($Probe -and (Get-Command $Name -ErrorAction SilentlyContinue))
  }
  $ext = Join-Path $UserHome '.vscode\extensions'
  $codexHome = Join-Path $UserHome '.codex'
  $copilotHome = Join-Path $UserHome '.copilot'
  if ($Probe -and $env:CODEX_HOME) { $codexHome = $env:CODEX_HOME }
  if ($Probe -and $env:COPILOT_HOME) { $copilotHome = $env:COPILOT_HOME }

  # Claude Code: async hooks, so "working" costs nothing.
  $cmd = Get-HookCommand $InstallDir 'claude'
  $hook = { [ordered]@{ type = 'command'; command = $cmd; async = $true; timeout = 15 } }
  $tools.claude = @{
    Label = 'Claude Code'
    Found = (Test-AnyPath @((Join-Path $UserHome '.claude'), (Join-Path $ext 'anthropic.claude-code*'))) -or (Find-Command 'claude')
    Layout = 'nested'; File = (Join-Path $UserHome '.claude\settings.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'Stop'; Hook = (& $hook) },
      @{ Event = 'StopFailure'; Hook = (& $hook) },
      @{ Event = 'PermissionRequest'; Hook = (& $hook) },
      @{ Event = 'PreToolUse'; Matcher = 'AskUserQuestion|ExitPlanMode'; Hook = (& $hook) },
      @{ Event = 'Notification'; Matcher = 'elicitation_dialog'; Hook = (& $hook) },
      @{ Event = 'UserPromptSubmit'; Hook = (& $hook) }
    )
    Notes = @('Claude Code picks up the hooks in new sessions (or open /hooks once).')
  }

  $cmd = Get-HookCommand $InstallDir 'codex'
  $hook = { [ordered]@{ type = 'command'; command = $cmd; async = $true; timeout = 15 } }
  $tools.codex = @{
    Label = 'Codex'
    Found = (Test-AnyPath @($codexHome)) -or (Find-Command 'codex') -or
      [bool]($Probe -and (Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction SilentlyContinue))
    Layout = 'nested'; File = (Join-Path $codexHome 'hooks.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'Stop'; Hook = (& $hook) },
      @{ Event = 'PermissionRequest'; Hook = (& $hook) },
      @{ Event = 'UserPromptSubmit'; Hook = (& $hook) }
    )
    Notes = @(
      'Codex runs new or changed hooks only after you trust them:',
      '  desktop app: Settings > Hooks (or "Review hooks"), CLI: /hooks',
      '~/.codex/config.toml is not touched.'
    )
  }

  # Copilot: a hooks file of our own. Its camelCase input has no event name.
  $copilotHooks = [ordered]@{}
  foreach ($e in 'agentStop', 'notification', 'errorOccurred') {
    $entry = [ordered]@{ type = 'command'; powershell = (Get-HookCommand $InstallDir 'copilot' $e "'"); timeoutSec = 15 }
    if ($e -eq 'notification') { $entry.matcher = 'permission_prompt|elicitation_dialog' }
    $copilotHooks[$e] = @([pscustomobject]$entry)
  }
  $tools.copilot = @{
    Label = 'GitHub Copilot'
    Found = (Test-AnyPath @($copilotHome, (Join-Path $ext 'github.copilot*'))) -or (Find-Command 'copilot')
    Layout = 'file'; File = (Join-Path $copilotHome 'hooks\agent-notify.json')
    Content = [ordered]@{ version = 1; hooks = $copilotHooks }
    Notes = @('Copilot CLI reads hooks when it starts: restart it.')
  }

  $tools.cursor = @{
    Label = 'Cursor'
    Found = (Test-AnyPath @((Join-Path $UserHome '.cursor'))) -or
      [bool]($Probe -and (Test-Path -LiteralPath 'Registry::HKEY_CLASSES_ROOT\cursor'))
    Layout = 'flat'; File = (Join-Path $UserHome '.cursor\hooks.json'); HooksKey = 'hooks'; Version = 1
    Entries = @(
      @{ Event = 'stop'; Hook = [ordered]@{ command = (Get-HookCommand $InstallDir 'cursor' 'stop' "'"); timeout = 15 } }
    )
    Notes = @()
  }

  # Gemini waits for its hooks: only the events that need an alert.
  $cmd = Get-HookCommand $InstallDir 'gemini' '' "'"
  $hook = { [ordered]@{ type = 'command'; command = $cmd; name = 'agent-notify'; timeout = 10000 } }
  $tools.gemini = @{
    Label = 'Gemini CLI'
    Found = (Test-AnyPath @((Join-Path $UserHome '.gemini'))) -or (Find-Command 'gemini')
    Layout = 'nested'; File = (Join-Path $UserHome '.gemini\settings.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'AfterAgent'; Hook = (& $hook) },
      @{ Event = 'Notification'; Matcher = '*'; Hook = (& $hook) }
    )
    Notes = @()
  }

  $cmd = Get-HookCommand $InstallDir 'qwen'
  $hook = { [ordered]@{ type = 'command'; command = $cmd; name = 'agent-notify'; async = $true; timeout = 15 } }
  $tools.qwen = @{
    Label = 'Qwen Code'
    Found = (Test-AnyPath @((Join-Path $UserHome '.qwen'))) -or (Find-Command 'qwen')
    Layout = 'nested'; File = (Join-Path $UserHome '.qwen\settings.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'Stop'; Hook = (& $hook) },
      @{ Event = 'StopFailure'; Hook = (& $hook) },
      @{ Event = 'Notification'; Matcher = 'permission_prompt'; Hook = (& $hook) },
      @{ Event = 'UserPromptSubmit'; Hook = (& $hook) }
    )
    Notes = @()
  }

  # Factory: an event in hooks.json replaces the same event in settings.json,
  # so use hooks.json when the user already has one.
  $cmd = Get-HookCommand $InstallDir 'droid'
  $hook = { [ordered]@{ type = 'command'; command = $cmd; timeout = 15 } }
  $factoryHooks = Join-Path $UserHome '.factory\hooks.json'
  $droid = @{
    Label = 'Factory Droid'
    Found = (Test-AnyPath @((Join-Path $UserHome '.factory'))) -or (Find-Command 'droid')
    Layout = 'nested'; File = (Join-Path $UserHome '.factory\settings.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'Stop'; Hook = (& $hook) },
      @{ Event = 'Notification'; Matcher = 'permission_prompt|elicitation_dialog'; Hook = (& $hook) }
    )
    Notes = @()
  }
  if (Test-Path -LiteralPath $factoryHooks) {
    $droid.File = $factoryHooks
    $droid.HooksKey = ''
  }
  $tools.droid = $droid

  # Cline runs <Event>.ps1 from this folder and reads the JSON it prints.
  $clineDir = Join-Path $UserHome 'Documents\Cline\Hooks'
  $notifyPath = (Join-Path $InstallDir 'notify.ps1') -replace "'", "''"
  $clineScript = @(
    '# agent-notify hook for Cline (TaskComplete). uninstall.ps1 removes this file.'
    "try { & '$notifyPath' -Source cline -EventName TaskComplete | Out-Null } catch { }"
    '''{"cancel":false}'''
  ) -join "`r`n"
  $tools.cline = @{
    Label = 'Cline'
    Found = (Test-AnyPath @((Join-Path $UserHome 'Documents\Cline'), (Join-Path $ext 'saoudrizwan.claude-dev*')))
    Layout = 'script'; File = $clineDir
    Files = [ordered]@{ 'TaskComplete.ps1' = $clineScript + "`r`n" }
    Notes = @()
  }

  $cmd = Get-HookCommand $InstallDir 'auggie'
  $hook = { [ordered]@{ type = 'command'; command = $cmd; timeout = 10000 } }
  $tools.auggie = @{
    Label = 'Auggie'
    Found = (Test-AnyPath @((Join-Path $UserHome '.augment'))) -or (Find-Command 'auggie')
    Layout = 'nested'; File = (Join-Path $UserHome '.augment\settings.json'); HooksKey = 'hooks'
    Entries = @(
      @{ Event = 'Stop'; Hook = (& $hook) },
      @{ Event = 'Notification'; Hook = (& $hook) },
      @{ Event = 'PromptSubmit'; Hook = (& $hook) }
    )
    Notes = @()
  }

  return $tools
}

# What installing a tool would touch, for the plan shown to the user.
function Get-ToolPlan($Tool) {
  switch ($Tool.Layout) {
    'file' { return ('write {0}' -f $Tool.File) }
    'script' { return ('put {0} in {1}' -f (@($Tool.Files.Keys) -join ', '), $Tool.File) }
    default {
      return ('add hooks ({0}) to {1} (backup first)' -f (@($Tool.Entries | ForEach-Object { $_.Event }) -join ', '), $Tool.File)
    }
  }
}

# Installs one tool's hooks. Returns a line saying what happened.
function Install-Tool($Tool) {
  switch ($Tool.Layout) {
    'file' {
      $text = (ConvertTo-PrettyJson $Tool.Content) + "`n"
      if ((Test-Path -LiteralPath $Tool.File) -and
          [IO.File]::ReadAllText($Tool.File, [Text.Encoding]::UTF8) -eq $text) {
        return 'hooks already there.'
      }
      New-Item -ItemType Directory -Force -Path (Split-Path -Path $Tool.File -Parent) | Out-Null
      [IO.File]::WriteAllText($Tool.File, $text, (New-Object System.Text.UTF8Encoding $false))
      return ('wrote {0}.' -f $Tool.File)
    }
    'script' {
      $done = @()
      $skipped = @()
      foreach ($name in $Tool.Files.Keys) {
        $path = Join-Path $Tool.File $name
        if (Test-Path -LiteralPath $path) {
          $old = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
          if ($old -notlike $HookMarker) {
            $skipped += $name   # the user's own hook script: not ours to change
            continue
          }
        }
        New-Item -ItemType Directory -Force -Path $Tool.File | Out-Null
        # BOM: the path inside may hold non-ASCII characters.
        [IO.File]::WriteAllText($path, $Tool.Files[$name], (New-Object System.Text.UTF8Encoding $true))
        $done += $name
      }
      $line = ''
      if ($done.Count) { $line = ('wrote {0}.' -f ($done -join ', ')) }
      if ($skipped.Count) {
        $line += (' {0} already exists and is not ours: left as it is (add the call to it by hand, see docs/tools.md).' -f ($skipped -join ', '))
      }
      return $line.Trim()
    }
    default {
      $root = $null
      try { $root = Read-JsonFile $Tool.File } catch {
        return ('could not read {0} as JSON (comments?): left untouched.' -f $Tool.File)
      }
      if ($null -eq $root) { $root = [pscustomobject]@{} }
      if ($Tool.Version -and -not $root.PSObject.Properties['version']) {
        Set-JsonProperty $root 'version' $Tool.Version
      }
      $container = Get-HookContainer $root $Tool.HooksKey -Create
      $added = @(Add-HookEntries $container $Tool.Entries $Tool.Layout)
      if (-not $added.Count) { return 'hooks already there.' }
      $backup = Backup-File $Tool.File
      Write-JsonFile $Tool.File $root
      $line = ('added {0}.' -f ($added -join ', '))
      if ($backup) { $line += (' Backup: {0}' -f $backup) }
      return $line
    }
  }
}

# $true when the tool's files hold agent-notify hooks.
function Test-ToolInstalled($Tool) {
  switch ($Tool.Layout) {
    'file' { return (Test-Path -LiteralPath $Tool.File) }
    'script' {
      foreach ($name in $Tool.Files.Keys) {
        $path = Join-Path $Tool.File $name
        if ((Test-Path -LiteralPath $path) -and
            [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) -like $HookMarker) { return $true }
      }
      return $false
    }
    default {
      try {
        $root = Read-JsonFile $Tool.File
        if ($null -eq $root) { return $false }
        return ((Remove-HookEntries (Get-HookContainer $root $Tool.HooksKey) $Tool.Layout) -gt 0)
      } catch { return $false }
    }
  }
}

# Removes one tool's agent-notify hooks. Returns a line saying what happened.
function Uninstall-Tool($Tool) {
  switch ($Tool.Layout) {
    'file' {
      Remove-Item -LiteralPath $Tool.File -Force
      return ('deleted {0}.' -f $Tool.File)
    }
    'script' {
      $gone = @()
      foreach ($name in $Tool.Files.Keys) {
        $path = Join-Path $Tool.File $name
        if ((Test-Path -LiteralPath $path) -and
            [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) -like $HookMarker) {
          Remove-Item -LiteralPath $path -Force
          $gone += $name
        }
      }
      return ('deleted {0}.' -f ($gone -join ', '))
    }
    default {
      $root = Read-JsonFile $Tool.File
      $container = Get-HookContainer $root $Tool.HooksKey
      $count = Remove-HookEntries $container $Tool.Layout
      if ($Tool.HooksKey -and $container -and @($container.PSObject.Properties).Count -eq 0) {
        $root.PSObject.Properties.Remove($Tool.HooksKey)
      }
      $backup = Backup-File $Tool.File
      Write-JsonFile $Tool.File $root
      return ('removed {0} hook(s) from {1}. Backup: {2}' -f $count, $Tool.File, $backup)
    }
  }
}
