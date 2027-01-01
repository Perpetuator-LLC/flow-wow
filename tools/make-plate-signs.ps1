<#
.SYNOPSIS
  Draws the small signs on Flow's nameplates (Modules\UI\Art): what to do with a mob (kill it, loot it, talk to it, use
  something on it), and the soft dark patch that may stand behind a level.
.DESCRIPTION
  Each sign is white with a dark edge, 64 x 64, drawn four times larger and scaled down. The add-on tints them. Plain shapes
  of Flow's own: none looks like one of the game's raid marks.
    powershell -ExecutionPolicy Bypass -File tools\make-plate-signs.ps1 [-Look folder]     (-Look: also as .png, to look at)
#>
param([string]$Look)
Add-Type -AssemblyName System.Drawing
$out = Join-Path $PSScriptRoot '..\Modules\UI\Art'
New-Item -ItemType Directory -Force $out | Out-Null
$size = 64; $n = $size * 4

function New-Path { New-Object System.Drawing.Drawing2D.GraphicsPath ([System.Drawing.Drawing2D.FillMode]::Winding) }
function Add-Poly($path, [double[]]$xy) {
    $pts = for ($i = 0; $i -lt $xy.Count; $i += 2) { New-Object System.Drawing.PointF ([single]($xy[$i] * $n)), ([single]($xy[$i + 1] * $n)) }
    $path.AddPolygon([System.Drawing.PointF[]]$pts)
}
function Add-Round($path, $x, $y, $w, $h, $r) {
    $x *= $n; $y *= $n; $w *= $n; $h *= $n; $d = 2 * $r * $n
    $path.StartFigure()
    $path.AddArc($x, $y, $d, $d, 180, 90); $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
}
function Add-Disc($path, $x, $y, $r) { $path.AddEllipse([single](($x - $r) * $n), [single](($y - $r) * $n), [single](2 * $r * $n), [single](2 * $r * $n)) }

# A list of: shapes (white, one dark edge round each) and holes (dark).
function Get-Kill {          # two crossed swords
    $list = @()
    foreach ($turn in 45, -45) {
        $p = New-Path
        Add-Poly $p @(0.5, -0.03, 0.575, 0.08, 0.575, 0.66, 0.425, 0.66, 0.425, 0.08)
        Add-Poly $p @(0.32, 0.66, 0.68, 0.66, 0.68, 0.755, 0.32, 0.755)
        Add-Poly $p @(0.45, 0.755, 0.55, 0.755, 0.55, 1.0, 0.45, 1.0)
        $m = New-Object System.Drawing.Drawing2D.Matrix
        $m.RotateAt($turn, (New-Object System.Drawing.PointF ($n / 2), ($n / 2)))
        $p.Transform($m)
        $list += , $p
    }
    return @{ shapes = $list; holes = @() }
}
function Get-Loot {          # a tied bag
    $neck = New-Path; Add-Poly $neck @(0.30, 0.08, 0.42, 0.14, 0.50, 0.08, 0.58, 0.14, 0.70, 0.08, 0.61, 0.32, 0.39, 0.32)
    $sack = New-Path
    $sack.AddClosedCurve([System.Drawing.PointF[]]@(
        (New-Object System.Drawing.PointF (0.5 * $n), (0.31 * $n)), (New-Object System.Drawing.PointF (0.76 * $n), (0.48 * $n)),
        (New-Object System.Drawing.PointF (0.87 * $n), (0.76 * $n)), (New-Object System.Drawing.PointF (0.70 * $n), (0.93 * $n)),
        (New-Object System.Drawing.PointF (0.30 * $n), (0.93 * $n)), (New-Object System.Drawing.PointF (0.13 * $n), (0.76 * $n)),
        (New-Object System.Drawing.PointF (0.24 * $n), (0.48 * $n))), 0.5)
    return @{ shapes = @($neck, $sack); holes = @() }
}
function Get-Talk {          # a speech bubble with three dots
    $p = New-Path; Add-Round $p 0.08 0.14 0.84 0.54 0.16
    Add-Poly $p @(0.24, 0.62, 0.52, 0.62, 0.24, 0.92)
    $h = New-Path; foreach ($x in 0.29, 0.5, 0.71) { Add-Disc $h $x 0.41 0.075 }
    return @{ shapes = @($p); holes = @($h) }
}
function Get-Use {           # a cog
    $p = New-Path; Add-Disc $p 0.5 0.5 0.31
    for ($i = 0; $i -lt 8; $i++) {
        $t = New-Path; Add-Poly $t @(0.41, 0.06, 0.59, 0.06, 0.62, 0.30, 0.38, 0.30)
        $m = New-Object System.Drawing.Drawing2D.Matrix
        $m.RotateAt($i * 45, (New-Object System.Drawing.PointF ($n / 2), ($n / 2)))
        $t.Transform($m); $p.AddPath($t, $false)
    }
    $h = New-Path; Add-Disc $h 0.5 0.5 0.14
    return @{ shapes = @($p); holes = @($h) }
}

function Save-Art($small, $name) {
    $bytes = New-Object System.IO.MemoryStream
    $bytes.Write([byte[]](0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, $size, 0, $size, 0, 32, 8), 0, 18)
    for ($y = $size - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $size; $x++) { $c = $small.GetPixel($x, $y); $bytes.Write([byte[]]($c.B, $c.G, $c.R, $c.A), 0, 4) }
    }
    [System.IO.File]::WriteAllBytes((Join-Path $out "$name.tga"), $bytes.ToArray())
    if ($Look) { $small.Save((Join-Path $Look "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png) }
}

foreach ($sign in @(@('SignKill', (Get-Kill)), @('SignLoot', (Get-Loot)), @('SignTalk', (Get-Talk)), @('SignUse', (Get-Use)))) {
    $big = New-Object System.Drawing.Bitmap $n, $n
    $g = [System.Drawing.Graphics]::FromImage($big); $g.SmoothingMode = 'AntiAlias'
    # (Room for the edge.)
    $g.TranslateTransform($n * 0.08, $n * 0.08); $g.ScaleTransform(0.84, 0.84)
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 8, 8, 12)), ([single]($n * 0.17)); $pen.LineJoin = 'Round'
    $white = [System.Drawing.Brushes]::White
    $dark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 8, 8, 12))
    foreach ($p in $sign[1].shapes) { $g.DrawPath($pen, $p); $g.FillPath($white, $p) }
    foreach ($p in $sign[1].holes) { $g.FillPath($dark, $p) }
    $g.Dispose()
    $small = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($small); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($big, (New-Object System.Drawing.Rectangle 0, 0, $size, $size))
    $g.Dispose()
    Save-Art $small $sign[0]
}
# The soft patch: white, darkest (tinted) in the middle, nothing left at the rim. Nowhere a line.
$soft = New-Object System.Drawing.Bitmap $size, $size
for ($y = 0; $y -lt $size; $y++) { for ($x = 0; $x -lt $size; $x++) {
    $dx = ($x + 0.5 - $size / 2) / ($size / 2 - 1); $dy = ($y + 0.5 - $size / 2) / ($size / 2 - 1)
    $r = [Math]::Min(1.0, [Math]::Sqrt($dx * $dx + $dy * $dy))
    $a = if ($r -lt 0.35) { 1.0 } else { $t = ($r - 0.35) / 0.65; 1 - $t * $t * (3 - 2 * $t) }
    $soft.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int](255 * $a), 255, 255, 255))
} }
Save-Art $soft 'Soft'
Write-Host "signs written to $out"
