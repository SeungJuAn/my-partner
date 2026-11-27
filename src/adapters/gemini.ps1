# Adapter: Gemini CLI. Hooks in ~/.gemini/settings.json: AfterAgent and
# Notification (docs/tools.md). Gemini waits for its hooks and reads both
# stdout and stderr, so nothing may be printed.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

function Convert-HookEvent($Data, [string]$EventName) {
  $name = ''
  if ($Data) { $name = [string]$Data.hook_event_name }
  if (-not $name) { $name = $EventName }
  if (-not $name) { return $null }

  $hook = @{ kind = ''; text = ''; tool = ''; session = ''; cwd = ''; transcript = '' }
  if ($Data) {
    $hook.session = [string]$Data.session_id
    $hook.cwd = [string]$Data.cwd
    $hook.transcript = [string]$Data.transcript_path
  }

  switch ($name) {
    'AfterAgent' {
      $hook.kind = 'done'
      if ($Data) { $hook.text = [string]$Data.prompt_response }
    }
    'Notification' {
      if ([string]$Data.notification_type -ne 'ToolPermission') { return $null }
      $hook.kind = 'approval'
      # The tool's display name ("Shell"), never the command.
      if ($Data.details) {
        $hook.tool = [string]$Data.details.toolDisplayName
        if (-not $hook.tool) { $hook.tool = [string]$Data.details.title }
      }
    }
    'BeforeAgent' {
      $hook.kind = 'working'
    }
    default { return $null }
  }
  return $hook
}
