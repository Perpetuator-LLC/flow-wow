<#
.SYNOPSIS
  Checks the Lua before you /reload: runs luacheck (rules in .luacheckrc) and the
  texture-path check. Catches a missing "local", a local used before it's declared,
  typos in names, unused or overwritten values and unreachable code.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\lint.ps1            # whole add-on
  powershell -ExecutionPolicy Bypass -File tools\lint.ps1 Modules\Nav # one folder or file
  powershell -ExecutionPolicy Bypass -File tools\lint.ps1 -LowerUiCounts # after moving buttons and
                                     # the like to Flow's own parts: lowers tools\ui-counts.txt

  Exit code 0 = clean. Finds luacheck.exe via FLOW_LUACHECK, then PATH, then
  %USERPROFILE%\tools\luacheck\luacheck.exe.
  Get it from https://github.com/lunarmodules/luacheck/releases (luacheck.exe).
#>
param([string[]]$Paths, [switch]$LowerUiCounts)
$root = Split-Path $PSScriptRoot -Parent

$exe = $null
if ($env:FLOW_LUACHECK -and (Test-Path $env:FLOW_LUACHECK)) { $exe = $env:FLOW_LUACHECK }
if (-not $exe) { $c = Get-Command luacheck -ErrorAction SilentlyContinue; if ($c) { $exe = $c.Source } }
if (-not $exe) {
    $guess = Join-Path $env:USERPROFILE 'tools\luacheck\luacheck.exe'
    if (Test-Path $guess) { $exe = $guess }
}
if (-not $exe) {
    "luacheck not found. Download luacheck.exe from https://github.com/lunarmodules/luacheck/releases"
    "and put it in $env:USERPROFILE\tools\luacheck\ (or set FLOW_LUACHECK to its path)."
    exit 2
}

if (-not $Paths) { $Paths = @('.') }
Push-Location $root
try {
    & $exe @Paths --no-color
    $lua = $LASTEXITCODE
} finally { Pop-Location }

& (Join-Path $PSScriptRoot 'check-paths.ps1')
$tex = $LASTEXITCODE

# Tests must never stand in for the game's own functions (with(_G, "UnitExists", ...)):
# writing a game global, even for a moment, taints it, and the Flow key is then
# blocked for the rest of the session (0.35.102). Stand in for Flow's own
# functions instead, or pass the values in.
$taint = 0
$luaFiles = Get-ChildItem -Path (Join-Path $root 'Modules'), (Join-Path $root 'Classes') -Recurse -Filter *.lua
# (0.35.716) The game's frames and C_ tables too: a test of pull request 43 stood in for
# WorldMapFrame:IsShown, which writes a key on the game's own map frame.
foreach ($s in ($luaFiles | Select-String -Pattern 'with\(\s*(_G|[A-Z][A-Za-z0-9]*(Frame|Button|Tooltip)|Minimap|UIParent|C_[A-Za-z]+)\s*,')) {
    "{0}:{1}: a test swaps a game global (taints it): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $taint = 1
}
if ($taint -eq 0) { "game globals untouched by tests" }

# (26.53.27) "Are you in a dungeon" is asked in one place, Modules\Inside.lua (ns.inside.Where, ns.inside.Info): a self-test
# can say where it stands there, and eight failed for being run in a dungeon while each file asked the game itself.
$asks = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Inside.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])(IsInInstance|GetInstanceInfo)(?![\w`"'])")) {
    "{0}:{1}: asks the game where you are; use ns.inside.Where() or ns.inside.Info() (Modules\Inside.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $asks = 1
}
if ($asks -eq 0) { "being in a dungeon is asked in one place" }

# (26.53.80) What you hold down is asked in one place, Modules\Hands.lua (ns.hands): a self-test starts with nothing held there,
# and three failed because the left button was down as they ran. Not yet moved over: the rotation's buttons and the dungeon tracker.
$held = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Hands.lua" -and $_.FullName -notlike "*\Modules\Rotation\*" -and $_.FullName -notlike "*\Modules\Nav\DungeonTracker.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])(Is(Left|Right)?(Control|Shift|Alt|Meta)KeyDown|IsModifierKeyDown|IsMouseButtonDown|IsModifiedClick)(?![\w`"'])")) {
    "{0}:{1}: asks the game what you hold down; use ns.hands.Ctrl, Shift, Alt, Command, Mouse or Modified (Modules\Hands.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $held = 1
}
if ($held -eq 0) { "held keys and buttons are asked in one place" }

