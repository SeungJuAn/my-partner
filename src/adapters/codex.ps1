# Adapter: OpenAI Codex (CLI, desktop app, IDE extension).
# Hooks in ~/.codex/hooks.json: Stop, PermissionRequest, UserPromptSubmit
# (docs/tools.md). Codex uses Claude Code's input format.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

. (Join-Path $PSScriptRoot '..\claude-shape.ps1')

function Convert-HookEvent($Data, [string]$EventName) {
  return (Convert-ClaudeShapeEvent $Data $EventName)
}
