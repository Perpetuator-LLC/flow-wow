<#
.SYNOPSIS
  Writes Modules/Nav/BossSpotData.lua: where each dungeon boss stands on the game's own dungeon pictures, as numbers
  only, from a local copy of EzWoW Dungeon Route Guide (GPL 3; notice in THIRD_PARTY.md). The copy is read as text,
  never run, copied or committed. Build time only; nothing here runs in the game.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\flow-boss-spots.ps1 -Guide <folder> -Commit <sha> [-Out file] [-Root path]

  -Guide   a folder with the guide's MinimapData.lua and DungeonData.lua
  -Commit  the commit of the guide they are from, for the header
  Exit code 0 = written, 1 = something in the guide or below doesn't fit (nothing written), 2 = could not run.

.HOW A SPOT GETS FROM THE GUIDE'S DRAWING TO THE GAME'S PICTURE
  1. The guide gives a boss as a pixel on one of its pages. A page is a top-down drawing, north up, so
         world x = X0 - (down) / scale        world y = Y0 - (right) / scale
     Most pages carry these numbers. For those that don't they are in $pages below, found by laying the game's own
     minimap pieces over the page (each piece's place in the world is in the game's files): "pieces" is how many
     agreed, "off" how far apart they were, in pixels of the page.
  2. The game's picture of a floor covers a rectangle of the world ($floors). Read from the game client's UiMapAssignment
     table, build 4.4.2.60895, which has these same pictures: all twelve files of each floor have the same numbers in both.
     Blackrock Spire's floor 7 isn't in that table; it is drawn to the rectangle of the other six (its walls line up).
  3. Check: the game's pictures have skulls painted on them where its bosses stand ($painted, measured on the pictures).
     The run prints, floor by floor, how far each boss is from the nearest one.
  A page without a line in $use gives no spots.
#>
param([string]$Guide, [string]$Commit, [string]$Out, [string]$Root)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture

# Left out, whole:
#   scholo          the game's pictures are of another Scholomance (the rebuilt one): the rooms don't match the building.
#   gnomer f5, zf's outside, and every new dungeon of WoW: Forever: the game has no picture of them.

# page | picture | floor | bosses of that page on another floor (creature=floor)
$use = @'
rfc/main          | Ragefire               | 1 |
wc/main           | WailingCaverns         | 1 |
dm/mines          | TheDeadmines           | 1 | 1763=2
dm/cove           | TheDeadmines           | 2 |
sfk/entrance      | ShadowfangKeep         | 1 |
sfk/hall          | ShadowfangKeep         | 2 |
sfk/upper         | ShadowfangKeep         | 1 | 3887=2 4279=7
sfk/tower         | ShadowfangKeep         | 4 |
sfk/top           | ShadowfangKeep         | 6 |
bfd/pool          | BlackfathomDeeps       | 1 |
bfd/sanctum       | BlackfathomDeeps       | 2 | 4830=3
stocks/main       | TheStockade            | 1 |
gnomer/f1         | Gnomeregan             | 1 |
gnomer/f2         | Gnomeregan             | 2 |
gnomer/f3         | Gnomeregan             | 3 | 6235=2
gnomer/f4         | Gnomeregan             | 4 |
rfk/main          | RazorfenKraul          | 1 |
smgy/main         | ScarletMonastery       | 1 |
smgy/atone        | ScarletMonastery       | 1 |
smgy/crypt        | ScarletMonastery       | 1 |
smlib/main        | ScarletMonastery       | 2 |
smarm/main        | ScarletMonastery       | 3 |
smcath/main       | ScarletMonastery       | 4 |
rfd/main          | RazorfenDowns          | 1 |
ulda/keepers      | Uldaman                | 1 | 2748=2
ulda/seat         | Uldaman                | 2 |
zf/main           | ZulFarrak              | 0 |
stratlive/main    | Stratholme             | 1 |
stratlive/bastion | Stratholme             | 1 |
stratud/main      | Stratholme             | 2 |
stratud/slaughter | Stratholme             | 2 |
mara/main         | Maraudon               | 1 | 12225=2 12203=2 13601=2 12201=2 13596=2
st/f2             | TheTempleOfAtalHakkar  | 1 |
st/f4             | TheTempleOfAtalHakkar  | 1 |
brd/main          | BlackrockDepths        | 2 | 9025=1 9018=1 9319=1 9024=1 9056=1 9017=1 9016=1
lbrs/f3           | BlackrockSpire         | 3 | 10584=4 9217=4 9218=4 9219=4
lbrs/f4           | BlackrockSpire         | 2 | 9237=1 9596=4
lbrs/f5           | BlackrockSpire         | 5 | 9236=2 9568=6
ubrs/f1           | BlackrockSpire         | 7 |
ubrs/f2           | BlackrockSpire         | 7 |
dmwest/f1         | DireMaul               | 2 |
dmwest/f2         | DireMaul               | 4 |
dmwest/f3         | DireMaul               | 3 |
dmnorth/f1        | DireMaul               | 1 |
dmnorth/f2        | DireMaul               | 1 |
dmnorth/f3        | DireMaul               | 1 |
dmnorth/f4        | DireMaul               | 1 |
dmeast/f2         | DireMaul               | 6 |
dmeast/f3         | DireMaul               | 5 |
dmeast/f4         | DireMaul               | 6 |
onyxia/main       | OnyxiasLair            | 1 |
'@

