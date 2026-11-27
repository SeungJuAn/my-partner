<#
.SYNOPSIS
  Removes agent-notify: its hooks in every tool's settings and the installed
  scripts.

.DESCRIPTION
  Only entries that run agent-notify's notify.ps1 are removed; every other
  hook and setting stays. Each settings file is backed up first. Your
  config.json in %LOCALAPPDATA%\agent-notify is kept unless -Purge is given.
  The Claude Code plugin (if used) is removed with /plugin instead.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
  # Also delete config.json and the other runtime files.
  [switch]$Purge,
  [switch]$Yes,
  [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'agent-notify\app'),
  [string]$DataDir = $(if ($env:AGENT_NOTIFY_HOME) { $env:AGENT_NOTIFY_HOME } else { Join-Path $env:LOCALAPPDATA 'agent-notify' }),
  # Profile folder that holds the tools' settings (the tests point this at a copy).
  [string]$UserHome
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools\setup-common.ps1')

$probe = -not $UserHome
if (-not $UserHome) { $UserHome = $env:USERPROFILE }
$tools = Get-ToolTable $UserHome $InstallDir $probe
$installed = @($tools.Keys | Where-Object { Test-ToolInstalled $tools[$_] })

Write-Host ''
Write-Host 'This will:'
foreach ($name in $installed) {
  Write-Host ('  - remove the agent-notify hooks of {0} ({1})' -f $tools[$name].Label, $tools[$name].File)
}
if (-not $installed.Count) { Write-Host '  - (no agent-notify hooks found in any tool)' }
Write-Host "  - delete $InstallDir"
if ($Purge) { Write-Host "  - delete $DataDir (config.json and runtime files)" }
Write-Host ''

if (-not $WhatIfPreference -and -not $Yes) {
  $answer = Read-Host 'Continue? [y/N]'
  if ($answer -notmatch '^(y|yes)$') { Write-Host 'Cancelled.'; return }
}

foreach ($name in $installed) {
  $tool = $tools[$name]
  if ($PSCmdlet.ShouldProcess($tool.File, "Remove agent-notify hooks of $($tool.Label)")) {
    Write-Host ('{0}: {1}' -f $tool.Label, (Uninstall-Tool $tool))
  }
}

if ($InstallDir -like '*agent-notify*' -and (Test-Path -LiteralPath $InstallDir) -and
    $PSCmdlet.ShouldProcess($InstallDir, 'Delete')) {
  Remove-Item -LiteralPath $InstallDir -Recurse -Force
}

if ($Purge -and $DataDir -like '*agent-notify*' -and (Test-Path -LiteralPath $DataDir) -and
    $PSCmdlet.ShouldProcess($DataDir, 'Delete')) {
  Remove-Item -LiteralPath $DataDir -Recurse -Force
}

Write-Host 'Done.'
