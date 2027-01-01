<#
.SYNOPSIS
  Draws the fills of Flow's bars (Modules\UI\Art\Fill*.tga; the choice "Bars", Modules\UI\BarFills.lua).
.DESCRIPTION
  Each is a formula below, drawn here and nowhere else: shades of grey up to white, which the game tints with the bar's own colour. Two files a
  fill: one of 32 rows, and one of 8 rows made for bars of a few pixels, where the shadows of the first would take the colour away (the game doesn't
  shrink a picture well). Nothing differs from left to right, so any width will do and nothing has a seam.
  Another fill: three lines in All below, run this, and three lines in Modules\UI\BarFills.lua.
    powershell -ExecutionPolicy Bypass -File tools\make-bar-fills.ps1
    powershell -ExecutionPolicy Bypass -File tools\make-bar-fills.ps1 -Picture C:\somewhere\fills.png   # all side by side too, to judge by eye
#>
param([string]$Out = (Join-Path $PSScriptRoot '..\Modules\UI\Art'), [string]$Picture = '')
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.IO; using System.Drawing; using System.Drawing.Imaging; using System.Collections.Generic;
public static class Fills {
  // v: 0 at the top edge, 1 at the lower. -> 0 to 1
  delegate double Shade(double v);
  class Fill { public string Name, Label; public Shade Full, Thin; }
  static double Clamp(double a) { return Math.Max(0, Math.Min(1, a)); }
  static double Ease(double a) { a = Clamp(a); return a * a * (3 - 2 * a); }
  // A rounded edge: d from it, over a depth of e, from lo up to 1, as a quarter of a circle.
  static double Edge(double d, double e, double lo) { double u = 1 - Clamp(d / e); return lo + (1 - lo) * Math.Sqrt(1 - u * u); }
  static readonly Fill[] All = {
    new Fill { Name = "Soft", Label = "Soft edge",
      Full = v => Math.Min(Edge(v, 0.25, 0.42), Edge(1 - v, 0.30, 0.30)),
      Thin = v => v < 0.125 ? 0.80 : v > 0.875 ? 0.66 : 1 },
    new Fill { Name = "Round", Label = "Rounded",
      Full = v => { double c = 2 * v - 1, n = Math.Sqrt(Math.Max(0, 1 - c * c)); return 0.34 + 0.66 * Clamp(0.93 * n - 0.36 * c); },
      Thin = v => { double c = 2 * v - 1, n = Math.Sqrt(Math.Max(0, 1 - c * c)); return 0.62 + 0.38 * Clamp(0.93 * n - 0.36 * c); } },
    new Fill { Name = "Polished", Label = "Polished",
      Full = v => v < 0.5 ? 1 - 0.14 * Ease(v / 0.5) : 0.66 + 0.16 * (v - 0.5) / 0.5,
      Thin = v => v < 0.5 ? 1 : 0.80 },
    new Fill { Name = "Middle", Label = "Bright middle",
      Full = v => 0.56 + 0.44 * Math.Exp(-Math.Pow((v - 0.5) / 0.27, 2)),
      Thin = v => 0.78 + 0.22 * Math.Exp(-Math.Pow((v - 0.5) / 0.25, 2)) },
    new Fill { Name = "Down", Label = "Fade down",
      Full = v => 1 - 0.55 * Math.Pow(v, 1.3),
      Thin = v => 1 - 0.30 * v },
    new Fill { Name = "Pressed", Label = "Pressed in",
      Full = v => Math.Min(0.42 + 0.58 * Ease(v / 0.42), v > 0.94 ? 1 : 0.93),
      Thin = v => v < 0.125 ? 0.66 : v < 0.25 ? 0.84 : 1 },
    new Fill { Name = "Lit", Label = "Lit edge",
      Full = v => v < 0.11 ? 1 : 0.84 - 0.10 * v,
      Thin = v => v < 0.25 ? 1 : 0.84 },
  };
  static byte[] Draw(Shade s, int w, int h) {
    var g = new byte[w * h];
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) g[y * w + x] = (byte)Math.Round(255 * Clamp(s((y + 0.5) / h)));
    return g;
  }
  static void Save(string path, byte[] g, int w, int h) {
    var b = new byte[18 + 4 * w * h];
    b[2] = 2; b[12] = (byte)(w & 255); b[13] = (byte)(w >> 8); b[14] = (byte)h; b[16] = 32; b[17] = 8;
    int i = 18;
    for (int y = h - 1; y >= 0; y--) for (int x = 0; x < w; x++) { byte c = g[y * w + x]; b[i++] = c; b[i++] = c; b[i++] = c; b[i++] = 255; }   // (its lowest row first)
    File.WriteAllBytes(path, b);
  }
  // As the game draws it: each pixel a mix of the four nearest of the picture, no more.
  static double At(byte[] g, int w, int h, double u, double v) {
    double x = Math.Max(0, Math.Min(w - 1, u * w - 0.5)), y = Math.Max(0, Math.Min(h - 1, v * h - 0.5));
    int x0 = (int)x, y0 = (int)y, x1 = Math.Min(w - 1, x0 + 1), y1 = Math.Min(h - 1, y0 + 1); double fx = x - x0, fy = y - y0;
    return ((g[y0 * w + x0] * (1 - fx) + g[y0 * w + x1] * fx) * (1 - fy) + (g[y1 * w + x0] * (1 - fx) + g[y1 * w + x1] * fx) * fy) / 255;
  }
  const int THIN = 7;     // ns.bars.THIN and a half
  public static void Make(string folder, string picture) {
    var full = new List<byte[]>(); var thin = new List<byte[]>();
    foreach (var f in All) {
      var a = Draw(f.Full, 8, 32); Save(Path.Combine(folder, "Fill" + f.Name + ".tga"), a, 8, 32); full.Add(a);
      var t = Draw(f.Thin, 8, 8); Save(Path.Combine(folder, "Fill" + f.Name + "Thin.tga"), t, 8, 8); thin.Add(t);
    }
    if (picture == "") return;
    int[] highs = { 40, 20, 11, 4 }; int Z = 4, W = 110, L = 150, gap = 10;
    var tints = new[] { new[] { 0.15, 0.75, 0.25 }, new[] { 0.25, 0.50, 0.95 }, new[] { 0.85, 0.20, 0.18 } };
    int rowH = 0; foreach (int h in highs) rowH += h * Z + gap;
    var bmp = new Bitmap(L + 3 * (W * Z + gap), 26 + (All.Length + 1) * (rowH + 18));
    using (var gr = Graphics.FromImage(bmp)) using (var font = new Font("Segoe UI", 14)) using (var small = new Font("Segoe UI", 9)) {
      gr.Clear(Color.FromArgb(38, 38, 42));
      for (int k = 0; k <= All.Length; k++) {
        int y = 14 + k * (rowH + 18);
        gr.DrawString(k == 0 ? "Flat" : All[k - 1].Label, font, Brushes.White, 8, y);
        foreach (int h in highs) {
          gr.DrawString(h + " px", small, Brushes.Gray, L - 46, y + h * Z / 2 - 8);
          bool th = h < THIN;
          for (int c = 0; c < 3; c++) for (int py = 0; py < h; py++) for (int px = 0; px < W; px++) {
            double s = 1;
            if (k > 0) { var g = th ? thin[k - 1] : full[k - 1]; s = th ? At(g, 8, 8, (px + 0.5) / W, (py + 0.5) / h) : At(g, 8, 32, (px + 0.5) / W, (py + 0.5) / h); }
            using (var br = new SolidBrush(Color.FromArgb((int)(255 * s * tints[c][0]), (int)(255 * s * tints[c][1]), (int)(255 * s * tints[c][2]))))
              gr.FillRectangle(br, L + c * (W * Z + gap) + px * Z, y + py * Z, Z, Z);
          }
          y += h * Z + gap;
        }
      }
    }
    bmp.Save(picture, ImageFormat.Png);
  }
}
'@
[Fills]::Make((Resolve-Path $Out).Path, $Picture)
Write-Host "fills written to $Out"
