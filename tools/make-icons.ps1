# Draws the project's pictures:
#   src\icons\<kind>.png           notification icons (256x256), one color
#                                  and mouth per event kind; Windows crops
#                                  them to a circle
#   .claude-plugin\icon.png        plugin icon (512x512)
#   docs\images\logo.png           the face alone, for the README header
#   docs\images\social-preview.png 1280x640, for Settings > Social preview
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\make-icons.ps1
# Keep this file "UTF-8 with BOM" (Windows PowerShell 5.1).

param(
  [string]$OutDir = (Join-Path $PSScriptRoot '..\src\icons'),
  [string]$PluginIcon = (Join-Path $PSScriptRoot '..\.claude-plugin\icon.png'),
  [string]$DocImages = (Join-Path $PSScriptRoot '..\docs\images')
)

Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

function New-Color([string]$Hex) {
  return [System.Drawing.ColorTranslator]::FromHtml($Hex)
}

function New-RoundPen($Color, [float]$Width) {
  $pen = New-Object System.Drawing.Pen $Color, $Width
  $pen.StartCap = 'Round'
  $pen.EndCap = 'Round'
  $pen.LineJoin = 'Round'
  return $pen
}

# Drawn on a 256 grid and scaled to $Size.
# $Mouth: smile | flat | small | frown    $Badge: check | ! | ? | x | none
function New-Icon([string]$Path, [string]$Bg, [string]$Mouth, [string]$Badge, [int]$Size = 256) {
  $bmp = New-Object System.Drawing.Bitmap $Size, $Size
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.TextRenderingHint = 'AntiAliasGridFit'
  $g.ScaleTransform($Size / 256.0, $Size / 256.0)
  $g.Clear((New-Color $Bg))

  $ink = New-Color '#4B3B36'
  $inkBrush = New-Object System.Drawing.SolidBrush $ink
  $white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
  $pen = New-RoundPen $ink 8

  $g.FillEllipse($inkBrush, 86, 112, 20, 24)
  $g.FillEllipse($inkBrush, 150, 112, 20, 24)
  switch ($Mouth) {
    'smile' { $g.DrawArc($pen, 106, 136, 44, 28, 20, 140) }
    'flat'  { $g.DrawLine($pen, 114, 160, 142, 160) }
    'small' { $g.DrawArc($pen, 115, 146, 26, 16, 20, 140) }
    'frown' { $g.DrawArc($pen, 108, 152, 40, 24, 200, 140) }
  }

  if ($Badge -eq 'none') {
    # plugin icon: the face alone
  } elseif ($Badge -eq 'check') {
    $g.FillEllipse($white, 162, 32, 58, 58)
    $g.DrawLines((New-RoundPen $ink 8), [System.Drawing.PointF[]]@(
      (New-Object System.Drawing.PointF(178, 62)),
      (New-Object System.Drawing.PointF(188, 72)),
      (New-Object System.Drawing.PointF(205, 51))))
  } else {
    $g.FillEllipse($white, 162, 32, 58, 58)
    $font = New-Object System.Drawing.Font('Segoe UI', 38,
      [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = 'Center'
    $fmt.LineAlignment = 'Center'
    $g.DrawString($Badge, $font, $inkBrush,
      (New-Object System.Drawing.RectangleF(162, 34, 58, 58)), $fmt)
  }

  $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose()
  $bmp.Dispose()
  Write-Output $Path
}

# One per event kind that gets a notification (src\notify.ps1).
New-Icon (Join-Path $OutDir 'done.png')     '#F2CDBB' 'smile' 'check'
New-Icon (Join-Path $OutDir 'approval.png') '#C3E2D2' 'flat'  '!'
New-Icon (Join-Path $OutDir 'question.png') '#D3CDEE' 'small' '?'
New-Icon (Join-Path $OutDir 'error.png')    '#F0C2C0' 'frown' 'x'
New-Item -ItemType Directory -Force -Path (Split-Path $PluginIcon -Parent) | Out-Null
New-Icon $PluginIcon '#F2CDBB' 'smile' 'none' 512

# The face alone, drawn on a 256 grid at the current transform.
function Add-Face($Graphics) {
  $ink = New-Color '#4B3B36'
  $inkBrush = New-Object System.Drawing.SolidBrush $ink
  $Graphics.FillEllipse((New-Object System.Drawing.SolidBrush (New-Color '#F2CDBB')), 8, 8, 240, 240)
  $Graphics.FillEllipse($inkBrush, 86, 112, 20, 24)
  $Graphics.FillEllipse($inkBrush, 150, 112, 20, 24)
  $Graphics.DrawArc((New-RoundPen $ink 8), 106, 136, 44, 28, 20, 140)
}

# Round face on a transparent background, for the README header.
function New-Logo([string]$Path, [int]$Size = 256) {
  $bmp = New-Object System.Drawing.Bitmap $Size, $Size
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.Clear([System.Drawing.Color]::Transparent)
  $g.ScaleTransform($Size / 256.0, $Size / 256.0)
  Add-Face $g
  $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose()
  $bmp.Dispose()
  Write-Output $Path
}

# 1280x640 picture for the repository's Settings > Social preview.
function New-SocialPreview([string]$Path) {
  $bmp = New-Object System.Drawing.Bitmap 1280, 640
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.TextRenderingHint = 'AntiAliasGridFit'
  $area = New-Object System.Drawing.Rectangle 0, 0, 1280, 640
  $back = New-Object System.Drawing.Drawing2D.LinearGradientBrush $area, (New-Color '#EAE5F5'), (New-Color '#F8ECE3'), 30.0
  $g.FillRectangle($back, $area)

  $g.TranslateTransform(120, 212)
  $g.ScaleTransform(0.84, 0.84)
  Add-Face $g
  $g.ResetTransform()

  $unit = [System.Drawing.GraphicsUnit]::Pixel
  $title = New-Object System.Drawing.Font('Segoe UI', 92, [System.Drawing.FontStyle]::Bold, $unit)
  $line = New-Object System.Drawing.Font('Segoe UI', 34, [System.Drawing.FontStyle]::Regular, $unit)
  $small = New-Object System.Drawing.Font('Segoe UI', 25, [System.Drawing.FontStyle]::Regular, $unit)
  $g.DrawString('agent-notify', $title, (New-Object System.Drawing.SolidBrush (New-Color '#2B2118')), 388, 178)
  $g.DrawString('Windows notifications for every AI coding agent', $line,
    (New-Object System.Drawing.SolidBrush (New-Color '#5A4E44')), 396, 304)
  $g.DrawString('Claude Code  ·  Codex  ·  Copilot  ·  Cursor  ·  Gemini CLI  ·  and more', $small,
    (New-Object System.Drawing.SolidBrush (New-Color '#A39587')), 398, 372)
  $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose()
  $bmp.Dispose()
  Write-Output $Path
}

New-Item -ItemType Directory -Force -Path $DocImages | Out-Null
New-Logo (Join-Path $DocImages 'logo.png')
New-SocialPreview (Join-Path $DocImages 'social-preview.png')