# Pages the guide gives no world numbers for: page | X0 | Y0 | pixels a yard | pieces | off
$pages = @'
sfk/entrance      | -166.42 | 2324.53  | 2       | 5  | 0.33
sfk/hall          | -166.25 | 2315.05  | 2       | 5  | 0.34
sfk/upper         | -94.02  | 2338.59  | 2       | 11 | 0.35
sfk/tower         | -66.71  | 2211.45  | 2       | 13 | 0.54
sfk/top           | -60.90  | 2211.86  | 2       | 11 | 0.42
gnomer/f1         | -200.85 | 243.70   | 2       | 20 | 0.44
gnomer/f2         | -353.55 | 394.60   | 2       | 19 | 0.36
gnomer/f3         | -413.35 | 756.15   | 2       | 45 | 0.41
gnomer/f4         | -442.35 | 756.10   | 2       | 23 | 0.86
smgy/atone        | 1812.20 | 1211.83  | 2       | 6  | 0.30
zf/main           | 1987.56 | 1375.01  | 0.95992 | 47 | 0.14
stratlive/main    | 3929.28 | -2789.48 | 0.95982 | 46 | 0.43
stratlive/bastion | 3667.36 | -2928.25 | 2       | 3  | 0.17
stratud/main      | 4287.50 | -3183.33 | 0.96    | 47 | 0.00
stratud/slaughter | 4059.79 | -3324.42 | 1       | 1  | 0.00
mara/main         | 1169.02 | 293.37   | 0.89648 | 73 | 0.43
st/f2             | -277.85 | 202.95   | 2       | 30 | 0.50
st/f4             | -245.15 | 324.10   | 2       | 52 | 0.63
brd/main          | 1487.13 | 265.73   | 0.97053 | 62 | 0.55
lbrs/f3           | 166.96  | 126.14   | 1.65368 | 24 | 0.54
lbrs/f4           | 166.83  | 126.14   | 1.65377 | 18 | 0.52
lbrs/f5           | 334.51  | 126.14   | 1.65378 | 34 | 0.53
ubrs/f1           | 239.18  | 126.15   | 1.65356 | 25 | 0.53
ubrs/f2           | 334.51  | 126.14   | 1.65378 | 34 | 0.53
'@

