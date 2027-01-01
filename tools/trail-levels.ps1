<#
  Flow's trail levels, tried offline: which trails cross on the map but not in the world (a bridge over a road, a tunnel).
  It runs Flow's own rule (Modules\Nav\TrailLevels.lua, the very file the game runs) on your saved walks and draws it.

    powershell -ExecutionPolicy Bypass -File tools\trail-levels.ps1 -Cont 0 -Center "1600,290" -Size 640     (the Undercity)
    powershell -ExecutionPolicy Bypass -File tools\trail-levels.ps1 -Cont 1 -Sheet                            (every one found)

  With a place: three pictures side by side: your walks as walked, the trail network as the world map drew it until now, and
  the same with the second way of each such crossing in its colour. -Sheet: each crossing found, close up: the more walked way
  yellow, the other blue. It prints every one with its reasons; * those in the picture.
  It needs luacheck.exe (see lint.ps1), which is a Lua as well. A continent takes a few seconds.
#>
param(
    [int]$Cont = 1,
    [string]$Center = "",       # "x,y" in world yards (Flow's wx, wy); north is up
    [double]$Size = 640,        # yards across a picture
    [switch]$Sheet,
    [int]$Px = 700,
    [string]$Out = "$env:TEMP\flow-traillevels.png",
    [string]$File = ""
)
$ErrorActionPreference = "Stop"
. "$PSScriptRoot\Common.ps1"
if (-not $File) {
    $wow = Find-WowDir
    $File = Join-Path $wow "WTF\Account\$(Find-WowAccount $wow)\SavedVariables\Flow.lua"
}
$exe = $env:FLOW_LUACHECK
if (-not $exe) { $c = Get-Command luacheck -ErrorAction SilentlyContinue; if ($c) { $exe = $c.Source } }
if (-not $exe) { $exe = Join-Path $env:USERPROFILE "tools\luacheck\luacheck.exe" }
if (-not (Test-Path $exe)) { "luacheck.exe not found: see tools\lint.ps1"; exit 1 }
$work = Join-Path $env:TEMP ("flow-traillevels-" + $PID)
New-Item -ItemType Directory -Force $work | Out-Null
"return 1" | Out-File -Encoding ascii (Join-Path $work "a.lua")
$env:TL_SAVED = $File; $env:TL_ROOT = Split-Path $PSScriptRoot; $env:TL_CONT = $Cont; $env:TL_OUT = Join-Path $work "out.tsv"
$env:TL_SHEET = $(if ($Sheet) { "1" } else { "" }); $env:TL_CX = ""; $env:TL_CY = ""; $env:TL_SIZE = ""
if ($Center) { $c = $Center.Split(","); $env:TL_CX = $c[0].Trim(); $env:TL_CY = $c[1].Trim() }
if ($Center -or -not $Sheet) { $env:TL_SIZE = [string]$Size }
Push-Location $work
& $exe a.lua --config "$PSScriptRoot\trail-levels.lua" --no-cache | Where-Object { $_ -and $_ -notmatch "^(Checking|Total)" }
Pop-Location
if (-not (Test-Path $env:TL_OUT)) { exit 1 }
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.IO; using System.Linq; using System.Drawing; using System.Drawing.Drawing2D; using System.Globalization;
public static class TrailSheet {
  public static void Draw(string from, string to, int cols, int px) {
    var C = CultureInfo.InvariantCulture; var all = File.ReadAllLines(from); int n = all.Count(l => l.StartsWith("P\t")); if (n == 0) return;
    cols = Math.Min(cols, n); int rows = (n + cols - 1) / cols, at = -1; double cx = 0, cy = 0, size = 1, k = 1; float ox = 0, oy = 0;
    using (var b = new Bitmap(cols * (px + 6), rows * (px + 6))) using (var g = Graphics.FromImage(b)) {
      g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Color.Black);
      Func<string, string, PointF> P = (x, y) => new PointF(ox + (float)((cy + size / 2 - double.Parse(y, C)) * k), oy + (float)((cx + size / 2 - double.Parse(x, C)) * k));
      Func<string, int, int> X = (c, i) => Convert.ToInt32(c.Substring(i, 2), 16);
      Func<string, Color> H = c => Color.FromArgb(X(c, 6), X(c, 0), X(c, 2), X(c, 4));
      foreach (var l in all) { var f = l.Split('\t');
        if (f[0] == "P") { at++; cx = double.Parse(f[1], C); cy = double.Parse(f[2], C); size = double.Parse(f[3], C); k = px / size; ox = (at % cols) * (px + 6); oy = (at / cols) * (px + 6);
          g.ResetClip(); g.SetClip(new RectangleF(ox, oy, px, px)); g.Clear(Color.FromArgb(40, 42, 38)); g.DrawString(f[4], new Font("Arial", 11), Brushes.White, ox + 4, oy + 4); }
        else if (f[0] == "L") { using (var p = new Pen(H(f[5]), float.Parse(f[6], C))) g.DrawLine(p, P(f[1], f[2]), P(f[3], f[4])); }
        else if (f[0] == "C") { var a = P(f[1], f[2]); float r = (float)(double.Parse(f[3], C) * k); using (var p = new Pen(H(f[4]), 1f)) g.DrawEllipse(p, a.X - r, a.Y - r, 2 * r, 2 * r); } }
      b.Save(to, System.Drawing.Imaging.ImageFormat.Png); } }
}
"@
[TrailSheet]::Draw($env:TL_OUT, $Out, $(if ($Sheet) { 5 } else { 3 }), $(if ($Sheet) { 300 } else { $Px }))
Remove-Item -Recurse -Force $work
"PICTURE $Out"