# (26.53.149) How you're getting about (a flight, flying, riding, swimming, how fast) is asked in one place, Modules\Going.lua
# (ns.going): a self-test stands still on the ground there, and three failed for being run on a flight.
$goes = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Going.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])((UnitOnTaxi|IsFlying|IsMounted|IsSwimming|IsSubmerged)(?![\w`"'])|GetUnitSpeed\s*[(,]\s*[`"']player)")) {
    "{0}:{1}: asks the game how you're getting about; use ns.going.Flight, Flying, Air, Mounted, Swimming or Speed (Modules\Going.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $goes = 1
}
if ($goes -eq 0) { "how you're getting about is asked in one place" }

# (26.53.281) How near somebody is, is asked in one place, Modules\HowNear.lua (ns.howNear): in a fight the game forbids the question about
# anybody but an enemy, and three callers that didn't know it got Flow blocked (0.35.159, 0.35.169, 26.53.263).
$near = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\HowNear.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])(CheckInteractDistance|IsItemInRange)(?![\w`"'])")) {
    "{0}:{1}: asks the game how near somebody is; use ns.howNear.Within (Modules\HowNear.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $near = 1
}
if ($near -eq 0) { "how near somebody is, is asked in one place" }

# (26.53.287) The game hides the most power a creature can have: a rule that asked for it took every mob for one without mana. Your own can be read.
$most = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\UnitFrames.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])UnitPowerMax\s*[(,](?!\s*[`"']player)")) {
    "{0}:{1}: asks how much power somebody can have, which the game hides; use ns.unitFrames.HasMana (Modules\UnitFrames.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $most = 1
}
if ($most -eq 0) { "whether somebody has mana is asked in one place" }

# (26.53.192) Whether friends have nameplates is asked and switched in one place, Modules\FriendPlates.lua (ns.friendPlates): WoW: Forever has
# two settings where older clients had one, and six places asked for the one it hasn't got.
$plates = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\FriendPlates.lua" } | Select-String -Pattern "^(?!\s*--).*[`"']nameplateShow(Friends|FriendlyPlayers|FriendlyNpcs)[`"']")) {
    "{0}:{1}: asks the game for friends' nameplates; use ns.friendPlates.On, Set or Off (Modules\FriendPlates.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $plates = 1
}
if ($plates -eq 0) { "friends' nameplates are asked for in one place" }

# Whether nameplates push each other away is asked and switched in one place, Modules\PlateApart.lua (ns.plateApart), which gives it back.
$apart = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\PlateApart.lua" } | Select-String -Pattern "^(?!\s*--).*[`"']nameplate(StackingTypes|Motion)[`"']|^(?!\s*--).*:SetStackingBoundsFrame\(")) {
    "{0}:{1}: switches how nameplates keep apart; use ns.plateApart (Modules\PlateApart.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $apart = 1
}
if ($apart -eq 0) { "how nameplates keep apart is asked and switched in one place" }

# (26.53.114) A window that waits for a key goes through ns.ui.CatchKeys (Modules\UI\KeyCatch.lua): it lets go of the keyboard
# while a text box has it. Flow Key Bindings took Ctrl+C from Flow Copy. (Cast.lua's own only listens and passes every key on.)
$catches = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\UI\KeyCatch.lua" } | Select-String -CaseSensitive -Pattern '^(?!\s*--)(?:(?!--).)*?(:EnableKeyboard\(|:SetPropagateKeyboardInput\(|\bGetCurrentKeyBoardFocus\b)')) {
    if ($s.Path -like "*\Modules\Rotation\Cast.lua" -and $s.Line -match '^\s*spy:') { continue }
    "{0}:{1}: takes keys, or asks who has the keyboard, by itself: use ns.ui.CatchKeys and ns.ui.Typing (Modules\UI\KeyCatch.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $catches = 1
}
if ($catches -eq 0) { "every window that waits for a key lets a text box go first" }

# (26.53.93) Every bar is made by ns.ui.Bar (Modules\UI\Bar.lua), so it follows the one style the player picked.
$ownBars = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\UI\Bar.lua" -and $_.FullName -notlike "*\Modules\Tests*" } | Select-String -CaseSensitive -Pattern 'CreateFrame\(\s*"StatusBar"|:SetStatusBarTexture\(')) {
    "{0}:{1}: a bar with a look of its own: use ns.ui.Bar(parent, opts) (Modules\UI\Bar.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $ownBars = 1
}
# (26.53.252) Each fill named in BarFills.lua has its picture, and no picture is left that nothing names.
$art = Join-Path $root "Modules\UI\Art"
$fillText = Get-Content (Join-Path $root "Modules\UI\BarFills.lua") -Raw
$named = @([regex]::Matches($fillText, 'ART \.\. "(\w+)"') | ForEach-Object { $_.Groups[1].Value })
$drawn = @(Get-ChildItem $art -Filter "Fill*.tga" | ForEach-Object { $_.BaseName })
foreach ($n in $named) { if ($drawn -cnotcontains $n) { "Modules\UI\BarFills.lua: $n has no picture in Modules\UI\Art: draw it with tools\make-bar-fills.ps1"; $ownBars = 1 } }
foreach ($n in $drawn) { if ($named -cnotcontains $n) { "Modules\UI\Art\$n.tga: no fill in Modules\UI\BarFills.lua uses it"; $ownBars = 1 } }
if ($ownBars -eq 0) { "every bar follows the bar style" }

