# Adapter: Qwen Code. Uses Claude Code's hook format.
# Hooks in ~/.qwen/settings.json: Stop, StopFailure, UserPromptSubmit, and
# Notification for permission_prompt (docs/tools.md).
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

. (Join-Path $PSScriptRoot '..\claude-shape.ps1')

function Convert-HookEvent($Data, [string]$EventName) {
  return (Convert-ClaudeShapeEvent $Data $EventName)
}
