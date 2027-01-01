<#
.SYNOPSIS
  Draws the round shapes Flow cuts its pictures with and draws rings with (Modules\UI\Art\Disc16.tga to Disc256.tga; PlateSquare.lua, Q.Disc).
.DESCRIPTION
  One white disc in five sizes, since the game doesn't shrink a picture well: each is drawn at no more than its own size and no less than half.
  Its edge is soft over two of its pixels, so it's smooth at any size between, and the outermost pixels are clear.
    powershell -ExecutionPolicy Bypass -File tools\make-disc-art.ps1
#>
$out = Join-Path $PSScriptRoot '..\Modules\UI\Art'
foreach ($n in 16, 32, 64, 128, 256) {
    $b = New-Object byte[] (18 + 4 * $n * $n)
    $b[2] = 2; $b[12] = $n -band 255; $b[13] = $n -shr 8; $b[14] = $b[12]; $b[15] = $b[13]; $b[16] = 32; $b[17] = 8
    $r = $n / 2 - 1; $i = 18
    for ($y = 0; $y -lt $n; $y++) { for ($x = 0; $x -lt $n; $x++) {
        $d = [Math]::Sqrt(($x + 0.5 - $n / 2) * ($x + 0.5 - $n / 2) + ($y + 0.5 - $n / 2) * ($y + 0.5 - $n / 2))
        $t = [Math]::Max(0.0, [Math]::Min(1.0, ($r + 1 - $d) / 2))
        $b[$i] = 255; $b[$i + 1] = 255; $b[$i + 2] = 255; $b[$i + 3] = [byte][Math]::Round(255 * $t); $i += 4
    } }
    [System.IO.File]::WriteAllBytes((Join-Path $out "Disc$n.tga"), $b)
}
Write-Host "discs written to $out"
