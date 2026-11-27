# Adapter: GitHub Copilot CLI (and VS Code agent mode, which reads the same
# hook files). Hooks in ~/.copilot/hooks/agent-notify.json: agentStop,
# notification, errorOccurred (docs/tools.md).
# Input is camelCase and carries no event name (except notification), so
# the installer passes -EventName.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

function Convert-HookEvent($Data, [string]$EventName) {
  $name = $EventName
  if (-not $name -and $Data) { $name = [string]$Data.hook_event_name }
  if (-not $name) { return $null }

  $hook = @{ kind = ''; text = ''; tool = ''; session = ''; cwd = ''; transcript = '' }
  if ($Data) {
    $hook.session = [string]$Data.sessionId
    $hook.cwd = [string]$Data.cwd
    $hook.transcript = [string]$Data.transcriptPath
  }

  switch ($name) {
    'agentStop' {
      $hook.kind = 'done'
    }
    'notification' {
      switch ([string]$Data.notification_type) {
        # The message of a permission prompt is not shown: it can quote the
        # command.
        'permission_prompt' { $hook.kind = 'approval' }
        'elicitation_dialog' {
          $hook.kind = 'question'
          $hook.text = [string]$Data.message
        }
        default { return $null }   # background agents and shells: no alert
      }
    }
    'errorOccurred' {
      # A recoverable error is retried by the agent itself.
      if ($Data -and $Data.recoverable -eq $true) { return $null }
      $hook.kind = 'error'
      if ($Data -and $Data.error) { $hook.text = [string]$Data.error.message }
    }
    'userPromptSubmitted' {
      $hook.kind = 'working'
    }
    default { return $null }
  }
  return $hook
}
