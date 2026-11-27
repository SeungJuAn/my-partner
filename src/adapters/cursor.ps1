# Adapter: Cursor (IDE agent). Hook in ~/.cursor/hooks.json: stop
# (docs/tools.md). Cursor has no approval or question event.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

function Convert-HookEvent($Data, [string]$EventName) {
  $name = $EventName
  if (-not $name -and $Data) { $name = [string]$Data.hook_event_name }
  if ($name -ne 'stop') { return $null }

  $hook = @{ kind = 'done'; text = ''; tool = ''; session = ''; cwd = ''; transcript = '' }
  if ($Data) {
    $hook.session = [string]$Data.conversation_id
    $hook.transcript = [string]$Data.transcript_path
    $roots = @($Data.workspace_roots)
    if ($roots.Count -and $roots[0]) {
      # "/c:/proj" -> "c:/proj"
      $hook.cwd = ([string]$roots[0]) -replace '^/(?=[a-zA-Z]:)', ''
    }
    switch ([string]$Data.status) {
      'error' { $hook.kind = 'error' }
      'aborted' { return $null }   # the user stopped it
    }
  }
  return $hook
}