# (26.53.48) Every key Flow binds goes through Modules\Rotation\Binds.lua (ns.binds): what a self-test changed is put back
# from what's written down there. A key bound past it wouldn't be.
$binds = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Rotation\Binds.lua" } | Select-String -CaseSensitive -Pattern '\b(SetOverrideBinding\w*|ClearOverrideBindings)\s*\(')) {
    if (($s.Line -split '--', 2)[0] -cnotmatch '\b(SetOverrideBinding\w*|ClearOverrideBindings)\s*\(') { continue }
    "{0}:{1}: binds a key past Flow's own list: use ns.binds.Clear, Click, Command or Macro (Modules\Rotation\Binds.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $binds = 1
}
if ($binds -eq 0) { "every key is bound in one place" }

# (26.53.246) A key is put into words in one place, Modules\KeyNames.lua (ns.keyNames): nine files asked the game by themselves, and
# mouse button 5 was "MB5" on a button, "Button 5" in a tooltip and "BUTTON5" on Flow Top Bar.
$named = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\KeyNames.lua" } | Select-String -CaseSensitive -Pattern "^(?!\s*--)(?:(?!--).)*?(?<![\w`"'])GetBindingText(?![\w`"'])")) {
    "{0}:{1}: asks the game for a key's name; use ns.keyNames.Short, Words or Full (Modules\KeyNames.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $named = 1
}
if ($named -eq 0) { "a key is named in one place" }

# (26.53.128) An item without a name yet is never "item 16113" to the player: Modules\Items\ItemName.lua says it (ns.itemName).
$itemNo = 0
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Items\ItemName.lua" -and $_.FullName -notlike "*\Modules\Tests*" } | Select-String -Pattern '^(?!\s*--)(?:(?!--).)*?["''](item |[^"'']* item )#?["'']\s*\.\.')) {
    if ($s.Line -match 'not a name') { continue }   # (a signature, never shown: say so on the line)
    "{0}:{1}: an item's number where its name belongs: use ns.itemName.Say(id), InStep(id) in a step, or Diag(id) in the diagnostics (Modules\Items\ItemName.lua): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $itemNo = 1
}
if ($itemNo -eq 0) { "an item is always called by its name" }

# A function defined twice in one file (function N:InArea ... function N:InArea):
# the later one silently replaces the first, and every call meant for the
# first gets the wrong arguments. It broke the map twice (ShowStop, 0.35.76;
# InArea, 0.35.123). Only top-level definitions count: a method on a frame
# built inside a function (function a:SetRotation) is its own object's.
$dupes = 0
foreach ($f in (@($luaFiles) + @(Get-ChildItem -Path $root -Filter *.lua))) {
    $seen = @{}
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^function\s+([A-Za-z_][\w.:]*)\s*\(')) {
        # (0.35.811) QR.Toggle and QR:Toggle are one name: a filter helper QR.Toggle was replaced by the window's
        # QR:Toggle further down, and every tick in Flow Quest Log's header menus closed the window.
        $name = $s.Matches[0].Groups[1].Value -replace ':', '.'
        if ($seen.ContainsKey($name)) {
            "{0}:{1}: {2} is already defined at line {3}; the later one replaces it. Rename one." -f $f.FullName.Substring($root.Length + 1), $s.LineNumber, $name, $seen[$name]
            $dupes = 1
        } else { $seen[$name] = $s.LineNumber }
    }
}
if ($dupes -eq 0) { "no function defined twice" }

# The same across files (0.35.787): each file names its tables by a local of its own (local N = ns.nav;
# local T = {} ... ns.transit = T), so `function N.WalkYards` in Nav.lua and in TravelIcon.lua are the
# same function, and the file loaded later replaced the first: the arrow's call errored at every update
# and the arrow stopped (0.35.785). Each local is read back to its ns table before comparing.
# (A file that keeps the earlier one first and calls it, local plan = P.Plan in NearFirst.lua, wraps it on
# purpose: each such capture allows one more.)
$owner = @{}; $crossDupes = 0; $fnWraps = @{}; $fnCount = @{}
foreach ($f in $luaFiles) {
    $alias = @{}
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^local\s+([A-Za-z_]\w*)\s*=\s*(ns\.[A-Za-z_][\w.]*)\s*(--.*)?$')) {
        if (-not $alias.ContainsKey($s.Matches[0].Groups[1].Value)) { $alias[$s.Matches[0].Groups[1].Value] = $s.Matches[0].Groups[2].Value }
    }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^(ns\.[A-Za-z_][\w.]*)\s*=\s*([A-Za-z_]\w*)\s*(--.*)?$')) {
        $alias[$s.Matches[0].Groups[2].Value] = $s.Matches[0].Groups[1].Value
    }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^\s*local\s+[A-Za-z_]\w*\s*=\s*([A-Za-z_]\w*)\.([A-Za-z_]\w*)\s*(--.*)?$')) {
        $table = $s.Matches[0].Groups[1].Value
        if ($alias.ContainsKey($table)) { $k = $alias[$table] + '.' + $s.Matches[0].Groups[2].Value; $fnWraps[$k] = 1 + [int]$fnWraps[$k] }
    }
}
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    $alias = @{}
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^local\s+([A-Za-z_]\w*)\s*=\s*(ns\.[A-Za-z_][\w.]*)\s*(--.*)?$')) {
        if (-not $alias.ContainsKey($s.Matches[0].Groups[1].Value)) { $alias[$s.Matches[0].Groups[1].Value] = $s.Matches[0].Groups[2].Value }
    }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^(ns\.[A-Za-z_][\w.]*)\s*=\s*([A-Za-z_]\w*)\s*(--.*)?$')) {
        $alias[$s.Matches[0].Groups[2].Value] = $s.Matches[0].Groups[1].Value
    }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^function\s+([A-Za-z_]\w*)([.:])([A-Za-z_]\w*)\s*\(')) {
        $table = $s.Matches[0].Groups[1].Value
        $full = if ($table -eq 'ns') { 'ns' } elseif ($alias.ContainsKey($table)) { $alias[$table] } else { $null }
        if (-not $full) { continue }
        $name = $full + '.' + $s.Matches[0].Groups[3].Value
        $here = "{0}:{1}" -f $rel, $s.LineNumber
        if ($owner.ContainsKey($name) -and -not $owner[$name].StartsWith($rel + ':')) {
            $fnCount[$name] = 1 + [int]$fnCount[$name]
            if ($fnCount[$name] -gt [int]$fnWraps[$name]) {
                "{0}: {1} is already defined at {2}; the file loaded later replaces it. Rename one (or keep the earlier: local earlier = X.{3}, and call it)." -f $here, $name, $owner[$name], $s.Matches[0].Groups[3].Value
                $crossDupes = 1
            }
        } elseif (-not $owner.ContainsKey($name)) { $owner[$name] = $here }
    }
}
if ($crossDupes -eq 0) { "no function defined in two files" } else { $dupes = 1 }

