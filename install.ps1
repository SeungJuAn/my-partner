<#
.SYNOPSIS
  Installs agent-notify and connects it to the AI coding tools on this PC.

.DESCRIPTION
  1. Finds the supported tools (Claude Code, Codex, GitHub Copilot, Cursor,
     Gemini CLI, Qwen Code, Factory Droid, Cline, Auggie).
  2. Shows what it will change and asks before changing anything.
  3. Copies src\ to %LOCALAPPDATA%\agent-notify\app.
  4. Adds hook entries to each tool's own settings. Every file is backed up
     first, existing entries stay as they are, and running it again adds
     nothing twice.

  Nothing is downloaded and no administrator rights are needed.
  Run with -WhatIf first to see the changes without making them.
  Claude Code users can install the plugin instead; do not do both.
  Undo everything with uninstall.ps1.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Target claude,codex
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
  # Tools to connect, by short name (-Target claude,cursor). Default: every
  # supported tool found on this PC.
  [string[]]$Target,
  # Do not ask for confirmation.
  [switch]$Yes,
  [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'agent-notify\app'),
  # Profile folder that holds the tools' settings (the tests point this at a
  # copy). With it set, tools are looked for in that folder only.
  [string]$UserHome
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tools\setup-common.ps1')

if ($InstallDir -notlike '*agent-notify*') {
  throw "InstallDir must contain 'agent-notify' in its path (uninstall.ps1 finds the hooks by it): $InstallDir"
}
$probe = -not $UserHome
if (-not $UserHome) { $UserHome = $env:USERPROFILE }
$tools = Get-ToolTable $UserHome $InstallDir $probe

# "powershell -File" passes "claude,codex" as one string.
$Target = @($Target | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() } |
  Where-Object { $_ })
foreach ($name in $Target) {
  if (-not $tools.Contains($name)) {
    throw "Unknown -Target '$name'. Use: $(@($tools.Keys) -join ', ')."
  }
}

# --- 1. What is on this PC -------------------------------------------------
Write-Host ''
Write-Host 'agent-notify setup'
foreach ($name in $tools.Keys) {
  Write-Host ('  {0,-15}: {1}' -f $tools[$name].Label, $(if ($tools[$name].Found) { 'found' } else { 'not found' }))
}

$targets = @($Target)
if (-not $Target.Count) { $targets = @($tools.Keys | Where-Object { $tools[$_].Found }) }

# The Claude Code plugin already brings the same hooks.
$pluginDir = Join-Path $UserHome '.claude\plugins'
if ($targets -contains 'claude' -and -not $Target.Count -and (Test-Path -LiteralPath $pluginDir) -and
    (Get-ChildItem $pluginDir -Directory -Recurse -Depth 4 -Filter 'agent-notify' -ErrorAction SilentlyContinue |
      Select-Object -First 1)) {
  Write-Host '  The agent-notify Claude Code plugin is installed; leaving Claude Code to it.'
  $targets = @($targets | Where-Object { $_ -ne 'claude' })
}
if (-not $targets.Count) {
  Write-Host ''
  Write-Host "Nothing to connect. Choose with -Target ($(@($tools.Keys) -join ', '))."
  return
}

# --- 2. The plan -----------------------------------------------------------
Write-Host ''
Write-Host 'This will:'
Write-Host "  - copy the scripts to $InstallDir"
foreach ($name in $targets) {
  Write-Host ('  - {0}: {1}' -f $tools[$name].Label, (Get-ToolPlan $tools[$name]))
}
Write-Host ''

if (-not $WhatIfPreference -and -not $Yes) {
  $answer = Read-Host 'Continue? [y/N]'
  if ($answer -notmatch '^(y|yes)$') { Write-Host 'Cancelled.'; return }
}

# --- 3. Copy ---------------------------------------------------------------
if ($PSCmdlet.ShouldProcess($InstallDir, 'Copy agent-notify scripts')) {
  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  Copy-Item -Path (Join-Path $PSScriptRoot 'src\*') -Destination $InstallDir -Recurse -Force
}

# --- 4. Hooks --------------------------------------------------------------
foreach ($name in $targets) {
  $tool = $tools[$name]
  if ($PSCmdlet.ShouldProcess($tool.File, "Add agent-notify hooks for $($tool.Label)")) {
    Write-Host ('{0}: {1}' -f $tool.Label, (Install-Tool $tool))
    foreach ($note in @($tool.Notes)) { Write-Host "  $note" }
  }
}

Write-Host ''
Write-Host 'Done. Settings: %LOCALAPPDATA%\agent-notify\config.json (see README).'
Write-Host 'Which events each tool reports, and how far each was tested: docs\tools.md.'