# What a picture covers: picture | floor | lowest x | lowest y | highest x | highest y (yards of the world)
$floors = @'
BlackfathomDeeps       | 1 | -677.15 | -381.30 | -87.67 | 502.92
BlackfathomDeeps       | 2 | -927.15 | -581.30 | -337.67 | 302.92
BlackfathomDeeps       | 3 | -877.15 | -281.30 | -687.67 | 2.93
BlackrockDepths        | 1 | 248.64 | -884.72 | 1186.68 | 522.34
BlackrockDepths        | 2 | 495.30 | -934.72 | 1500.01 | 572.34
BlackrockSpire         | 1 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 2 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 3 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 4 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 5 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 6 | -286.83 | -876.25 | 304.40 | 10.59
BlackrockSpire         | 7 | -286.83 | -876.25 | 304.40 | 10.59
DireMaul               | 1 | 200.00 | -387.50 | 1050.00 | 887.50
DireMaul               | 2 | -150.00 | 125.00 | 200.00 | 650.00
DireMaul               | 3 | -150.00 | 231.25 | 175.00 | 718.75
DireMaul               | 4 | -250.00 | 325.00 | 250.00 | 1075.00
DireMaul               | 5 | -281.67 | -900.00 | 251.67 | -100.00
DireMaul               | 6 | -200.00 | -862.50 | 450.00 | 112.50
Gnomeregan             | 1 | -694.00 | -277.77 | -180.89 | 491.90
Gnomeregan             | 2 | -714.00 | -77.77 | -200.89 | 691.90
Gnomeregan             | 3 | -967.33 | -127.77 | -387.55 | 741.90
Gnomeregan             | 4 | -937.33 | 73.00 | -357.55 | 942.67
Maraudon               | 1 | 550.00 | -827.50 | 1200.00 | 147.50
Maraudon               | 2 | -208.33 | -1158.75 | 883.33 | 478.75
OnyxiasLair            | 1 | -223.83 | -371.73 | 98.25 | 111.38
Ragefire               | 1 | -452.95 | -285.99 | 39.62 | 452.87
RazorfenDowns          | 1 | 2209.85 | 570.89 | 2682.55 | 1279.94
RazorfenKraul          | 1 | 1858.68 | 1322.47 | 2349.64 | 2058.92
ScarletMonastery       | 1 | 1616.86 | 947.99 | 2030.18 | 1567.97
ScarletMonastery       | 2 | 93.91 | -482.46 | 307.37 | -162.27
ScarletMonastery       | 3 | 1600.64 | -562.42 | 2009.10 | 50.27
ScarletMonastery       | 4 | 812.42 | 1040.69 | 1281.29 | 1743.99
ShadowfangKeep         | 1 | -319.88 | 2003.77 | -84.93 | 2356.20
ShadowfangKeep         | 2 | -303.21 | 2147.56 | -161.60 | 2359.98
ShadowfangKeep         | 3 | -193.22 | 2103.77 | -91.60 | 2256.20
ShadowfangKeep         | 4 | -193.21 | 2103.77 | -91.59 | 2256.20
ShadowfangKeep         | 5 | -193.21 | 2103.77 | -91.59 | 2256.20
ShadowfangKeep         | 6 | -182.55 | 2080.77 | -50.26 | 2279.20
ShadowfangKeep         | 7 | -278.22 | 2023.77 | -96.60 | 2296.20
Stratholme             | 1 | 3338.97 | -3617.68 | 3809.45 | -2911.96
Stratholme             | 2 | 3498.97 | -3967.68 | 4169.45 | -2961.96
TheDeadmines           | 1 | -337.51 | -796.62 | 35.33 | -237.36
TheDeadmines           | 2 | -267.51 | -1016.62 | 65.33 | -517.36
TheStockade            | 1 | -31.47 | -188.33 | 220.63 | 189.82
TheTempleOfAtalHakkar  | 1 | -718.52 | -252.27 | -255.17 | 442.76
Uldaman                | 1 | -391.47 | -248.55 | 204.31 | 645.12
Uldaman                | 2 | -57.77 | 52.55 | 270.61 | 545.12
WailingCaverns         | 1 | -410.15 | -375.95 | 214.17 | 560.53
ZulFarrak              | 0 | 1129.17 | 241.67 | 2052.08 | 1625.00
'@

