# Adapter: Auggie (Augment CLI). Hooks in ~/.augment/settings.json: Stop,
# PromptSubmit, Notification (docs/tools.md). Auggie has no approval or
# question event.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

function Convert-HookEvent($Data, [string]$EventName) {
  $name = ''
  if ($Data) { $name = [string]$Data.hook_event_name }
  if (-not $name) { $name = $EventName }
  if (-not $name) { return $null }

  $hook = @{ kind = ''; text = ''; tool = ''; session = ''; cwd = ''; transcript = '' }
  if ($Data) {
    $hook.session = [string]$Data.conversation_id
    $hook.cwd = [string]$Data.cwd
    $roots = @($Data.workspace_roots)
    if (-not $hook.cwd -and $roots.Count -and $roots[0]) { $hook.cwd = [string]$roots[0] }
  }

  switch ($name) {
    'Stop' {
      switch ([string]$Data.agent_stop_cause) {
        'error' { $hook.kind = 'error' }
        'interrupted' { return $null }        # the user stopped it
        'empty_completion' { return $null }
        default { $hook.kind = 'done' }       # end_turn
      }
    }
    'PromptSubmit' {
      $hook.kind = 'working'
    }
    'Notification' {
      if ([string]$Data.notification_type -ne 'error') { return $null }
      $hook.kind = 'error'
      $hook.text = [string]$Data.notification_message
    }
    default { return $null }
  }
  return $hook
}
