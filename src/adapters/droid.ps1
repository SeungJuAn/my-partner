# Adapter: Factory Droid. Uses Claude Code's hook format.
# Hooks in ~/.factory: Stop, and Notification for
# permission_prompt|elicitation_dialog (docs/tools.md). Its Stop input has
# no reply text.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

. (Join-Path $PSScriptRoot '..\claude-shape.ps1')

function Convert-HookEvent($Data, [string]$EventName) {
  return (Convert-ClaudeShapeEvent $Data $EventName)
}
