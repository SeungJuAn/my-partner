# Tests the adapters: feeds each sample hook input in tests\payloads to
# src\notify.ps1 and checks the event that comes out.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\test.ps1
# Nothing is shown on screen: the test acts as a display (it holds the
# display mutex), so events land in a temporary inbox instead of becoming
# Windows notifications. Your own settings are not touched.
# Exit code 1 when a case fails.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
$notify = Join-Path $root 'src\notify.ps1'
$payloads = Join-Path $root 'tests\payloads'
. (Join-Path $root 'tests\cases.ps1')    # $Cases

$work = Join-Path ([IO.Path]::GetTempPath()) ('agent-notify-test-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
$inbox = Join-Path $work 'inbox'
New-Item -ItemType Directory -Force -Path $inbox | Out-Null
$env:AGENT_NOTIFY_HOME = $work

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\agent-notify.display', [ref]$created)
if (-not $created) {
  Write-Host 'A display is running (it holds Local\agent-notify.display). Close it and run the tests again.'
  exit 1
}

# Runs notify.ps1 with the payload on stdin; returns @{ Output; Exit; Events }.
function Invoke-Notify([string]$Source, [string]$EventName, [string]$PayloadFile, [hashtable]$Vars) {
  Get-ChildItem -LiteralPath $inbox -File -ErrorAction SilentlyContinue | Remove-Item -Force
  $saved = @{}
  foreach ($k in @($Vars.Keys)) {
    $saved[$k] = [Environment]::GetEnvironmentVariable($k)
    [Environment]::SetEnvironmentVariable($k, [string]$Vars[$k])
  }
  try {
    $cmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "{0}" -Source {1}' -f $notify, $Source
    if ($EventName) { $cmd += ' -EventName ' + $EventName }
    if ($PayloadFile) { $cmd += ' < "{0}"' -f (Join-Path $payloads $PayloadFile) } else { $cmd += ' < NUL' }
    $output = & cmd.exe /d /c $cmd 2>&1
    $exit = $LASTEXITCODE
  } finally {
    foreach ($k in @($saved.Keys)) { [Environment]::SetEnvironmentVariable($k, $saved[$k]) }
  }
  $events = @(Get-ChildItem -LiteralPath $inbox -Filter '*.json' -File | Sort-Object Name | ForEach-Object {
    [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json
  })
  return @{ Output = (@($output) -join "`n"); Exit = $exit; Events = $events }
}

$failed = 0
$n = 0
try {
  # Environment the cases start from: nothing set by a real session.
  $clean = @{
    CLAUDE_PROJECT_DIR = ''; CLAUDE_CODE_ENTRYPOINT = ''
    DEVIN_PROJECT_DIR = ''; CONTINUE_PROJECT_DIR = ''
  }
  foreach ($case in $Cases) {
    $n++
    $envVars = @{}
    foreach ($k in $clean.Keys) { $envVars[$k] = $clean[$k] }
    if ($case.Env) { foreach ($k in $case.Env.Keys) { $envVars[$k] = $case.Env[$k] } }
    # English text unless the case sets its own config.
    $config = '{ "language": "en" }'
    if ($case.Config) { $config = $case.Config }
    [IO.File]::WriteAllText((Join-Path $work 'config.json'), $config, (New-Object System.Text.UTF8Encoding $false))
    Remove-Item -LiteralPath (Join-Path $work 'recent') -Recurse -Force -ErrorAction SilentlyContinue

    $times = 1
    if ($case.Times) { $times = [int]$case.Times }
    $r = $null
    $all = @()
    for ($i = 0; $i -lt $times; $i++) {
      $r = Invoke-Notify $case.Source ([string]$case.Event) ([string]$case.Payload) $envVars
      $all += $r.Events
      if ($i -lt $times - 1) { Start-Sleep -Milliseconds 200 }
    }

    $problems = @()
    if ($r.Output) { $problems += "printed: $($r.Output)" }
    if ($r.Exit -ne 0) { $problems += "exit code $($r.Exit)" }
    # $case['Count']: a hashtable's own .Count is its number of keys.
    $want = 0
    if ($case.ContainsKey('Count')) { $want = [int]$case['Count'] } elseif ($case.Expect) { $want = 1 }
    if ($all.Count -ne $want) {
      $problems += "events: $($all.Count), expected $want"
    } elseif ($case.Expect) {
      $e = $all[0]
      foreach ($k in $case.Expect.Keys) {
        $got = [string]$e.$k
        $exp = [string]$case.Expect[$k]
        if ($exp.StartsWith('~')) {
          if ($got -notlike ('*' + $exp.Substring(1) + '*')) { $problems += "$k = '$got', expected to contain '$($exp.Substring(1))'" }
        } elseif ($got -ne $exp) {
          $problems += "$k = '$got', expected '$exp'"
        }
      }
      foreach ($k in @($case.Never)) {
        if ($k -and ((ConvertTo-Json $e -Compress) -like ('*' + $k + '*'))) { $problems += "leaked '$k'" }
      }
    }
    if ($problems.Count) {
      $failed++
      Write-Host ('FAIL  {0}' -f $case.Name)
      $problems | ForEach-Object { Write-Host "        $_" }
    } else {
      Write-Host ('ok    {0}' -f $case.Name)
    }
  }
} finally {
  $mutex.ReleaseMutex()
  $mutex.Dispose()
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($failed) {
  Write-Host ('test: {0} of {1} failed' -f $failed, $n)
  exit 1
}
Write-Host ('test: OK ({0} cases)' -f $n)
