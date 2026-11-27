# Shared by notify.ps1 and the adapters: where runtime files live, settings,
# UI text, which links may ever be opened, and how an event is delivered.
#   . (Join-Path $PSScriptRoot 'common.ps1')
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

# A display is any program that holds this mutex while it runs and reads the
# inbox folder (docs/events.md). While one runs, events go to it and no
# Windows notification is shown.
$AgentNotifyDisplayMutex = 'Local\agent-notify.display'

# Name shown in alerts for each adapter (src\adapters\<name>.ps1).
$AgentNotifySourceLabel = @{
  claude = 'Claude Code'
  codex = 'Codex'
  copilot = 'GitHub Copilot'
  cursor = 'Cursor'
  gemini = 'Gemini CLI'
  qwen = 'Qwen Code'
  droid = 'Factory Droid'
  cline = 'Cline'
  auggie = 'Auggie'
  devin = 'Devin'
  continue = 'Continue'
}

# The only links a notification may open. Anything else is dropped, so an
# event can never make a click start another program. No spaces or quotes
# either: those would add arguments to the program behind the link.
$AgentNotifyLinkPatterns = @(
  '^vscode://file/[^\s"]+$',
  '^vscode://anthropic\.claude-code/open\?session=[0-9a-fA-F-]{36}$',
  '^codex://threads/[0-9a-fA-F-]{36}$',
  '^cursor://file/[^\s"]+$'
)

function Test-SafeLink([string]$Link) {
  if (-not $Link) { return $false }
  foreach ($pattern in $AgentNotifyLinkPatterns) {
    if ($Link -match $pattern) { return $true }
  }
  return $false
}

function Get-SafeLink([string]$Link) {
  if (Test-SafeLink $Link) { return $Link }
  return ''
}

# Runtime files: config.json, inbox\, recent\.
# AGENT_NOTIFY_HOME overrides the folder (used by the tests).
function Get-AgentNotifyHome {
  if ($env:AGENT_NOTIFY_HOME) { return $env:AGENT_NOTIFY_HOME }
  return (Join-Path $env:LOCALAPPDATA 'agent-notify')
}

# config.json in the home folder; missing keys keep these defaults.
function Get-AgentNotifyConfig {
  $cfg = @{
    language = 'auto'          # auto | en | ko
    showResponseText = $true   # false: no response, question or error text in events
    sound = $true
    toast = $true              # false: never show Windows notifications
    toastWithDisplay = $false  # true: show them even while a display runs
    dedupeSeconds = 2          # same tool, session and kind within this time: dropped
    sources = @{}              # "<adapter>": false turns one tool off
  }
  try {
    $path = Join-Path (Get-AgentNotifyHome) 'config.json'
    if (Test-Path -LiteralPath $path) {
      $file = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) | ConvertFrom-Json
      foreach ($p in $file.PSObject.Properties) {
        if ($p.Name -eq 'sources' -and $p.Value) {
          foreach ($s in $p.Value.PSObject.Properties) {
            $cfg.sources[$s.Name] = [bool]$s.Value
          }
        } elseif ($cfg.ContainsKey($p.Name)) {
          $cfg[$p.Name] = $p.Value
        }
      }
    }
  } catch { }
  return $cfg
}

# UI text for the configured language (strings.psd1), English by default.
function Get-AgentNotifyText($Config) {
  $all = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'strings.psd1')
  $lang = [string]$Config.language
  if (-not $lang -or $lang -eq 'auto') {
    $lang = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName
  }
  if (-not $all.ContainsKey($lang)) { $lang = 'en' }
  return $all[$lang]
}

function Test-DisplayRunning {
  $m = $null
  if ([System.Threading.Mutex]::TryOpenExisting($AgentNotifyDisplayMutex, [ref]$m)) {
    $m.Dispose()
    return $true
  }
  return $false
}

# Short plain text for an alert: no code blocks, links, markup or control
# characters, at most $Max characters.
function Get-ShortText([string]$Text, [int]$Max = 140) {
  if (-not $Text) { return '' }
  $t = $Text -replace '(?s)```.*?```', ' '          # drop code blocks
  $t = $t -replace '\[([^\]]+)\]\([^)]*\)', '$1'    # [text](link) -> text
  $t = $t -replace '[`*]', ''
  $t = $t -replace '(?m)^\s*#+\s*', ''
  $t = $t -replace '[\x00-\x08\x0B\x0C\x0E-\x1F]', ''
  $t = ($t -replace '\s+', ' ').Trim()
  if ($t.Length -gt $Max) {
    $t = $t.Substring(0, $Max).TrimEnd() + '...'
  }
  return $t
}

# Nearest folder above $Dir that holds .git, or $Dir itself.
function Get-ProjectRoot([string]$Dir) {
  $d = $Dir
  for ($i = 0; $i -lt 16 -and $d; $i++) {
    if (Test-Path -LiteralPath (Join-Path $d '.git')) { return $d }
    $parent = Split-Path -Path $d -Parent
    if (-not $parent -or $parent -eq $d) { break }
    $d = $parent
  }
  return $Dir
}

# $true when the same tool, session and kind was seen within $Seconds
# (some tools fire one event twice). Otherwise remembers it and says $false.
function Test-RecentEvent([string]$Source, [string]$Session, [string]$Kind, [double]$Seconds) {
  if ($Seconds -le 0) { return $false }
  try {
    $dir = Join-Path (Get-AgentNotifyHome) 'recent'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $id = ($Session -replace '[^0-9a-zA-Z]', '')
    if ($id.Length -gt 24) { $id = $id.Substring(0, 24) }
    if (-not $id) { $id = 'none' }
    $file = Join-Path $dir ('{0}-{1}-{2}.txt' -f $Source, $Kind, $id)
    $now = [DateTime]::UtcNow
    if (Test-Path -LiteralPath $file) {
      $age = ($now - (Get-Item -LiteralPath $file).LastWriteTimeUtc).TotalSeconds
      if ($age -ge 0 -and $age -lt $Seconds) { return $true }
    }
    [IO.File]::WriteAllText($file, '')
    # Now and then, clear out marks older than a day.
    if ((Get-Random -Maximum 20) -eq 0) {
      Get-ChildItem -LiteralPath $dir -File -ErrorAction SilentlyContinue |
        Where-Object { ($now - $_.LastWriteTimeUtc).TotalHours -gt 24 } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    }
  } catch { }
  return $false
}

# Hand the event to the display as a small JSON file. It is written under a
# temporary name first, so the display never reads a half-written file.
function Send-ToDisplay($Alert) {
  $inbox = Join-Path (Get-AgentNotifyHome) 'inbox'
  New-Item -ItemType Directory -Force -Path $inbox | Out-Null
  $tmp = Join-Path $inbox ($Alert.id + '.json.tmp')
  [IO.File]::WriteAllText($tmp, (ConvertTo-Json -InputObject $Alert -Compress),
    (New-Object System.Text.UTF8Encoding $false))
  Move-Item -LiteralPath $tmp -Destination (Join-Path $inbox ($Alert.id + '.json'))
}
