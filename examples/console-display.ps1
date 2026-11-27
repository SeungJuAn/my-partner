# Example display: prints agent-notify events in the console.
# Start from this file to build your own display: a desktop pet, a tray
# icon, a light on your desk. The format is in docs/events.md.
#
# A display is any program that
#   1. holds the mutex Local\agent-notify.display while it runs, and
#   2. reads and deletes the *.json files in %LOCALAPPDATA%\agent-notify\inbox.
# While it runs, agent-notify hands events to it and shows no Windows
# notifications.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File examples\console-display.ps1
# Stop it with Ctrl+C.

$ErrorActionPreference = 'Stop'
$dataDir = Join-Path $env:LOCALAPPDATA 'agent-notify'
if ($env:AGENT_NOTIFY_HOME) { $dataDir = $env:AGENT_NOTIFY_HOME }
$inbox = Join-Path $dataDir 'inbox'
New-Item -ItemType Directory -Force -Path $inbox | Out-Null

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\agent-notify.display', [ref]$created)
if (-not $created) {
  Write-Host 'Another display is already running.'
  exit 1
}

try {
  # Events left over from before this start are stale.
  Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File | Remove-Item -Force
  Write-Host 'Waiting for events. Ctrl+C stops.'
  while ($true) {
    $files = @(Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File | Sort-Object Name)
    foreach ($f in $files) {
      $e = $null
      try {
        $e = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json
      } catch { }
      Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
      if (-not $e) { continue }
      # Everything in an event is text from outside: show it, never run it,
      # and open only the kinds of links you expect (docs/events.md).
      Write-Host ('[{0}] {1,-9} {2,-14} {3} | {4} | {5}' -f (Get-Date -Format 'HH:mm:ss'),
        $e.kind, $e.sourceLabel, $e.project, $e.title, $e.body)
    }
    Start-Sleep -Milliseconds 300
  }
} finally {
  $mutex.ReleaseMutex()
  $mutex.Dispose()
}