# A /flow command set in two places (ns.commands.share = ... in two files): the
# file loaded later silently takes the whole command. /flow share (party quest
# sharing) and /flow chat stamps were lost that way (0.35.542). A later one may
# wrap the earlier (local earlier = ns.commands.x, then call it): each such
# capture allows one more.
$cmdSets = @{}; $cmdWraps = @{}; $cmdWhere = @{}
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^\s*ns\.commands\.([A-Za-z_]\w*)\s*=(?!=)')) {
        $name = $s.Matches[0].Groups[1].Value
        $cmdSets[$name] = 1 + [int]$cmdSets[$name]
        $cmdWhere[$name] = @($cmdWhere[$name]) + ("{0}:{1}" -f $rel, $s.LineNumber) | Where-Object { $_ }
    }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '=\s*ns\.commands\.([A-Za-z_]\w*)\s*$')) {
        $name = $s.Matches[0].Groups[1].Value
        $cmdWraps[$name] = 1 + [int]$cmdWraps[$name]
    }
}
$cmds = 0
# (GetEnumerator, not .Keys: there's a /flow keys, and $cmdSets.Keys would be its count.)
foreach ($entry in @($cmdSets.GetEnumerator())) {
    $name = $entry.Key
    if ($entry.Value - [int]$cmdWraps[$name] -gt 1) {
        "/flow {0} is set in more than one place ({1}): the later one replaces the earlier. Rename one, or keep the earlier (local earlier = ns.commands.{0}) and call it." -f $name, ($cmdWhere[$name] -join ", ")
        $cmds = 1
    }
}
if ($cmds -eq 0) { "no /flow command set twice" }

# A module's table set in two files (ns.questMarks = QM in Quests/QuestMarks.lua, while
# Modules/QuestMarks.lua already had ns.questMarks: the nameplate marks): the later file
# replaces the earlier's whole table, every function of it gone (caught before 0.35.811
# shipped). `ns.x = ns.x or {}` shares the table and is fine; a plain `ns.x = ...` is fine
# only in the first file (Flow.toc's order) that sets ns.x (Core.lua's ns.commands).
$tocOrder = @{}
$tocLines = Get-Content (Join-Path $root 'Flow.toc')
for ($i = 0; $i -lt $tocLines.Count; $i++) { if ($tocLines[$i] -match '\.lua\s*$') { $tocOrder[$tocLines[$i].Trim()] = $i } }
$tableSets = @{}
foreach ($f in @(Get-Item (Join-Path $root 'Core.lua')) + @($luaFiles)) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if ($rel -like 'Modules\Tests*' -or -not $tocOrder.ContainsKey($rel)) { continue }
    foreach ($s in (Select-String -Path $f.FullName -Pattern '^ns\.([A-Za-z_]\w*)\s*=(?!=)(.*)$')) {
        $name, $rest = $s.Matches[0].Groups[1].Value, $s.Matches[0].Groups[2].Value
        if (-not $tableSets.ContainsKey($name)) { $tableSets[$name] = @() }
        $tableSets[$name] += [pscustomobject]@{ at = $tocOrder[$rel]; where = ("{0}:{1}" -f $rel, $s.LineNumber); shared = ($rest -match "^\s*ns\.$name\s+or\b") }
    }
}
$tables = 0
foreach ($entry in @($tableSets.GetEnumerator())) {
    $sets = @($entry.Value | Sort-Object at)
    $files = @($sets | ForEach-Object { $_.where -replace ':\d+$', '' } | Select-Object -Unique)
    if ($files.Count -lt 2) { continue }
    $first = $files[0]
    $bad = @($sets | Where-Object { -not $_.shared -and ($_.where -replace ':\d+$', '') -ne $first })
    if ($bad.Count -gt 0) {
        "ns.{0} is set in more than one file ({1}): {2} replaces the earlier's whole table. Name one differently, or write ns.{0} = ns.{0} or {{}}." -f $entry.Key, (($sets | ForEach-Object { $_.where }) -join ", "), $bad[0].where
        $tables = 1
    }
}
if ($tables -eq 0) { "no module table set in two files" }