# The skulls painted on the pictures: picture | floor | x,y in pixels of 1002 x 668
$painted = @'
BlackfathomDeeps       | 1 | 113,265 544,380 329,403
BlackfathomDeeps       | 2 | 859,577 528,547
BlackfathomDeeps       | 3 | 589,203
BlackrockDepths        | 1 | 256,353 476,616 635,139 566,207 561,447
BlackrockDepths        | 2 | 540,324 364,433 536,164 366,553 498,424 917,78 596,439 803,77
BlackrockSpire         | 1 | 524,366
BlackrockSpire         | 2 | 555,464 619,495
BlackrockSpire         | 3 | 386,393
BlackrockSpire         | 4 | 454,369
BlackrockSpire         | 5 | 541,565 380,559
BlackrockSpire         | 6 | 576,405
BlackrockSpire         | 7 | 644,209 487,170 349,333
DireMaul               | 0 | 318,177 695,505 610,456 264,382 496,521 319,333
DireMaul               | 1 | 318,177 695,505 610,456 264,382 496,521 319,333
DireMaul               | 2 | 333,356 208,522
DireMaul               | 3 | 338,298
DireMaul               | 4 | 349,383 622,155
DireMaul               | 5 | 439,318
DireMaul               | 6 | 565,191 537,476 577,494
Gnomeregan             | 1 | 775,445
Gnomeregan             | 2 | 242,454 759,310
Gnomeregan             | 3 | 432,587
Gnomeregan             | 4 | 313,197
Maraudon               | 1 | 505,349 378,474 359,67 163,227
Maraudon               | 2 | 259,525 413,545 412,327 245,92
OnyxiasLair            | 1 | 674,206
Ragefire               | 1 | 343,545 696,432 408,385 541,196
RazorfenDowns          | 1 | 346,445 592,227 444,403 859,312
RazorfenKraul          | 1 | 574,206 79,455 218,206 807,345 875,277
ScarletMonastery       | 1 | 722,398 243,375
ScarletMonastery       | 2 | 294,563 835,497
ScarletMonastery       | 3 | 787,72
ScarletMonastery       | 4 | 490,185 492,111 555,167
ShadowfangKeep         | 1 | 668,482 279,401
ShadowfangKeep         | 2 | 303,513
ShadowfangKeep         | 4 | 544,358
ShadowfangKeep         | 6 | 683,223 561,418
ShadowfangKeep         | 7 | 598,552
Stratholme             | 1 | 204,547 41,340 298,272 736,135 604,217 272,500 494,121
Stratholme             | 2 | 391,136 572,308 452,133 568,104 746,309 677,144
TheDeadmines           | 1 | 504,578 364,410
TheDeadmines           | 2 | 606,250 123,506 606,300
TheStockade            | 1 | 501,142 784,305 217,176
TheTempleOfAtalHakkar  | 1 | 241,304 761,304 666,585 499,580
Uldaman                | 1 | 266,217 370,493 289,401 475,295 586,615 533,484 220,173
Uldaman                | 2 | 553,338
WailingCaverns         | 1 | 159,379 307,288 620,494 344,92 616,358 552,311 386,235 190,266
ZulFarrak              | 0 | 442,117 294,113 644,184 528,176 313,274 423,224
'@

# Spots taken from the picture's own skull: creature | picture | floor | x,y
#   The Beast: the guide's spot is in the front room of The Furnace, 100 pixels from the skull painted in the back room,
#   the only boss that room has. Kept as a rough one.
$fromPicture = @'
10430 | BlackrockSpire | 7 | 644,209
'@

# Looked at on the picture itself, and no good: the spot is in no room it draws (creatures of Wailing Caverns: Lord
# Pythas, Skum, Deviate Faerie Dragon). No spot is better than a wrong one.
$drop = 3670, 3674, 5912
# Rough whatever the source says. Houndmaster Grebmar: two floors lie over each other there, and the lower one,
# where the building's height puts them, draws no room at the spot.
$loose = 9319

