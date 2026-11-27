# Writes SHA256SUMS.txt for a release: one line per shipped file, so users
# can check that what they downloaded is what was published.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\hash.ps1
# Users check with:  Get-FileHash <file> -Algorithm SHA256

$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
$shipped = @('src', 'hooks', '.claude-plugin', 'tools', 'examples', 'install.ps1', 'uninstall.ps1')

$lines = foreach ($item in $shipped) {
  $path = Join-Path $root $item
  if (-not (Test-Path -LiteralPath $path)) { continue }
  Get-ChildItem -LiteralPath $path -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne 'SHA256SUMS.txt' } |
    ForEach-Object {
      $rel = $_.FullName.Substring($root.Length + 1) -replace '\\', '/'
      '{0}  {1}' -f (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLower(), $rel
    }
}
$lines = @($lines | Sort-Object { $_.Substring(66) } -Unique)
$out = Join-Path $root 'SHA256SUMS.txt'
[IO.File]::WriteAllText($out, (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding $false))
Write-Host ('{0} files -> {1}' -f @($lines).Count, $out)