# A window's X (UIPanelCloseButton) left on the game's own click handler:
# that handler hides through the game's panel code, which an add-on window
# can't use in a fight, so the X did nothing until the fight ended (Escape
# still worked). Every X sets its own OnClick within the next few lines
# (0.35.163: six windows didn't).
$closes = 0
foreach ($f in $luaFiles) {
    $lines = Get-Content $f.FullName
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '"UIPanelCloseButton"' -and $lines[$i] -match 'CreateFrame') {
            $next = ($lines[$i..([Math]::Min($i + 5, $lines.Count - 1))] -join "`n")
            if ($next -notmatch 'SetScript\("OnClick"') {
                "{0}:{1}: this close button has no OnClick of its own; in a fight the game's handler won't close an add-on window. Add :SetScript(""OnClick"", function() f:Hide() end)." -f $f.FullName.Substring($root.Length + 1), ($i + 1)
                $closes = 1
            }
        }
    }
}
if ($closes -eq 0) { "every close button has its own handler" }

# (0.35.801) Every OnUpdate and ticker goes through ns.perf.SetOnUpdate / ns.perf.NewTicker, so
# /flow perf times it by file and line: the trail tidy ran every few seconds for hours, untimed.
# (Perf.lua itself, Turns.lua (the line all of it stands in), Core.lua (loaded before it) and the tests are left out.)
$untimed = 0
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if ($rel -match '^Modules\\(Perf\.lua|Turns\.lua|Tests)') { continue }
    foreach ($s in (Select-String -Path $f.FullName -Pattern ':SetScript\("OnUpdate"|C_Timer\.NewTicker\(')) {
        "{0}:{1}: untimed: use ns.perf.SetOnUpdate(frame, fn) or ns.perf.NewTicker(secs, fn) (/flow perf times it): {2}" -f $rel, $s.LineNumber, $s.Line.Trim()
        $untimed = 1
    }
}
if ($untimed -eq 0) { "every OnUpdate and ticker is timed" }

# (0.35.814) `x and false or y` is always y, and `x and nil or y` too: Lua's and/or can't give false or nil
# from its middle. Five ticks in Flow Settings could never be turned off (or, once off, on again) that way:
# Button 2 always shows its key, Spells coming back, the Flow key opens clams, Ease off in raids, Hold hard
# and elite quests. Write `if x then a = nil else a = false end`. (Comments are left out.)
$andor = 0
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    foreach ($s in (Select-String -Path $f.FullName -Pattern '\band\s+(false|nil)\s+or\b')) {
        $code = ($s.Line -split '--', 2)[0]
        if ($code -match '\band\s+(false|nil)\s+or\b') {
            "{0}:{1}: 'and {2} or' always gives what follows 'or': use if ... then ... else ... end: {3}" -f $rel, $s.LineNumber, $Matches[1], $s.Line.Trim()
            $andor = 1
        }
    }
}
if ($andor -eq 0) { "no 'and false or' / 'and nil or'" }

# (26.52.62) `Safe(x) or x` gives a hidden value straight back: Safe says nil for it, and `or x` hands over the very
# value the game won't let an add-on look at. A hidden system message at the auction house failed that way.
$safeor = 0
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    foreach ($s in (Select-String -Path $f.FullName -Pattern '\bSafe\(([\w.]+)\) or \1(?![\w.(])')) {
        $code = ($s.Line -split '--', 2)[0]
        if ($code -match '\bSafe\(([\w.]+)\) or \1(?![\w.(])') {
            "{0}:{1}: 'Safe({2}) or {2}' hands a hidden value back: use ns.api.Safe({2}) alone: {3}" -f $rel, $s.LineNumber, $Matches[1], $s.Line.Trim()
            $safeor = 1
        }
    }
}
if ($safeor -eq 0) { "no 'Safe(x) or x'" }