$CLOSE = 30    # a spot that isn't from the game's spawn data counts as sure with a painted skull this near (pixels)
$SAME = 16      # two spots of one boss nearer than this are one

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
// Reads a Lua table written out as text (strings, numbers, true/false/nil, tables). Nothing is run.
public class LuaTable {
    public Dictionary<string, object> Map = new Dictionary<string, object>();
    public List<object> List = new List<object>();
    public object this[string k] { get { object v; return Map.TryGetValue(k, out v) ? v : null; } }
    public LuaTable T(string k) { return this[k] as LuaTable; }
    public string S(string k) { object v = this[k]; return v == null ? null : v.ToString(); }
    public double N(int i) { return i < List.Count && List[i] is double ? (double)List[i] : double.NaN; }
}
public class LuaText {
    string s; int p;
    public static LuaTable After(string text, string mark) {
        int at = text.IndexOf(mark, StringComparison.Ordinal);
        if (at < 0) throw new Exception("no '" + mark + "' in the file");
        var r = new LuaText { s = text, p = at + mark.Length };
        r.Skip();
        return (LuaTable)r.Value();
    }
    Exception Bad(string why) {
        int line = 1; for (int i = 0; i < p && i < s.Length; i++) if (s[i] == '\n') line++;
        return new Exception(why + " at line " + line);
    }
    void Skip() {
        while (p < s.Length) {
            if (char.IsWhiteSpace(s[p])) p++;
            else if (s[p] == '-' && p + 1 < s.Length && s[p + 1] == '-') {
                if (p + 3 < s.Length && s[p + 2] == '[' && s[p + 3] == '[') { int e = s.IndexOf("]]", p); if (e < 0) throw Bad("open comment"); p = e + 2; }
                else while (p < s.Length && s[p] != '\n') p++;
            } else break;
        }
    }
    string Word() { int b = p; while (p < s.Length && (char.IsLetterOrDigit(s[p]) || s[p] == '_')) p++; return s.Substring(b, p - b); }
    string Str() {
        char q = s[p++]; var o = new StringBuilder();
        while (s[p] != q) {
            if (s[p] == '\\') { p++; char c = s[p++]; o.Append(c == 'n' ? '\n' : c == 't' ? '\t' : c); }
            else o.Append(s[p++]);
        }
        p++; return o.ToString();
    }
    object Value() {
        Skip(); char c = s[p];
        if (c == '{') return Table();
        if (c == '"' || c == '\'') return Str();
        if (c == '-' || c == '.' || char.IsDigit(c)) {
            int b = p; p++;
            while (p < s.Length && (char.IsDigit(s[p]) || s[p] == '.' || s[p] == 'e' || s[p] == 'E' || ((s[p] == '-' || s[p] == '+') && (s[p - 1] == 'e' || s[p - 1] == 'E')))) p++;
            return double.Parse(s.Substring(b, p - b), CultureInfo.InvariantCulture);
        }
        string w = Word();
        if (w == "true") return true; if (w == "false") return false; if (w == "nil") return null;
        throw Bad("not a plain value: '" + w + c + "'");
    }
    LuaTable Table() {
        var t = new LuaTable(); p++;
        while (true) {
            Skip();
            if (s[p] == '}') { p++; return t; }
            if (s[p] == '[') {
                p++; object k = Value(); Skip(); if (s[p] != ']') throw Bad("no ]"); p++; Skip(); if (s[p] != '=') throw Bad("no ="); p++;
                t.Map[Convert.ToString(k, CultureInfo.InvariantCulture)] = Value();
            } else {
                int b = p; string w = char.IsLetter(s[p]) || s[p] == '_' ? Word() : ""; Skip();
                if (w != "" && s[p] == '=') { p++; t.Map[w] = Value(); } else { p = b; t.List.Add(Value()); }
            }
            Skip();
            if (s[p] == ',' || s[p] == ';') p++; else if (s[p] != '}') throw Bad("no , or }");
        }
    }
}
'@

function Rows($text) { foreach ($l in $text -split "`r?`n") { if ($l.Trim()) { , @($l.Split('|') | ForEach-Object { $_.Trim() }) } } }
function Num($s) { [double]::Parse($s, $inv) }
function Text($n, $f) { $n.ToString($f, $inv) }

if (-not $Root) { $Root = Join-Path $PSScriptRoot '..' }
if (-not $Guide -or -not $Commit) { Write-Output 'flow-boss-spots: -Guide <folder> and -Commit <sha> are needed'; exit 2 }
foreach ($n in 'MinimapData.lua', 'DungeonData.lua') {
    if (-not (Test-Path -LiteralPath (Join-Path $Guide $n))) { Write-Output "flow-boss-spots: no $n in '$Guide'"; exit 2 }
}
if (-not $Out) { $Out = Join-Path $Root 'Modules\Nav\BossSpotData.lua' }

$lootText = [IO.File]::ReadAllText((Join-Path $Root 'Modules\Nav\BossLootData.lua'))
$known = @{}
foreach ($m in [regex]::Matches($lootText, 'npcs = \{([^}]*)\}')) { foreach ($n in $m.Groups[1].Value -split ',') { if ($n -match '\d+') { $known[[int]$Matches[0]] = $true } } }

