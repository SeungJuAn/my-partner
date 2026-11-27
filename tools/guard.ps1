# Safety check for every change (run locally and in CI):
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\guard.ps1
# Fails when a script
#   - does not parse,
#   - holds non-ASCII text without a UTF-8 BOM (Windows PowerShell 5.1 would
#     misread it),
#   - uses anything that downloads, talks to the network, or runs text as
#     code,
#   - starts a program on a line not marked "# guard: <reason>".
# A change that needs one of these deserves a careful review, not a quick
# edit of this list.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
$failures = New-Object System.Collections.ArrayList

$banned = @(
  'Invoke-WebRequest', 'Invoke-RestMethod', '\biwr\b', '\birm\b', '\bcurl\b', '\bwget\b',
  'Net\.WebClient', 'WebRequest\]', 'HttpClient', 'Net\.Sockets', 'Start-BitsTransfer',
  'DownloadString', 'DownloadFile', 'Invoke-Expression', '\biex\b', 'EncodedCommand',
  'FromBase64String', 'ScriptBlock\]::Create', 'Add-MpPreference', 'Set-ExecutionPolicy'
)

$files = Get-ChildItem -Path $root -Recurse -File -Include *.ps1, *.psd1, *.vbs |
  Where-Object { $_.FullName -notmatch '\\\.git\\' }

foreach ($f in $files) {
  $rel = $f.FullName.Substring($root.Length + 1)
  $bytes = [IO.File]::ReadAllBytes($f.FullName)
  $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
  $nonAscii = @($bytes | Where-Object { $_ -gt 0x7F }).Count -gt 0
  if ($nonAscii -and -not $hasBom -and $f.Extension -ne '.vbs') {
    [void]$failures.Add("$rel : non-ASCII text without a UTF-8 BOM")
  }

  if ($f.Extension -in @('.ps1', '.psd1')) {
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    foreach ($e in @($errors)) {
      [void]$failures.Add(('{0}:{1} : parse error: {2}' -f $rel, $e.Extent.StartLineNumber, $e.Message))
    }
  }

  # The guard itself lists the banned words.
  if ($f.FullName -eq $PSCommandPath) { continue }
  $lines = [IO.File]::ReadAllLines($f.FullName)
  for ($i = 0; $i -lt $lines.Length; $i++) {
    $line = $lines[$i]
    $code = ($line -replace '^\s*#.*$', '')
    foreach ($b in $banned) {
      if ($code -match $b) {
        [void]$failures.Add(('{0}:{1} : not allowed ({2}): {3}' -f $rel, ($i + 1), $b, $line.Trim()))
      }
    }
    if ($code -match '\bStart-Process\b' -and $line -notmatch '#\s*guard:') {
      [void]$failures.Add(('{0}:{1} : Start-Process without a "# guard:" reason: {2}' -f $rel, ($i + 1), $line.Trim()))
    }
  }
}

if ($failures.Count) {
  Write-Host ("guard: {0} problem(s)" -f $failures.Count)
  $failures | ForEach-Object { Write-Host "  $_" }
  exit 1
}
Write-Host ("guard: OK ({0} files)" -f $files.Count)
