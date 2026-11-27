# Entry point for every tool's hook: turns the tool's own event into one
# common event (docs/events.md) and delivers it.
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File notify.ps1 -Source <adapter> [-EventName <name>]
# -Source     adapter name, a file in adapters\ (claude, codex, copilot, ...).
# -EventName  the tool's event name, for tools whose input does not carry it.
# The hook input (JSON) is read from stdin.
# Prints nothing and always exits 0: many tools read a hook's output or exit
# code as an instruction (docs/tools.md). A problem here must never disturb
# the agent.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

param([string]$Source = 'claude', [string]$EventName = '')

$ErrorActionPreference = 'Stop'
$PowerShellAppId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
$Kinds = @('done', 'approval', 'question', 'working', 'error')

function Read-HookInput {
  try {
    if ([Console]::IsInputRedirected) {
      $reader = New-Object System.IO.StreamReader(
        [Console]::OpenStandardInput(), [System.Text.Encoding]::UTF8)
      $raw = $reader.ReadToEnd()
      if ($raw -and $raw.Trim()) { return ($raw | ConvertFrom-Json) }
    }
  } catch { }
  return $null
}

function Get-XmlText([string]$Text) {
  return [System.Security.SecurityElement]::Escape($Text)
}

function Test-Protocol([string]$Scheme) {
  return (Test-Path -LiteralPath ("Registry::HKEY_CLASSES_ROOT\" + $Scheme))
}

# The notification is shown under the app the session belongs to, when that
# is known; otherwise under Windows PowerShell.
function Get-ToastAppId([string]$From) {
  try {
    if ($From -eq 'codex') {
      $pkg = Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction SilentlyContinue |
        Select-Object -First 1
      if ($pkg) { return $pkg.PackageFamilyName + '!App' }
    } elseif ($From -eq 'claude' -and (Test-Protocol 'vscode')) {
      return 'Microsoft.VisualStudioCode'
    }
  } catch { }
  return $PowerShellAppId
}

function Show-Toast($Alert, $Text, [bool]$Sound) {
  $icon = Join-Path $PSScriptRoot ("icons\{0}.png" -f $Alert.kind)
  $link = $Alert.openLink
  if (-not $link) { $link = $Alert.sessionLink }
  $link = Get-SafeLink $link

  $x = '<toast'
  if ($link) { $x += ' activationType="protocol" launch="' + (Get-XmlText $link) + '"' }
  $x += '><visual><binding template="ToastGeneric">' +
    '<text>' + (Get-XmlText $Alert.title) + '</text>' +
    '<text>' + (Get-XmlText $Alert.body) + '</text>' +
    '<text placement="attribution">' +
    (Get-XmlText ('{0} · {1}' -f $Alert.project, $Alert.sourceLabel)) + '</text>'
  if (Test-Path -LiteralPath $icon) {
    $x += '<image placement="appLogoOverride" hint-crop="circle" src="' +
      (Get-XmlText ('file:///' + ($icon -replace '\\', '/'))) + '"/>'
  }
  $x += '</binding></visual><actions>'
  if ($link) {
    $x += '<action content="' + (Get-XmlText $Text.Open) +
      '" activationType="protocol" arguments="' + (Get-XmlText $link) + '"/>'
  }
  $x += '<action content="' + (Get-XmlText $Text.Later) +
    '" activationType="system" arguments="dismiss"/></actions>'
  if (-not $Sound) {
    $x += '<audio silent="true"/>'
  } elseif ($Alert.kind -eq 'done') {
    $x += '<audio src="ms-winsoundevent:Notification.Default"/>'
  } else {
    $x += '<audio src="ms-winsoundevent:Notification.IM"/>'
  }
  $x += '</toast>'

  [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
  [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
  $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
  $xml.LoadXml($x)
  $toast = New-Object Windows.UI.Notifications.ToastNotification $xml
  # Same tool and session -> same tag (16 characters at most), so a newer
  # notification replaces the older one.
  $toast.Group = 'agent-notify'
  $id = ([string]$Alert.session) -replace '[^0-9a-zA-Z]', ''
  if ($id) {
    $tag = ([string]$Alert.source + '0000').Substring(0, 4) + $id
    if ($tag.Length -gt 16) { $tag = $tag.Substring(0, 16) }
    $toast.Tag = $tag
  }

  $appId = Get-ToastAppId $Alert.source
  try {
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show($toast)
  } catch {
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($PowerShellAppId).Show($toast)
  }
}

try {
  . (Join-Path $PSScriptRoot 'common.ps1')

  # The adapter name becomes a file name: letters and digits only.
  $Source = $Source.ToLower()
  if ($Source -notmatch '^[a-z0-9]{1,24}$') { exit 0 }
  $adapter = Join-Path $PSScriptRoot ("adapters\{0}.ps1" -f $Source)
  if (-not (Test-Path -LiteralPath $adapter)) { exit 0 }

  $cfg = Get-AgentNotifyConfig
  if ($cfg.sources.ContainsKey($Source) -and -not $cfg.sources[$Source]) { exit 0 }

  # The adapter turns the tool's input into
  #   @{ kind; text; tool; variant; session; cwd; projectDir; transcript; source }
  # or $null for an event that needs no alert.
  $data = Read-HookInput
  . $adapter
  $hook = Convert-HookEvent $data $EventName
  if (-not $hook) { exit 0 }
  $kind = [string]$hook.kind
  if ($Kinds -notcontains $kind) { exit 0 }
  if ($hook.source) {
    # Another tool ran this tool's hooks (docs/tools.md).
    $Source = [string]$hook.source
    if ($cfg.sources.ContainsKey($Source) -and -not $cfg.sources[$Source]) { exit 0 }
  }

  # "working" is only for displays; there is no notification for it.
  $display = Test-DisplayRunning
  if ($kind -eq 'working' -and -not $display) { exit 0 }

  $session = [string]$hook.session
  if (Test-RecentEvent $Source $session $kind ([double]$cfg.dedupeSeconds)) { exit 0 }

  # Project root: stays put when the session moves into a subfolder, so the
  # link matches the folder that is open in the editor.
  $cwd = [string]$hook.cwd
  if (-not $cwd) { $cwd = (Get-Location).Path }
  $projectDir = [string]$hook.projectDir
  if (-not $projectDir) { $projectDir = Get-ProjectRoot $cwd }
  $project = Split-Path -Path $projectDir -Leaf

  $text = Get-AgentNotifyText $cfg
  $shown = ''
  if ($cfg.showResponseText) { $shown = Get-ShortText ([string]$hook.text) }
  $tool = [string]$hook.tool
  $title = ''
  $body = ''
  switch ($kind) {
    'done' {
      $title = $text.DoneTitle
      $body = if ($shown) { $shown } else { $text.DoneBody }
    }
    'approval' {
      $title = $text.ApprovalTitle
      # Tool name only: a command or a path can hold a token or a password,
      # and notifications are visible on screen and kept in their history.
      $body = if ($tool) { $text.ApprovalBody -f $tool } else { $text.ApprovalBodyNoTool }
    }
    'question' {
      if ([string]$hook.variant -eq 'plan') {
        $title = $text.PlanTitle
        $body = $text.PlanBody
      } else {
        $title = $text.QuestionTitle
        $body = if ($shown) { $shown } else { $text.QuestionBody }
      }
    }
    'error' {
      $title = $text.ErrorTitle
      $body = if ($shown) { $shown } else { $text.ErrorBody }
    }
    'working' {
      $title = $text.WorkingTitle
    }
  }

  $openLink = ''      # opens the project folder in the editor
  $sessionLink = ''   # brings up the session itself
  $isId = $session -match '^[0-9a-fA-F-]{36}$'
  $folderPath = [Uri]::EscapeUriString(($projectDir -replace '\\', '/'))
  switch ($Source) {
    'claude' {
      if (Test-Protocol 'vscode') { $openLink = 'vscode://file/' + $folderPath }
      # Session tab of the Claude Code VS Code extension; only for sessions
      # that run inside it.
      if ($isId -and $env:CLAUDE_CODE_ENTRYPOINT -eq 'claude-vscode') {
        $sessionLink = 'vscode://anthropic.claude-code/open?session=' + $session
      }
    }
    'codex' {
      if ($isId -and (Test-Protocol 'codex')) { $sessionLink = 'codex://threads/' + $session }
    }
    'cursor' {
      if (Test-Protocol 'cursor') { $openLink = 'cursor://file/' + $folderPath }
    }
  }

  $label = $AgentNotifySourceLabel[$Source]
  if (-not $label) { $label = $Source }
  $alert = [ordered]@{
    v = 1
    id = '{0:D19}-{1}' -f [DateTime]::UtcNow.Ticks, [Guid]::NewGuid().ToString('N').Substring(0, 6)
    time = [DateTime]::UtcNow.ToString('o')
    source = $Source
    sourceLabel = $label
    kind = $kind                  # done | approval | question | working | error
    title = $title
    body = $body
    project = $project
    dir = $projectDir
    session = $session
    transcript = [string]$hook.transcript
    tool = $tool
    openLink = (Get-SafeLink $openLink)
    sessionLink = (Get-SafeLink $sessionLink)
  }

  if ($display) {
    Send-ToDisplay $alert
    if (-not $cfg.toastWithDisplay) { exit 0 }
  }
  if ($kind -ne 'working' -and $cfg.toast) {
    Show-Toast $alert $text ([bool]$cfg.sound)
  }
} catch {
  # An alert problem must never disturb the agent.
}
exit 0