# (26.53.3) A game function may give no value at all for an empty slot, which isn't nil: tostring() and tonumber() of it
# are errors ("value expected"). A gear set stopped following your upgrades that way. So a link or item ID isn't put
# straight into one of them (G.IdOf(link) gives its number), and a function that hands the game's answer on puts it in
# brackets, which make it one value: return (GetInventoryItemLink("player", slot)).
$noval = 0
$balanced = '\((?>[^()]+|\((?<d>)|\)(?<-d>))*(?(d)(?!))\)'
$linkCall = '[\w.:]*([lL]ink|[lL]inkOf|[lL]inkAt|ItemID)' + $balanced
$noValue = @(
    @{ pattern = '\b(tostring|tonumber|type)\(\s*' + $linkCall + '\s*\)'; say = "a link that may be no value at all, straight into tostring, tonumber or type: use ns.gear.IdOf(link), or keep it in a local first" }
    @{ pattern = '\binsert\([^,()]+,\s*' + $linkCall + '\s*\)'; say = "a link that may be no value at all, straight into table.insert: keep it in a local first" }
    @{ pattern = '\breturn\s+([\w.]+\.)?Get\w*(Link|ItemID)' + $balanced + '\s*(end\b|;|--|$)'; say = "this hands on no value at all when the game gives none: put the call in brackets, return (Get...(...))" }
)
foreach ($k in $noValue) {
    foreach ($s in ($luaFiles | Select-String -Pattern $k.pattern -CaseSensitive)) {
        if (($s.Line -split '--', 2)[0] -cnotmatch $k.pattern) { continue }
        "{0}:{1}: {2}: {3}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $k.say, $s.Line.Trim()
        $noval = 1
    }
}
if ($noval -eq 0) { "no link that may be no value handed straight on" }

# (26.53.58) select(n, ...) gives everything from the nth on, and tonumber takes a second value as the number's base:
# tonumber(select(6, strsplit("-", guid))) was an error at every vendor, and nothing they sell was ever recorded.
$selnum = 0
$selectCall = '\btonumber\(\s*(select|strsplit|string\.split)\s*' + $balanced + '\s*\)'
foreach ($s in ($luaFiles | Select-String -Pattern $selectCall -CaseSensitive)) {
    if (($s.Line -split '--', 2)[0] -cnotmatch $selectCall) { continue }
    "{0}:{1}: tonumber takes a second value as the number's base: put the call in brackets, tonumber((select(...))): {2}" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Line.Trim()
    $selnum = 1
}
if ($selnum -eq 0) { "no tonumber(select(...)) without brackets" }

# (0.35.920) A window is made toplevel only by Modules\Windows.lua, when it becomes a Flow window (its title
# bar, or ns.windows.Register): a frame made toplevel by hand is raised by the game apart from the window
# it's part of. Flow Auctions' bar and its Sell and Buy lists were three such windows, docked together:
# "the Summary, Sell, Buy, and the buttons at the very top go behind the bottom frame until I click on the
# top frame". (The self-test "windows: no Flow window is made inside another Flow window" checks the rest.)
$toplevel = 0
foreach ($f in $luaFiles) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if ($rel -match '^Modules\\(Windows\.lua|Tests)') { continue }
    foreach ($s in (Select-String -Path $f.FullName -Pattern ':SetToplevel\(')) {
        $code = ($s.Line -split '--', 2)[0]
        if ($code -match ':SetToplevel\(') {
            "{0}:{1}: SetToplevel by hand: a Flow window is made toplevel by its title bar (ns.theme:TitleBar) or ns.windows.Register, and a part of a window never is: {2}" -f $rel, $s.LineNumber, $s.Line.Trim()
            $toplevel = 1
        }
    }
}
if ($toplevel -eq 0) { "no window made toplevel by hand" }

# (26.52.34) Flow's own UI parts (docs/UI.md). A text box is made by ns.ui.TextBox or ns.ui.TextArea and nowhere
# else: made by hand, one window had Tab and the next none ("flow price ladder tab does not move through the
# inputs"). Its keys are options of the maker: a script set on the box afterwards would replace the house rule.
$ui = 0
$uiFiles = @($luaFiles | Where-Object { $_.FullName.Substring($root.Length + 1) -notmatch '^Modules\\(UI\\|Tests)' })
# (The icon search hangs on the game's own macro window: it stays the game's kind of box.)
$uiOwnBox = @('Modules\MacroIcons.lua')
foreach ($s in ($uiFiles | Select-String -Pattern 'CreateFrame\s*[(,]\s*"EditBox"')) {
    $rel = $s.Path.Substring($root.Length + 1)
    if ($uiOwnBox -contains $rel -or ($s.Line -split '--', 2)[0] -notmatch '"EditBox"') { continue }
    "{0}:{1}: a text box made by hand: use ns.ui.TextBox(parent, opts), or ns.ui.TextArea for many lines (docs/UI.md): {2}" -f $rel, $s.LineNumber, $s.Line.Trim()
    $ui = 1
}
foreach ($s in ($uiFiles | Select-String -Pattern ':SetScript\("(OnTabPressed|OnEnterPressed|OnEscapePressed|OnEditFocusGained|OnEditFocusLost|OnTextChanged)"')) {
    if (($s.Line -split '--', 2)[0] -notmatch ':SetScript\(') { continue }
    "{0}:{1}: this replaces what Flow's text box does on {2}: give ns.ui.TextBox an option instead (onChange, onCommit, onLeave, onEnter, onEscape; docs/UI.md)" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Matches[0].Groups[1].Value
    $ui = 1
}
if ($ui -eq 0) { "every text box is Flow's own" }

