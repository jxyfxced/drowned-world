# Store picture "Day 0 -> Day 100" (row 65 part 4, B-AI 2026-12-10): starter raft left, big built raft right,
# a slanted split, huge "DAY 0" / "DAY 100" words and an arrow. Same look as tools/make-thumbnails.py (Segoe UI Black,
# dark outline, drop shadow) but in PowerShell, because brother B's PC has no Python.
# Usage: powershell -File tools/make-day0-day100.ps1 <day0.jpg> <day100.jpg> <out.jpg>
param([string]$Day0, [string]$Day100, [string]$Out)
Add-Type -AssemblyName System.Drawing
$W = 1920; $H = 1080
$img = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($img)
$g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAlias'

# Draws a shot to cover the rect (x, y, w, h), centred, clipped to $clip.
function Fill($path, $clip, $x, $w) {
  $src = [System.Drawing.Image]::FromFile($path)
  $s = [Math]::Max($w / $src.Width, $H / $src.Height)
  $dw = $src.Width * $s; $dh = $src.Height * $s
  $g.SetClip($clip)
  $g.DrawImage($src, [single]($x + ($w - $dw) / 2), [single](($H - $dh) / 2), [single]$dw, [single]$dh)
  $g.ResetClip(); $src.Dispose()
}
$slant = 120 # px the split leans
$left = New-Object System.Drawing.Drawing2D.GraphicsPath
$left.AddPolygon([System.Drawing.PointF[]]@((New-Object System.Drawing.PointF 0, 0), (New-Object System.Drawing.PointF ($W/2 + $slant), 0), (New-Object System.Drawing.PointF ($W/2 - $slant), $H), (New-Object System.Drawing.PointF 0, $H)))
$right = New-Object System.Drawing.Drawing2D.GraphicsPath
$right.AddPolygon([System.Drawing.PointF[]]@((New-Object System.Drawing.PointF ($W/2 + $slant), 0), (New-Object System.Drawing.PointF $W, 0), (New-Object System.Drawing.PointF $W, $H), (New-Object System.Drawing.PointF ($W/2 - $slant), $H)))
Fill $Day0 $left 0 ($W/2 + $slant)
Fill $Day100 $right ($W/2 - $slant) ($W/2 + $slant)
# white split line with a dark edge
$dark = [System.Drawing.Color]::FromArgb(24, 22, 40)
$g.DrawLine((New-Object System.Drawing.Pen $dark, 26), ($W/2 + $slant), 0, ($W/2 - $slant), $H)
$g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 14), ($W/2 + $slant), 0, ($W/2 - $slant), $H)

function Words($msg, $size, $cx, $y, $color) {
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $fam = New-Object System.Drawing.FontFamily 'Segoe UI Black'
  $fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = 'Center'
  $path.AddString($msg, $fam, 0, $size, (New-Object System.Drawing.PointF $cx, $y), $fmt)
  $shadow = $path.Clone(); $m = New-Object System.Drawing.Drawing2D.Matrix; $m.Translate(8, 10); $shadow.Transform($m)
  $sp = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(150, 0, 0, 0)), 26; $sp.LineJoin = 'Round'
  $g.DrawPath($sp, $shadow); $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 0, 0, 0))), $shadow)
  $op = New-Object System.Drawing.Pen $dark, 26; $op.LineJoin = 'Round'
  $g.DrawPath($op, $path); $g.FillPath((New-Object System.Drawing.SolidBrush $color), $path)
}
$white = [System.Drawing.Color]::White
$yellow = [System.Drawing.Color]::FromArgb(255, 214, 60)
$orange = [System.Drawing.Color]::FromArgb(255, 150, 50)
Words 'DAY 0' 150 480 30 $white
Words 'DAY 100' 170 1450 20 $yellow
Words 'BUILD YOUR RAFT!' 110 960 880 $orange

# arrow over the split, pointing right
$ax = 960; $ay = 520
$arrow = [System.Drawing.PointF[]]@(
  (New-Object System.Drawing.PointF ($ax - 150), ($ay - 45)), (New-Object System.Drawing.PointF ($ax + 30), ($ay - 45)),
  (New-Object System.Drawing.PointF ($ax + 30), ($ay - 110)), (New-Object System.Drawing.PointF ($ax + 170), $ay),
  (New-Object System.Drawing.PointF ($ax + 30), ($ay + 110)), (New-Object System.Drawing.PointF ($ax + 30), ($ay + 45)),
  (New-Object System.Drawing.PointF ($ax - 150), ($ay + 45)))
$ap = New-Object System.Drawing.Pen $dark, 22; $ap.LineJoin = 'Round'
$g.DrawPolygon($ap, $arrow); $g.FillPolygon((New-Object System.Drawing.SolidBrush $yellow), $arrow)

$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 92L
$img.Save($Out, $codec, $ep)
$g.Dispose(); $img.Dispose()
"saved $Out"