$utf = [Text.Encoding]::UTF8
$maps = [LuaText]::After([IO.File]::ReadAllText((Join-Path $Guide 'MinimapData.lua'), $utf), 'local maps=')
$dungeons = [LuaText]::After([IO.File]::ReadAllText((Join-Path $Guide 'DungeonData.lua'), $utf), 'ns.Dungeons =')

$bounds = @{}; foreach ($r in Rows $floors) { $bounds["$($r[0]) $($r[1])"] = @(2..5 | ForEach-Object { Num $r[$_] }) }
$skulls = @{}; foreach ($r in Rows $painted) { $skulls["$($r[0]) $($r[1])"] = @($r[2] -split ' ' | ForEach-Object { , @($_ -split ',' | ForEach-Object { Num $_ }) }) }
$fit = @{}; foreach ($r in Rows $pages) { $fit[$r[0]] = @(1..3 | ForEach-Object { Num $r[$_] }) }
$plan = @{}
foreach ($r in Rows $use) {
    $o = @{}; foreach ($e in $r[3] -split ' ') { if ($e) { $a, $b = $e -split '='; $o[[int]$a] = [int]$b } }
    $plan[$r[0]] = @{ base = $r[1]; floor = [int]$r[2]; other = $o }
}
# The guide's own numbers: right = m1 * world y + o0, down = m2 * world x + o1.
foreach ($k in $maps.Map.Keys) {
    foreach ($p in $maps.T($k).T('pages').List) {
        $w = $p.T('world'); $id = "$k/$($p.S('key'))"
        if ($w -and -not $fit[$id]) {
            $m1 = $w.T('matrix').N(1); $m2 = $w.T('matrix').N(2); $o0 = $w.T('offset').N(0); $o1 = $w.T('offset').N(1)
            $fit[$id] = @(($o1 / -$m2), ($o0 / -$m1), 0, (-$m2), (-$m1))
        }
    }
}

$bad = @(); $spots = @{}; $seenFloors = @{}; $dist = @{}; $left = @()
function Add-Spot($npc, $base, $floor, $x, $y, $rough) {
    if (-not $spots[$base]) { $spots[$base] = @{} }
    if (-not $spots[$base][$npc]) { $spots[$base][$npc] = New-Object Collections.ArrayList }
    foreach ($s in $spots[$base][$npc]) { if ($s.floor -eq $floor -and [Math]::Sqrt([Math]::Pow($s.x - $x, 2) + [Math]::Pow($s.y - $y, 2)) -lt $SAME) { return } }
    [void]$spots[$base][$npc].Add([pscustomobject]@{ floor = $floor; x = $x; y = $y; rough = $rough })
    $seenFloors["$base $floor"] = $true
}
$fixed = @{}
foreach ($r in Rows $fromPicture) {
    $xy = $r[3] -split ','; $fixed[[int]$r[0]] = $true
    Add-Spot ([int]$r[0]) $r[1] ([int]$r[2]) (Num $xy[0]) (Num $xy[1]) $true
}
foreach ($d in $dungeons.List) {
    $key = $d.S('key'); $m = $maps.T($key)
    if (-not $m) { continue }
    foreach ($s in $d.T('steps').List) {
        if ($s.S('kind') -notin 'boss', 'rare') { continue }
        $q = $m.T('steps').T($s.S('id'))
        if (-not $q -or -not $q.T('pos')) { continue }
        $page = "$key/$($q.S('page'))"; $use1 = $plan[$page]
        if (-not $use1) { $left += $page; continue }
        $f = $fit[$page]
        if (-not $f) { $bad += "$page has no world numbers"; continue }
        $sx = $f[2]; $sy = $f[2]; if ($f.Count -gt 3) { $sx = $f[3]; $sy = $f[4] }
        $ids = $s['npc']; $ids = if ($ids -is [LuaTable]) { $ids.List } else { @($ids) }
        $points = @(, @($q.T('pos').N(0), $q.T('pos').N(1)))
        if ($q.T('alt')) { foreach ($a in $q.T('alt').List) { $points += , @($a.N(0), $a.N(1)) } }
        foreach ($id in $ids) {
            $npc = [int]$id
            if (-not $known[$npc] -or $fixed[$npc] -or $npc -in $drop) { continue }
            $floor = $use1.floor; if ($use1.other.ContainsKey($npc)) { $floor = $use1.other[$npc] }
            $at = "$($use1.base) $floor"; $b = $bounds[$at]
            if (-not $b) { $bad += "$at has no bounds"; continue }
            foreach ($p in $points) {
                $wx = $f[0] - $p[1] / $sx; $wy = $f[1] - $p[0] / $sy
                $x = ($b[3] - $wy) / ($b[3] - $b[1]) * 1002; $y = ($b[2] - $wx) / ($b[2] - $b[0]) * 668
                if ($x -lt 0 -or $y -lt 0 -or $x -gt 1002 -or $y -gt 668) { $bad += "$npc is off the picture $at ($x, $y)"; continue }
                $gap = 9999.0
                foreach ($z in $skulls[$at]) { $gap = [Math]::Min($gap, [Math]::Sqrt([Math]::Pow($z[0] - $x, 2) + [Math]::Pow($z[1] - $y, 2))) }
                $rough = [bool]$q['approx'] -or $npc -in $loose -or ($q.S('source') -notin 'spawn-reference', 'classic-spawn-reference' -and $gap -gt $CLOSE)
                Add-Spot $npc $use1.base $floor $x $y $rough
                if (-not $dist[$at]) { $dist[$at] = @() }
                $dist[$at] += $gap
            }
        }
    }
}
if ($bad) { $bad | Select-Object -Unique; exit 1 }