# The parts still made by hand in many files: tools\ui-counts.txt has how many each file has now. A file may
# have fewer, never more. (skip: the shared part's own file.)
$uiKinds = @(
    @{ kind = 'button'; pattern = '"UIPanelButtonTemplate"'; skip = @('Modules\Theme.lua'); say = 'make it with ns.theme.PanelButton(parent, words, width, height)' }
    @{ kind = 'tooltip'; pattern = 'GameTooltip:SetOwner\('; skip = @(); say = 'open it with ns.Tip(region, anchor), or give the region ns.TipOnHover(region, lines)' }
    @{ kind = 'close'; pattern = '"UIPanelCloseButton"'; skip = @(); say = '' }
    @{ kind = 'tick'; pattern = 'CreateFrame\("CheckButton"'; skip = @(); say = 'make it with ns.ui.Check(parent, { onClick = ... }), or ns.settings:AddCheck for a setting' }
    @{ kind = 'unnamed'; pattern = 'CreateFrame\("\w+",\s*nil,\s*UIParent'; skip = @('Modules\MoveHandle.lua'); say = 'give it a name that begins with Flow, and say in Modules\Tests\ScreenPieces.lua how you move it, or why you need not' }
    @{ kind = 'scroll'; pattern = 'CreateFrame\("ScrollFrame"'; skip = @(); say = '' }
)
$uiList = Join-Path $PSScriptRoot 'ui-counts.txt'
$uiHead = @(); $uiWas = @{}
foreach ($l in (Get-Content $uiList)) {
    if ($l -match '^(\w+)\s+(\S+)\s+(\d+)\s*$') { $uiWas["$($Matches[1]) $($Matches[2])"] = [int]$Matches[3] } else { $uiHead += $l }
}
$uiNow = @{}; $uiUp = 0
foreach ($k in $uiKinds) {
    foreach ($s in ($uiFiles | Select-String -Pattern $k.pattern)) {
        $rel = $s.Path.Substring($root.Length + 1)
        if ($k.skip -contains $rel) { continue }
        $n = [regex]::Matches(($s.Line -split '--', 2)[0], $k.pattern).Count
        if ($n -gt 0) { $key = "$($k.kind) $rel"; $uiNow[$key] = $n + [int]$uiNow[$key] }
    }
    foreach ($key in @($uiNow.Keys | Where-Object { $_ -like "$($k.kind) *" } | Sort-Object)) {
        if ($uiNow[$key] -le [int]$uiWas[$key]) { continue }
        $what = if ($k.say) { $k.say + ' (docs/UI.md)' } else { "there is no shared one yet (docs/UI.md, ""Next stages""): if the window needs it, write ""$key $($uiNow[$key])"" in tools\ui-counts.txt, so the stage that moves them finds it" }
        "{0}: {1} made by hand: {2} now, {3} before: {4}" -f $key.Substring($k.kind.Length + 1), $k.kind, $uiNow[$key], [int]$uiWas[$key], $what
        $uiUp = 1
    }
}
$uiFewer = @($uiWas.Keys | Where-Object { [int]$uiNow[$_] -lt $uiWas[$_] })
if ($uiFewer.Count -gt 0 -and $LowerUiCounts) {
    $uiLines = foreach ($k in $uiKinds) {
        foreach ($key in @($uiWas.Keys | Where-Object { $_ -like "$($k.kind) *" } | Sort-Object)) {
            $n = [Math]::Min([int]$uiNow[$key], $uiWas[$key])
            if ($n -gt 0) { "$key $n" }
        }
    }
    [IO.File]::WriteAllLines($uiList, [string[]](@($uiHead) + @($uiLines)), (New-Object Text.UTF8Encoding $false))
    "tools\ui-counts.txt lowered: {0} line(s)" -f $uiFewer.Count
} elseif ($uiFewer.Count -gt 0) {
    "fewer made by hand than tools\ui-counts.txt says ({0} line(s)): run tools\lint.ps1 -LowerUiCounts and commit it" -f $uiFewer.Count
}
if ($uiUp -eq 0) { "no more buttons, tooltips, close buttons, ticks or scroll frames made by hand" } else { $ui = 1 }

# (26.53.293) What Flow puts on the screen can be moved there, or Modules\Tests\ScreenPieces.lua says why not: seven cards stood at a fixed
# place for months. Every name given to a frame on UIParent is in its list. (Its self-test looks at the ones with a handle.)
$pieces = 0
$pieceList = @(Select-String -Path (Join-Path $root 'Modules\Tests\ScreenPieces.lua') -CaseSensitive -Pattern '^\s+(Flow\w+) = "' | ForEach-Object { $_.Matches[0].Groups[1].Value })
foreach ($s in ($luaFiles | Where-Object { $_.FullName -notlike "*\Modules\Tests*" } | Select-String -CaseSensitive -Pattern '^(?!\s*--).*?CreateFrame\(\s*"\w+",\s*"(Flow\w+)"[^,]*,\s*UIParent')) {
    if ($pieceList -ccontains $s.Matches[0].Groups[1].Value) { continue }
    "{0}:{1}: {2} stands on the screen: give it a handle in Flow Edit Mode (editFrame, or ns.notePlaces for a card) and a line in Modules\Tests\ScreenPieces.lua, or say there why it needs none" -f $s.Path.Substring($root.Length + 1), $s.LineNumber, $s.Matches[0].Groups[1].Value
    $pieces = 1
}
if ($pieces -eq 0) { "everything Flow puts on the screen has a handle, or a reason why not" }

