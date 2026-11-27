# Adapter: Claude Code (CLI and VS Code extension).
# Hooks: Stop, StopFailure, PermissionRequest, UserPromptSubmit, and
# PreToolUse for AskUserQuestion|ExitPlanMode (docs/tools.md).
# Other tools read Claude Code's settings and run these hooks too:
#   Cursor   -> dropped here (Cursor has its own adapter; its copy of the
#               Stop hook is reported to fire twice per turn)
#   Devin    -> shown as Devin
#   Continue -> shown as Continue
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

. (Join-Path $PSScriptRoot '..\claude-shape.ps1')

function Convert-HookEvent($Data, [string]$EventName) {
  if ($Data -and $Data.PSObject.Properties['cursor_version']) { return $null }
  $hook = Convert-ClaudeShapeEvent $Data $EventName
  if (-not $hook) { return $null }

  if ($env:DEVIN_PROJECT_DIR) {
    $hook.source = 'devin'
    $hook.projectDir = $env:DEVIN_PROJECT_DIR
  } elseif ($env:CONTINUE_PROJECT_DIR) {
    $hook.source = 'continue'
    $hook.projectDir = $env:CONTINUE_PROJECT_DIR
  } elseif ($env:CLAUDE_PROJECT_DIR) {
    $hook.projectDir = $env:CLAUDE_PROJECT_DIR
  }
  return $hook
}
