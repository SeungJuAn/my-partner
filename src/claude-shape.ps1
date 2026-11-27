# Shared by the adapters of tools that use Claude Code's hook format
# (Claude Code, Codex, Qwen Code, Factory Droid): stdin JSON with
# hook_event_name, session_id, cwd, transcript_path, and per event
# last_assistant_message, tool_name, tool_input, notification_type, message.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

# Returns @{ kind; text; tool; variant; session; cwd; transcript } or $null.
function Convert-ClaudeShapeEvent($Data, [string]$EventName) {
  $name = ''
  if ($Data) { $name = [string]$Data.hook_event_name }
  if (-not $name) { $name = $EventName }
  if (-not $name) { return $null }

  $hook = @{ kind = ''; text = ''; tool = ''; variant = ''; session = ''; cwd = ''; transcript = '' }
  $tool = ''
  if ($Data) {
    $hook.session = [string]$Data.session_id
    $hook.cwd = [string]$Data.cwd
    $hook.transcript = [string]$Data.transcript_path
    $tool = [string]$Data.tool_name
  }

  switch ($name) {
    'Stop' {
      $hook.kind = 'done'
      if ($Data) { $hook.text = [string]$Data.last_assistant_message }
    }
    'StopFailure' {
      # An API error ended the turn. last_assistant_message holds the error
      # text ("API Error: Rate limit reached"); error is a code (rate_limit).
      $hook.kind = 'error'
      if ($Data) {
        $hook.text = [string]$Data.last_assistant_message
        if (-not $hook.text) { $hook.text = [string]$Data.error_details }
        if (-not $hook.text) { $hook.text = [string]$Data.error }
      }
    }
    'UserPromptSubmit' {
      $hook.kind = 'working'
    }
    'PermissionRequest' {
      # Questions and plan approval are announced by the PreToolUse hook.
      if ($tool -eq 'AskUserQuestion' -or $tool -eq 'ExitPlanMode') { return $null }
      $hook.kind = 'approval'
      $hook.tool = $tool
    }
    'PreToolUse' {
      if ($tool -eq 'ExitPlanMode') {
        $hook.kind = 'question'
        $hook.variant = 'plan'
      } elseif ($tool -eq 'AskUserQuestion') {
        $hook.kind = 'question'
        if ($Data.tool_input -and $Data.tool_input.questions) {
          $hook.text = [string]@($Data.tool_input.questions)[0].question
        }
      } else {
        return $null
      }
    }
    'Notification' {
      switch ([string]$Data.notification_type) {
        # The message of a permission prompt is not shown: it can quote the
        # command.
        'permission_prompt' { $hook.kind = 'approval' }
        'elicitation_dialog' {
          $hook.kind = 'question'
          $hook.text = [string]$Data.message
        }
        default { return $null }
      }
    }
    default { return $null }
  }
  return $hook
}
