# Adapter: Cline (VS Code extension). Cline runs script files named after
# the event; the installer puts TaskComplete.ps1 in Documents\Cline\Hooks,
# which calls notify.ps1 (docs/tools.md). The current extension does not
# call its Notification hook, so there is no approval or question event.
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

function Convert-HookEvent($Data, [string]$EventName) {
  $name = $EventName
  if (-not $name -and $Data) { $name = [string]$Data.hookName }
  if (-not $name) { return $null }

  $hook = @{ kind = ''; text = ''; tool = ''; session = ''; cwd = ''; transcript = '' }
  if ($Data) {
    $hook.session = [string]$Data.taskId
    $roots = @($Data.workspaceRoots)
    if ($roots.Count -and $roots[0]) { $hook.cwd = [string]$roots[0] }
  }

  switch ($name) {
    'TaskComplete' {
      $hook.kind = 'done'
      if ($Data -and $Data.taskComplete -and $Data.taskComplete.taskMetadata) {
        $hook.text = [string]$Data.taskComplete.taskMetadata.result
      }
    }
    'UserPromptSubmit' {
      $hook.kind = 'working'
    }
    default { return $null }
  }
  return $hook
}