# The add-on's own version is the newest one in the changelog. 26.52.111 was pushed with Flow.toc still at
# 26.52.110: the game had that one down as tested whole, so it would have run none of the new tests. A pull request's
# "## Unreleased" above the numbered headings is fine.
$version = 0
$tocV = (Select-String -Path (Join-Path $root 'Flow.toc') -Pattern '^## Version:\s*(\S+)' | Select-Object -First 1).Matches.Groups[1].Value
$logV = (Select-String -Path (Join-Path $root 'CHANGELOG.md') -Pattern '^## (\d+\.\d+\.\d+)' | Select-Object -First 1).Matches.Groups[1].Value
if (-not $tocV -or $tocV -ne $logV) {
    "Flow.toc says version '$tocV', the newest one in CHANGELOG.md is '$logV': they must be the same"
    $version = 1
} else { "Flow.toc and CHANGELOG.md agree on the version" }

# (26.53.233) The version the files themselves say, for a game that loads them while they're being updated (Modules\HalfLoad.lua):
# written here, so nobody has to. It works by git's order of writing (by name, capitals first) and the game's (Flow.toc's).
$stamp = 0
$stamps = [ordered]@{ 'Version.lua' = 'stampFirst'; 'AtEnd.lua' = 'stampLast' }
foreach ($f in $stamps.Keys) {
    $path = Join-Path $root $f
    $text = if (Test-Path $path) { [IO.File]::ReadAllText($path) } else { '' }
    $was = if ($text -match ($stamps[$f] + ' = "([^"]*)"')) { $Matches[1] } else { $null }
    if ($null -eq $was) { "$f doesn't say which version it is: git checkout HEAD -- $f, then lint again"; $stamp = 1 }
    elseif ($was -ne $tocV) {
        [IO.File]::WriteAllText($path, $text.Replace($stamps[$f] + ' = "' + $was + '"', $stamps[$f] + ' = "' + $tocV + '"'), (New-Object Text.UTF8Encoding $false))
        "$f said version $was, Flow.toc says ${tocV}: it's written now. Commit it with Flow.toc, and lint again"
        $stamp = 1
    }
}
$listed = @(Get-Content (Join-Path $root 'Flow.toc') | Where-Object { $_ -match '^[^#\s]' } | ForEach-Object { $_.Trim() -replace '\\', '/' })
if ($listed[0] -cne 'Version.lua' -or $listed[-1] -cne 'AtEnd.lua') { "Flow.toc must list Version.lua first and AtEnd.lua last (Modules\HalfLoad.lua)"; $stamp = 1 }
foreach ($l in ($listed + 'Flow.toc' + 'Bindings.xml')) {
    if (($l -cne 'Version.lua' -and [string]::CompareOrdinal($l, 'Version.lua') -ge 0) -or ($l -cne 'AtEnd.lua' -and [string]::CompareOrdinal($l, 'AtEnd.lua') -le 0)) {
        "${l}: git must write it after AtEnd.lua and before Version.lua, so its name must sort between them (Modules\HalfLoad.lua)"; $stamp = 1
    }
}
# (Flow.toc committed, and its two files left behind.)
if ($stamp -eq 0) {
    $left = @(git -C $root status --porcelain -- Flow.toc Version.lua AtEnd.lua 2>$null)
    if ($left.Count -gt 0 -and -not ($left -match 'Flow\.toc$')) { "Flow.toc is committed, and $($left.Count) of Version.lua and AtEnd.lua not: commit them too"; $stamp = 1 }
}
if ($stamp -eq 0) { "the files say the version Flow.toc says" }

if ($pieces -ne 0 -or $stamp -ne 0 -or $itemNo -ne 0 -or $noval -ne 0 -or $selnum -ne 0 -or $safeor -ne 0 -or $version -ne 0 -or $ui -ne 0 -or $toplevel -ne 0 -or $andor -ne 0 -or $lua -ne 0 -or $tex -ne 0 -or $taint -ne 0 -or $asks -ne 0 -or $held -ne 0 -or $goes -ne 0 -or $near -ne 0 -or $most -ne 0 -or $plates -ne 0 -or $apart -ne 0 -or $catches -ne 0 -or $binds -ne 0 -or $named -ne 0 -or $ownBars -ne 0 -or $dupes -ne 0 -or $closes -ne 0 -or $cmds -ne 0 -or $tables -ne 0 -or $untimed -ne 0) { "LINT FAILED: fix the lines above before committing."; exit 1 }
"lint OK"