$report = foreach ($k in $seenFloors.Keys | Sort-Object) {
    $n = 0; $r = 0; $base, $fl = $k -split ' '
    foreach ($e in $spots[$base].Values) { foreach ($s in $e) { if ($s.floor -eq [int]$fl) { $n++; if ($s.rough) { $r++ } } } }
    $l = @($dist[$k] | Sort-Object); $ok = @($l | Where-Object { $_ -le $CLOSE }).Count
    '{0,-22} floor {1}: {2,2} spots, {3} rough; {4} of {5} within {6} px of a painted skull' -f $base, $fl, $n, $r, $ok, $l.Count, $CLOSE
}
$o = New-Object Collections.ArrayList
$total = 0; $roughs = 0; $bosses = 0
$body = foreach ($base in $spots.Keys | Sort-Object) {
    "        [`"$($base.ToLowerInvariant())`"] = {"
    foreach ($npc in $spots[$base].Keys | Sort-Object) {
        $bosses++
        $t = foreach ($s in $spots[$base][$npc]) {
            $total++; if ($s.rough) { $roughs++ }
            '{ ' + $s.floor + ', ' + (Text ($s.x / 1002) '0.0000') + ', ' + (Text ($s.y / 668) '0.0000') + $(if ($s.rough) { ', true' }) + ' }'
        }
        "            [$npc] = { " + ($t -join ', ') + ' },'
    }
    '        },'
}
@"
-- GENERATED by tools/flow-boss-spots.ps1. Do not edit by hand: run the tool again.
-- Where each dungeon boss stands on the game's own dungeon pictures, as numbers only. Worked out from the
-- positions in EzWoW Dungeon Route Guide (GPL 3; notice in THIRD_PARTY.md), commit
-- $Commit.
-- Holds numbers only: none of its code, text, pictures, routes or notes. How a spot gets from its drawing to
-- the game's picture, and how good each match is, is in the tool.
--
-- Counts: $bosses bosses, $total spots, $roughs of them rough. A pixel is 1/1002 of the picture's width.
$(($report | ForEach-Object { "--   $_" }) -join "`n")
--
--   ns.BossSpotData.spots = { ["<the picture's folder, lower case>"] = {
--       [<creature id>] = { { <floor, 0: a picture without floors>, <x>, <y>, <true: rough> }, ... } } }
--   x and y are shares of the picture, from its top left.
local _, ns = ...

ns.BossSpotData = {
    commit = "$Commit",
    spots = {
$($body -join "`n")
    },
}
"@ -replace "`r`n", "`n" | ForEach-Object { [IO.File]::WriteAllText([IO.Path]::GetFullPath($Out), $_ + "`n", (New-Object Text.UTF8Encoding $false)) }
$report
"left out (no picture, or not the same building): " + (($left | Sort-Object -Unique) -join ', ')
"written: $bosses bosses, $total spots, $roughs rough"
exit 0
