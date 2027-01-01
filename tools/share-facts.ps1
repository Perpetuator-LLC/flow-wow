<#
.SYNOPSIS
  Merges the game facts a Flow player chose to share (in game: /flow places
  share, then /reload) into Learned\Facts.lua, the shared list that comes
  with Flow. A pull request then brings it to every Flow player.

  What's shared: game facts only.
    S  what a class trainer lists: class, spell, rank, the level it asks, its price
    L  a spell of Flow's class list that no trainer had up to a level
    T  a spell a class trainer shows red until you take its talent (class, spell)
    Q  where a quest's objective was done or the quest handed in (quest number, map spot)
    R  what a creature's kill does to a faction's reputation (NPC number, faction, amount, name)
    N  a creature seen to give no reputation in a number of kills
    G  where a quest giver who walks a path offered a quest, or had none on offer (quest, NPC number, map spot)
    A  the strongest enemy that attacked an escort (quest, its level, its name)
    B  a quest an NPC offered though the quest data puts another before it (two quest numbers)
    E  a quest that starts something the moment it's accepted: the game asked a party to join it (quest number)
    D  a dungeon's levels as the game's group finder listed them (area number, wing, lowest, highest)
    I  where a quest's thing was picked up inside a dungeon (quest, objective, the game's name for the place, boss number, object)
    W  how long a group that walks a path takes to come round, and from one end to the other (NPC number, seconds)
  Nothing about the player.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\share-facts.ps1
      your own saved data (WoW folder and account found by themselves)
  powershell -ExecutionPolicy Bypass -File tools\share-facts.ps1 -From <path\to\Flow.lua>
      someone else's saved data (WTF\Account\<name>\SavedVariables\Flow.lua)
  -DryRun   say what would change, write nothing
  -Out      write somewhere else than Learned\Facts.lua (tests)

  Then commit Learned\Facts.lua and open a pull request: docs/SHARE-PLACES.md.
#>
param(
    [string]$WowDir,
    [string]$Account,
    [string]$From,
    [string]$Out,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$inv = [System.Globalization.CultureInfo]::InvariantCulture
if (-not $Out) { $Out = Join-Path $root 'Learned\Facts.lua' }

# --- The saved data -----------------------------------------------------------
if (-not $From) {
    . (Join-Path $PSScriptRoot 'Common.ps1')
    if (-not $WowDir) { $WowDir = Find-WowDir }
    if (-not $WowDir) { Write-Host "Can't find your WoW: Forever folder. Pass -WowDir, or -From <Flow.lua>."; exit 1 }
    if (-not $Account) { $Account = Find-WowAccount $WowDir }
    if (-not $Account) { Write-Host "No Flow saved data under $WowDir yet. /reload in game first, or pass -Account."; exit 1 }
    $From = Join-Path $WowDir "WTF\Account\$Account\SavedVariables\Flow.lua"
}
if (-not (Test-Path $From)) { Write-Host "No saved data at $From."; exit 1 }
$text = Get-Content $From -Raw

# A ["name"] = { ... } table in $src (the first one), without its braces.
function Get-Block([string]$src, [string]$name) {
    $m = [regex]::Match($src, '\["' + $name + '"\]\s*=\s*\{')
    if (-not $m.Success) { return $null }
    $i = $m.Index + $m.Length; $depth = 1
    while ($i -lt $src.Length -and $depth -gt 0) {
        $ch = $src[$i]
        if ($ch -eq '"') { $i++; while ($i -lt $src.Length -and $src[$i] -ne '"') { if ($src[$i] -eq '\') { $i++ }; $i++ } }
        elseif ($ch -eq '{') { $depth++ } elseif ($ch -eq '}') { $depth-- }
        $i++
    }
    return $src.Substring($m.Index + $m.Length, $i - ($m.Index + $m.Length) - 1)
}
function Get-LuaList([string]$body) {
    [regex]::Matches($body, '"((?:[^"\\]|\\.)*)",') | ForEach-Object { $_.Groups[1].Value -replace '\\"', '"' -replace '\\\\', '\' }
}

$share = Get-Block $text 'share'
$list = if ($share) { Get-Block $share 'facts' } else { $null }
if (-not $list) {
    Write-Host "No game facts shared in $From."
    Write-Host "In game: /flow places share, then /reload (the game saves the list on /reload), then run this again."
    exit 1
}
$lines = @(Get-LuaList $list)

# --- Reading and checking the shared lines -----------------------------------
# A name that goes into Lua code: printable, no quotes or backslashes, not too long.
function Test-Name([string]$s) { return ($s.Length -ge 1 -and $s.Length -le 64 -and $s -notmatch '[\x00-\x1f"\\|]') }
function Test-Class([string]$s) { return ($s -cmatch '^[A-Z]{3,12}$') }
function Test-Coord([string]$s) {
    $v = 0.0
    if (-not [double]::TryParse($s, [System.Globalization.NumberStyles]::Float, $inv, [ref]$v)) { return $null }
    if ($v -lt 0 -or $v -gt 1) { return $null }
    return [math]::Round($v, 4)
}

# A U line: U|quest|first|3,4|41|lo|hi|attacker|thing|again (0 or empty: not known). $null when it isn't right.
function Read-Waves($f) {
    $v = @{}
    foreach ($p in @(@('quest', 1, 1, 9999999), @('first', 2, 0, 3600), @('lo', 5, 0, 90), @('hi', 6, 0, 90), @('again', 9, 0, 3600))) {
        $x = 0
        if (-not [int]::TryParse($f[$p[1]], [ref]$x) -or $x -lt $p[2] -or $x -gt $p[3]) { return $null }
        $v[$p[0]] = $x
    }
    if ($f[3] -notmatch '^(\d{1,3}(,\d{1,3}){0,9})?$' -or $f[4] -notmatch '^(\d{1,4}(,\d{1,4}){0,9})?$' -or $v.lo -gt $v.hi) { return $null }
    if (($f[7] -ne '' -and -not (Test-Name $f[7])) -or ($f[8] -ne '' -and -not (Test-Name $f[8])) -or ($f[3] -eq '' -and $v.again -eq 0)) { return $null }
    $v.n = @($f[3] -split ',' | Where-Object { $_ } | ForEach-Object { [int]$_ })
    $v.gaps = @($f[4] -split ',' | Where-Object { $_ } | ForEach-Object { [int]$_ })
    $v.foe = $f[7]; $v.thing = $f[8]
    return $v
}
# Two of one quest as one: the most seen in each wave, the soonest it came (as SL.Merge in StartedLog.lua).
function Merge-Waves($into, $e) {
    foreach ($k in 'first', 'lo', 'again') { if ($e[$k] -gt 0 -and ($into[$k] -eq 0 -or $e[$k] -lt $into[$k])) { $into[$k] = $e[$k] } }
    if ($e.hi -gt $into.hi) { $into.hi = $e.hi }
    foreach ($k in 'foe', 'thing') { if (-not $into[$k]) { $into[$k] = $e[$k] } }
    $n = @($into.n); for ($i = 0; $i -lt $e.n.Count; $i++) { if ($i -ge $n.Count) { $n += $e.n[$i] } elseif ($e.n[$i] -gt $n[$i]) { $n[$i] = $e.n[$i] } }
    $g = @($into.gaps); for ($i = 0; $i -lt $e.gaps.Count; $i++) { if ($i -ge $g.Count) { $g += $e.gaps[$i] } elseif ($e.gaps[$i] -lt $g[$i]) { $g[$i] = $e.gaps[$i] } }
    $into.n = $n; $into.gaps = $g
}
function Format-Waves($w) {
    return 'U|{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}' -f $w.quest, $w.first, ($w.n -join ','), ($w.gaps -join ','), $w.lo, $w.hi, $w.foe, $w.thing, $w.again
}

$inSpells = @{}; $inLacks = @{}; $inSpots = @{}; $inFirst = @{}; $inOffers = @{}; $inRep = @{}; $inNone = @{}; $inGivers = @{}; $inFoes = @{}; $inLevels = @{}; $inXp = @{}; $inTalent = @{}; $inProf = @{}; $inWalk = @{}; $inLead = @{}; $inPick = @{}; $inSells = @{}; $inStart = @{}; $inWaves = @{}; $bad = 0
foreach ($l in $lines) {
    $f = $l -split '\|'
    if ($f[0] -eq 'T' -and $f.Count -eq 3) {
        # A spell red at the trainer until you take its talent (Flow 0.35.1032, Trainer.lua TR.TalentGated).
        if (-not (Test-Class $f[1]) -or -not (Test-Name $f[2])) { $bad++; continue }
        $inTalent[$f[1] + '|' + $f[2]] = @{ class = $f[1]; name = $f[2] }
    } elseif ($f[0] -eq 'S' -and $f.Count -eq 6) {
        $level = 0; $cost = 0
        if (-not (Test-Class $f[1]) -or -not (Test-Name $f[2]) -or ($f[3] -ne '' -and -not (Test-Name $f[3])) `
            -or -not [int]::TryParse($f[4], [ref]$level) -or -not [int]::TryParse($f[5], [ref]$cost) `
            -or $level -lt 0 -or $level -gt 80 -or $cost -lt 0) { $bad++; continue }
        $key = $f[1] + '|' + $f[2] + '|' + $f[3]
        $inSpells[$key] = @{ class = $f[1]; name = $f[2]; rank = $f[3]; level = $level; cost = $cost }
    } elseif ($f[0] -eq 'L' -and $f.Count -eq 4) {
        $level = 0
        if (-not (Test-Class $f[1]) -or -not (Test-Name $f[2]) -or -not [int]::TryParse($f[3], [ref]$level) -or $level -lt 1 -or $level -gt 80) { $bad++; continue }
        $inLacks[$f[1] + '|' + $f[2]] = @{ class = $f[1]; name = $f[2]; level = $level }
    } elseif ($f[0] -eq 'P' -and $f.Count -eq 4) {
        # A recipe a profession trainer's whole list, read at that skill, didn't have (Flow 0.35.1049, RecipeSources.lua).
        $skill = 0
        if (-not (Test-Name $f[1]) -or -not (Test-Name $f[2]) -or -not [int]::TryParse($f[3], [ref]$skill) -or $skill -lt 1 -or $skill -gt 450) { $bad++; continue }
        $inProf[$f[1] + '|' + $f[2]] = @{ prof = $f[1]; name = $f[2]; skill = $skill }
    } elseif ($f[0] -eq 'F' -and $f.Count -eq 4) {
        # The level a trainer first teaches a spell (Flow 0.35.310).
        $level = 0
        if (-not (Test-Class $f[1]) -or -not (Test-Name $f[2]) -or -not [int]::TryParse($f[3], [ref]$level) -or $level -lt 1 -or $level -gt 80) { $bad++; continue }
        $inFirst[$f[1] + '|' + $f[2]] = @{ class = $f[1]; name = $f[2]; level = $level }
    } elseif ($f[0] -eq 'Q' -and $f.Count -eq 6) {
        $quest = 0; $map = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[3], [ref]$map) -or $map -le 0) { $bad++; continue }
        if ($f[2] -ne 'done' -and $f[2] -notmatch '^\d{1,2}$') { $bad++; continue }
        $x = Test-Coord $f[4]; $y = Test-Coord $f[5]
        if ($null -eq $x -or $null -eq $y) { $bad++; continue }
        $key = "$quest|$($f[2])"
        if (-not $inSpots.ContainsKey($key)) { $inSpots[$key] = New-Object System.Collections.ArrayList }
        [void]$inSpots[$key].Add(@{ map = $map; x = $x; y = $y })
    } elseif ($f[0] -eq 'O' -and $f.Count -eq 8) {
        # A quest an NPC offers that the quest data doesn't have (Flow 0.35.793, NewQuests.lua).
        $quest = 0; $npc = 0; $level = 0; $map = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[2], [ref]$npc) -or $npc -le 0 `
            -or -not [int]::TryParse($f[3], [ref]$level) -or $level -lt 0 -or $level -gt 80 `
            -or -not [int]::TryParse($f[4], [ref]$map) -or $map -le 0 -or -not (Test-Name $f[7])) { $bad++; continue }
        $x = Test-Coord $f[5]; $y = Test-Coord $f[6]
        if ($null -eq $x -or $null -eq $y) { $bad++; continue }
        $inOffers["$quest"] = @{ quest = $quest; npc = $npc; level = $level; map = $map; x = $x; y = $y; title = $f[7] }
    } elseif ($f[0] -eq 'R' -and $f.Count -eq 7) {
        # What a creature's kill does to a faction's reputation (Flow 0.35.841, RepKill.lua): a loss is below 0.
        $npc = 0; $lo = 0; $hi = 0
        if (-not [int]::TryParse($f[1], [ref]$npc) -or $npc -le 0 -or -not (Test-Name $f[2]) `
            -or -not [int]::TryParse($f[3], [ref]$lo) -or -not [int]::TryParse($f[4], [ref]$hi) -or $lo -gt $hi `
            -or [math]::Abs($lo) -gt 100000 -or [math]::Abs($hi) -gt 100000 -or ($f[5] -ne '0' -and $f[5] -ne '1') `
            -or ($f[6] -ne '' -and -not (Test-Name $f[6]))) { $bad++; continue }
        $key = "$npc|$($f[2])"
        if ($inRep.ContainsKey($key)) { $o = $inRep[$key]; $o.lo = [math]::Min($o.lo, $lo); $o.hi = [math]::Max($o.hi, $hi) }
        else { $inRep[$key] = @{ npc = $npc; faction = $f[2]; lo = $lo; hi = $hi; b = [int]$f[5]; name = $f[6] } }
    } elseif ($f[0] -eq 'N' -and $f.Count -eq 4) {
        # A creature seen to give no reputation in that many kills.
        $npc = 0; $kills = 0
        if (-not [int]::TryParse($f[1], [ref]$npc) -or $npc -le 0 -or -not [int]::TryParse($f[2], [ref]$kills) -or $kills -lt 1 `
            -or ($f[3] -ne '' -and -not (Test-Name $f[3]))) { $bad++; continue }
        $inNone["$npc"] = @{ npc = $npc; kills = $kills; name = $f[3] }
    } elseif ($f[0] -eq 'A' -and $f.Count -eq 4) {
        # The strongest enemy that attacked an escort (Flow 0.35.869, EscortFoes.lua).
        $quest = 0; $lv = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[2], [ref]$lv) -or $lv -lt 1 -or $lv -gt 90 `
            -or ($f[3] -ne '' -and -not (Test-Name $f[3]))) { $bad++; continue }
        if (-not $inFoes.ContainsKey("$quest") -or $inFoes["$quest"].hi -lt $lv) { $inFoes["$quest"] = @{ quest = $quest; hi = $lv; name = $f[3] } }
    } elseif ($f[0] -eq 'B' -and $f.Count -eq 3) {
        # A quest offered without the one the data puts before it (LeadIns.lua): two quest numbers.
        $quest = 0; $before = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[2], [ref]$before) -or $before -le 0 -or $before -eq $quest) { $bad++; continue }
        $inLead["$quest|$before"] = @{ quest = $quest; before = $before }
    } elseif ($f[0] -eq 'E' -and $f.Count -eq 2) {
        # A quest that starts at once (Flow 26.53.31, StartsNow.lua): its number.
        $quest = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0) { $bad++; continue }
        $inStart["$quest"] = $quest
    } elseif ($f[0] -eq 'U' -and $f.Count -eq 10) {
        # The attackers' waves of a quest that starts at once, and how soon its thing could be used again (Flow 26.53.232, StartedLog.lua).
        $w = Read-Waves $f
        if ($null -eq $w) { $bad++; continue }
        $key = "$($w.quest)"
        if ($inWaves.ContainsKey($key)) { Merge-Waves $inWaves[$key] $w } else { $inWaves[$key] = $w }
    } elseif ($f[0] -eq 'V' -and $f.Count -eq 9) {
        # Who sells a recipe, or something a guide of Flow's buys (Flow 26.53.11, Crafting/Sellers.lua).
        $item = 0; $npc = 0; $map = 0; $price = 0
        if (-not [int]::TryParse($f[1], [ref]$item) -or $item -le 0 -or -not [int]::TryParse($f[2], [ref]$npc) -or $npc -le 0 `
            -or -not [int]::TryParse($f[3], [ref]$map) -or $map -le 0 -or -not [int]::TryParse($f[6], [ref]$price) -or $price -lt 0 `
            -or $f[7] -cnotmatch '^(A|H|AH)?$' -or -not (Test-Name $f[8])) { $bad++; continue }
        $x = Test-Coord $f[4]; $y = Test-Coord $f[5]
        if ($null -eq $x -or $null -eq $y) { $bad++; continue }
        $inSells["$item|$npc"] = @{ item = $item; npc = $npc; map = $map; x = $x; y = $y; price = $price; f = $f[7]; name = $f[8] }
    } elseif ($f[0] -eq 'I' -and $f.Count -eq 6) {
        # Where a quest's thing lies inside a dungeon (Flow 26.52.120, Nav/DungeonPickups.lua): the boss beaten before it
        # (0 = none), what it lay in (may be empty).
        $quest = 0; $index = 0; $boss = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[2], [ref]$index) -or $index -lt 1 -or $index -gt 20 `
            -or -not (Test-Name $f[3]) -or -not [int]::TryParse($f[4], [ref]$boss) -or $boss -lt 0 -or ($f[5] -ne '' -and -not (Test-Name $f[5]))) { $bad++; continue }
        $inPick["$quest|$index|$($f[3])"] = @{ quest = $quest; index = $index; area = $f[3]; boss = $boss; name = $f[5] }
    } elseif ($f[0] -eq 'W' -and ($f.Count -eq 4 -or $f.Count -eq 6)) {
        # How long a walking group takes to come round, and from one end to the other, in seconds; 0 = not known (Flow 26.51.7, GiverEnds.lua).
        # Flow 26.51.26 (WalkerLog.lua) adds two when known: seconds until they came back by the other way, and the way they offer their quest.
        $npc = 0; $lap = 0; $half = 0; $back = 0; $way = ''
        if (-not [int]::TryParse($f[1], [ref]$npc) -or $npc -le 0 -or -not [int]::TryParse($f[2], [ref]$lap) -or $lap -lt 0 -or $lap -gt 14400 `
            -or -not [int]::TryParse($f[3], [ref]$half) -or $half -lt 0 -or $half -gt 7200) { $bad++; continue }
        if ($f.Count -eq 6) {
            if (-not [int]::TryParse($f[4], [ref]$back) -or $back -lt 0 -or $back -gt 14400 -or $f[5] -notmatch '^(north|south|east|west)?$') { $bad++; continue }
            $way = $f[5]
        }
        if ($lap -eq 0 -and $half -eq 0 -and $back -eq 0 -and $way -eq '') { $bad++; continue }
        $inWalk["$npc"] = @{ npc = $npc; lap = $lap; half = $half; back = $back; way = $way }
    } elseif ($f[0] -eq 'D' -and $f.Count -eq 5) {
        # A dungeon's levels as the game listed them (Flow 0.35.957, Nav/DungeonLevels.lua): hi 0 = no top given.
        $area = 0; $lo = 0; $hi = 0
        if (-not [int]::TryParse($f[1], [ref]$area) -or $area -le 0 -or ($f[2] -ne '' -and $f[2] -notmatch '^[A-Za-z][A-Za-z ''-]{0,39}$') `
            -or -not [int]::TryParse($f[3], [ref]$lo) -or $lo -lt 1 -or $lo -gt 90 `
            -or -not [int]::TryParse($f[4], [ref]$hi) -or $hi -lt 0 -or $hi -gt 90 -or ($hi -ne 0 -and $hi -lt $lo)) { $bad++; continue }
        $inLevels["$area|$($f[2])"] = @{ area = $area; wing = $f[2]; lo = $lo; hi = $hi }
    } elseif ($f[0] -eq 'X' -and $f.Count -eq 5) {
        # What an XP buff's own text said (Flow 0.35.1030, Boons.lua): boon, percent, on what, seconds.
        $pct = 0.0; $secs = 0
        if ($f[1] -notmatch '^[A-Za-z]{1,24}$' -or -not [double]::TryParse($f[2], [System.Globalization.NumberStyles]::Float, $inv, [ref]$pct) `
            -or $pct -le 0 -or $pct -gt 100 -or $f[3] -notmatch '^(all|kills|quests)$' `
            -or -not [int]::TryParse($f[4], [ref]$secs) -or $secs -lt 0 -or $secs -gt 86400) { $bad++; continue }
        $inXp[$f[1]] = @{ key = $f[1]; pct = $pct; on = $f[3]; secs = $secs }
    } elseif ($f[0] -eq 'G' -and $f.Count -eq 7) {
        # Where a giver who walks a path offered a quest (said 1) or had none on offer (said 0) (Flow 0.35.867, WhoGives.lua).
        $quest = 0; $npc = 0; $map = 0
        if (-not [int]::TryParse($f[1], [ref]$quest) -or $quest -le 0 -or -not [int]::TryParse($f[2], [ref]$npc) -or $npc -le 0 `
            -or ($f[3] -ne '0' -and $f[3] -ne '1') -or -not [int]::TryParse($f[4], [ref]$map) -or $map -le 0) { $bad++; continue }
        $x = Test-Coord $f[5]; $y = Test-Coord $f[6]
        if ($null -eq $x -or $null -eq $y) { $bad++; continue }
        $key = "$quest|$($f[3])"
        if (-not $inGivers.ContainsKey($key)) { $inGivers[$key] = New-Object System.Collections.ArrayList }
        [void]$inGivers[$key].Add(@{ npc = $npc; map = $map; x = $x; y = $y })
    } else { $bad++ }
}

# --- What Flow already ships --------------------------------------------------
$spells = @{}; $lacks = @{}; $spots = @{}; $first = @{}; $offers = @{}; $rep = @{}; $none = @{}; $givers = @{}; $foes = @{}; $levels = @{}; $xp = @{}; $talent = @{}; $prof = @{}; $walk = @{}; $lead = @{}; $pick = @{}; $sells = @{}; $start = @{}; $waves = @{}
if (Test-Path $Out) {
    foreach ($l in (Get-Content $Out -Encoding UTF8)) {
        $m = [regex]::Match($l, '^\s*-- T\|([A-Z]+)\|([^|]+?)\s*$')
        if ($m.Success) {
            $talent[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ class = $m.Groups[1].Value; name = $m.Groups[2].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- R\|(\d+)\|([^|]+)\|(-?\d+)\|(-?\d+)\|([01])\|(.*?)\s*$')
        if ($m.Success) {
            $rep[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ npc = [int]$m.Groups[1].Value; faction = $m.Groups[2].Value
                lo = [int]$m.Groups[3].Value; hi = [int]$m.Groups[4].Value; b = [int]$m.Groups[5].Value; name = $m.Groups[6].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- W\|(\d+)\|(\d+)\|(\d+)(?:\|(\d+)\|([a-z]*))?\s*$')
        if ($m.Success) {
            $walk[$m.Groups[1].Value] = @{ npc = [int]$m.Groups[1].Value; lap = [int]$m.Groups[2].Value; half = [int]$m.Groups[3].Value
                back = $(if ($m.Groups[4].Success) { [int]$m.Groups[4].Value } else { 0 }); way = $m.Groups[5].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- D\|(\d+)\|([^|]*)\|(\d+)\|(\d+)\s*$')
        if ($m.Success) {
            $levels[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ area = [int]$m.Groups[1].Value; wing = $m.Groups[2].Value
                lo = [int]$m.Groups[3].Value; hi = [int]$m.Groups[4].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- X\|([A-Za-z]+)\|([\d.]+)\|(all|kills|quests)\|(\d+)\s*$')
        if ($m.Success) {
            $xp[$m.Groups[1].Value] = @{ key = $m.Groups[1].Value; pct = [double]::Parse($m.Groups[2].Value, $inv); on = $m.Groups[3].Value; secs = [int]$m.Groups[4].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- B\|(\d+)\|(\d+)\s*$')
        if ($m.Success) {
            $lead[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ quest = [int]$m.Groups[1].Value; before = [int]$m.Groups[2].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- E\|(\d+)\s*$')
        if ($m.Success) { $start[$m.Groups[1].Value] = [int]$m.Groups[1].Value; continue }
        $m = [regex]::Match($l, '^\s*-- (U\|.*?)\s*$')
        if ($m.Success) {
            $u = $m.Groups[1].Value -split '\|'
            $w = $(if ($u.Count -eq 10) { Read-Waves $u } else { $null })
            if ($null -ne $w) { $waves["$($w.quest)"] = $w }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- V\|(\d+)\|(\d+)\|(\d+)\|([\d.]+)\|([\d.]+)\|(\d+)\|([AH]*)\|(.+?)\s*$')
        if ($m.Success) {
            $sells[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ item = [int]$m.Groups[1].Value; npc = [int]$m.Groups[2].Value
                map = [int]$m.Groups[3].Value; x = [double]::Parse($m.Groups[4].Value, $inv); y = [double]::Parse($m.Groups[5].Value, $inv)
                price = [int]$m.Groups[6].Value; f = $m.Groups[7].Value; name = $m.Groups[8].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- I\|(\d+)\|(\d+)\|([^|]+)\|(\d+)\|(.*?)\s*$')
        if ($m.Success) {
            $pick[$m.Groups[1].Value + '|' + $m.Groups[2].Value + '|' + $m.Groups[3].Value] = @{ quest = [int]$m.Groups[1].Value
                index = [int]$m.Groups[2].Value; area = $m.Groups[3].Value; boss = [int]$m.Groups[4].Value; name = $m.Groups[5].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- A\|(\d+)\|(\d+)\|(.*?)\s*$')
        if ($m.Success) {
            $foes[$m.Groups[1].Value] = @{ quest = [int]$m.Groups[1].Value; hi = [int]$m.Groups[2].Value; name = $m.Groups[3].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- G\|(\d+)\|(\d+)\|([01])\|(\d+)\|([\d.]+)\|([\d.]+)\s*$')
        if ($m.Success) {
            $key = $m.Groups[1].Value + '|' + $m.Groups[3].Value
            if (-not $givers.ContainsKey($key)) { $givers[$key] = New-Object System.Collections.ArrayList }
            [void]$givers[$key].Add(@{ npc = [int]$m.Groups[2].Value; map = [int]$m.Groups[4].Value
                x = [double]::Parse($m.Groups[5].Value, $inv); y = [double]::Parse($m.Groups[6].Value, $inv) })
            continue
        }
        $m = [regex]::Match($l, '^\s*-- N\|(\d+)\|(\d+)\|(.*?)\s*$')
        if ($m.Success) {
            $none[$m.Groups[1].Value] = @{ npc = [int]$m.Groups[1].Value; kills = [int]$m.Groups[2].Value; name = $m.Groups[3].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- S\|([A-Z]+)\|([^|]*)\|([^|]*)\|(\d+)\|(\d+)\s*$')
        if ($m.Success) {
            $spells[$m.Groups[1].Value + '|' + $m.Groups[2].Value + '|' + $m.Groups[3].Value] = @{
                class = $m.Groups[1].Value; name = $m.Groups[2].Value; rank = $m.Groups[3].Value
                level = [int]$m.Groups[4].Value; cost = [int]$m.Groups[5].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- P\|([^|]+)\|([^|]+)\|(\d+)\s*$')
        if ($m.Success) {
            $prof[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ prof = $m.Groups[1].Value; name = $m.Groups[2].Value; skill = [int]$m.Groups[3].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- L\|([A-Z]+)\|([^|]*)\|(\d+)\s*$')
        if ($m.Success) {
            $lacks[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ class = $m.Groups[1].Value; name = $m.Groups[2].Value; level = [int]$m.Groups[3].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- F\|([A-Z]+)\|([^|]*)\|(\d+)\s*$')
        if ($m.Success) {
            $first[$m.Groups[1].Value + '|' + $m.Groups[2].Value] = @{ class = $m.Groups[1].Value; name = $m.Groups[2].Value; level = [int]$m.Groups[3].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- O\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|([\d.]+)\|([\d.]+)\|(.+?)\s*$')
        if ($m.Success) {
            $offers[$m.Groups[1].Value] = @{ quest = [int]$m.Groups[1].Value; npc = [int]$m.Groups[2].Value; level = [int]$m.Groups[3].Value
                map = [int]$m.Groups[4].Value; x = [double]::Parse($m.Groups[5].Value, $inv); y = [double]::Parse($m.Groups[6].Value, $inv); title = $m.Groups[7].Value }
            continue
        }
        $m = [regex]::Match($l, '^\s*-- Q\|(\d+)\|(\w+)\|(\d+)\|([\d.]+)\|([\d.]+)\s*$')
        if ($m.Success) {
            $key = $m.Groups[1].Value + '|' + $m.Groups[2].Value
            if (-not $spots.ContainsKey($key)) { $spots[$key] = New-Object System.Collections.ArrayList }
            [void]$spots[$key].Add(@{ map = [int]$m.Groups[3].Value; x = [double]::Parse($m.Groups[4].Value, $inv); y = [double]::Parse($m.Groups[5].Value, $inv) })
        }
    }
}

# --- Merge --------------------------------------------------------------------
# A trainer line: the lowest level and price seen win. A lack: the highest
# level seen; dropped once any trainer lists the spell. A spot: added unless
# one is already right there, at most six per objective.
$added = 0; $updated = 0
foreach ($key in $inSpells.Keys) {
    $n = $inSpells[$key]
    if (-not $spells.ContainsKey($key)) { $spells[$key] = $n; $added++; continue }
    $o = $spells[$key]
    $changed = $false
    if ($n.level -gt 0 -and ($o.level -eq 0 -or $n.level -lt $o.level)) { $o.level = $n.level; $changed = $true }
    if ($n.cost -gt 0 -and ($o.cost -eq 0 -or $n.cost -lt $o.cost)) { $o.cost = $n.cost; $changed = $true }
    if ($changed) { $updated++ }
}
# A recipe a profession trainer doesn't teach: the highest skill a whole list was read at without it.
foreach ($key in $inProf.Keys) {
    $n = $inProf[$key]
    if (-not $prof.ContainsKey($key)) { $prof[$key] = $n; $added++ }
    elseif ($n.skill -gt $prof[$key].skill) { $prof[$key].skill = $n.skill; $updated++ }
}
# A first level: the lowest seen.
foreach ($key in $inFirst.Keys) {
    $n = $inFirst[$key]
    if (-not $first.ContainsKey($key)) { $first[$key] = $n; $added++ }
    elseif ($n.level -lt $first[$key].level) { $first[$key].level = $n.level; $updated++ }
}
foreach ($key in $inLacks.Keys) {
    $n = $inLacks[$key]
    if (-not $lacks.ContainsKey($key)) { $lacks[$key] = $n; $added++ }
    elseif ($n.level -gt $lacks[$key].level) { $lacks[$key].level = $n.level; $updated++ }
}
foreach ($key in $inTalent.Keys) { if (-not $talent.ContainsKey($key)) { $talent[$key] = $inTalent[$key]; $added++ } }
$taught = @{}
foreach ($s in $spells.Values) { $taught[$s.class + '|' + $s.name] = $true }
foreach ($key in @($lacks.Keys)) { if ($taught.ContainsKey($key)) { $lacks.Remove($key); $updated++ } }
foreach ($key in $inSpots.Keys) {
    if (-not $spots.ContainsKey($key)) { $spots[$key] = New-Object System.Collections.ArrayList }
    foreach ($p in $inSpots[$key]) {
        $near = $spots[$key] | Where-Object { $_.map -eq $p.map -and [math]::Abs($_.x - $p.x) -lt 0.02 -and [math]::Abs($_.y - $p.y) -lt 0.02 }
        if (-not $near -and $spots[$key].Count -lt 6) { [void]$spots[$key].Add($p); $added++ }
    }
}

# A quest an NPC offers: the first one shared stays; a level it lacked is filled in.
foreach ($key in $inOffers.Keys) {
    $n = $inOffers[$key]
    if (-not $offers.ContainsKey($key)) { $offers[$key] = $n; $added++ }
    elseif ($offers[$key].level -eq 0 -and $n.level -gt 0) { $offers[$key].level = $n.level; $updated++ }
}
# Reputation a kill: a base amount (no bonus) wins over one seen with a bonus; otherwise the lowest and
# highest seen. A creature seen to give none: the most kills seen, and dropped once it's known to give any.
foreach ($key in $inRep.Keys) {
    $n = $inRep[$key]
    if (-not $rep.ContainsKey($key)) { $rep[$key] = $n; $added++; continue }
    $o = $rep[$key]
    if ($o.b -eq 1 -and $n.b -eq 0) { $rep[$key] = $n; $updated++; continue }
    if ($o.b -eq 0 -and $n.b -eq 1) { continue }
    $changed = $false
    if ($n.lo -lt $o.lo) { $o.lo = $n.lo; $changed = $true }
    if ($n.hi -gt $o.hi) { $o.hi = $n.hi; $changed = $true }
    if (-not $o.name -and $n.name) { $o.name = $n.name; $changed = $true }
    if ($changed) { $updated++ }
}
foreach ($key in $inNone.Keys) {
    $n = $inNone[$key]
    if (-not $none.ContainsKey($key)) { $none[$key] = $n; $added++ }
    elseif ($n.kills -gt $none[$key].kills) { $none[$key].kills = $n.kills; $updated++ }
}
# An escort's attacker: the highest level seen.
foreach ($key in $inFoes.Keys) {
    $n = $inFoes[$key]
    if (-not $foes.ContainsKey($key)) { $foes[$key] = $n; $added++ }
    elseif ($n.hi -gt $foes[$key].hi) { $foes[$key] = $n; $updated++ }
}
foreach ($key in $inLead.Keys) { if (-not $lead.ContainsKey($key)) { $lead[$key] = $inLead[$key]; $added++ } }
foreach ($key in $inStart.Keys) { if (-not $start.ContainsKey($key)) { $start[$key] = $inStart[$key]; $added++ } }
foreach ($key in $inWaves.Keys) {
    if (-not $waves.ContainsKey($key)) { $waves[$key] = $inWaves[$key]; $added++; continue }
    $before = Format-Waves $waves[$key]
    Merge-Waves $waves[$key] $inWaves[$key]
    if ((Format-Waves $waves[$key]) -ne $before) { $added++ }
}
# A seller: added, or the latest price, and both sides once each has bought there.
foreach ($key in $inSells.Keys) {
    $n = $inSells[$key]
    if (-not $sells.ContainsKey($key)) { $sells[$key] = $n; $added++; continue }
    $o = $sells[$key]; $changed = $false
    if ($n.price -gt 0 -and $n.price -ne $o.price) { $o.price = $n.price; $changed = $true }
    if ($n.f -and $o.f -ne 'AH' -and $n.f -ne $o.f) { $o.f = $(if ($o.f) { 'AH' } else { $n.f }); $changed = $true }
    if ($changed) { $updated++ }
}
# A thing picked up in a dungeon: a place not known yet is added; one that is gets the boss or the object it lacked.
foreach ($key in $inPick.Keys) {
    $n = $inPick[$key]
    if (-not $pick.ContainsKey($key)) { $pick[$key] = $n; $added++; continue }
    $o = $pick[$key]; $changed = $false
    if ($o.boss -eq 0 -and $n.boss -ne 0) { $o.boss = $n.boss; $changed = $true }
    if (-not $o.name -and $n.name) { $o.name = $n.name; $changed = $true }
    if ($changed) { $updated++ }
}
# An XP buff's text: the game's latest word wins.
foreach ($key in $inXp.Keys) {
    $x = $inXp[$key]
    if (-not $xp.ContainsKey($key)) { $xp[$key] = $x; $added++ }
    elseif ($x.pct -ne $xp[$key].pct -or $x.on -ne $xp[$key].on -or $x.secs -ne $xp[$key].secs) { $xp[$key] = $x; $updated++ }
}
# A walking group's times round: the latest word wins, a time not known (0) kept from before.
foreach ($key in $inWalk.Keys) {
    $n = $inWalk[$key]
    if (-not $walk.ContainsKey($key)) { $walk[$key] = $n; $added++; continue }
    $o = $walk[$key]; $changed = $false
    if ($n.lap -gt 0 -and $n.lap -ne $o.lap) { $o.lap = $n.lap; $changed = $true }
    if ($n.half -gt 0 -and $n.half -ne $o.half) { $o.half = $n.half; $changed = $true }
    if ($n.back -gt 0 -and ($o.back -le 0 -or $n.back -lt $o.back)) { $o.back = $n.back; $changed = $true }   # (the quickest seen)
    if ($n.way -and $n.way -ne $o.way) { $o.way = $n.way; $changed = $true }
    if ($changed) { $updated++ }
}
# A dungeon's levels: the game's latest word wins.
foreach ($key in $inLevels.Keys) {
    $n = $inLevels[$key]
    if (-not $levels.ContainsKey($key)) { $levels[$key] = $n; $added++ }
    elseif ($n.lo -ne $levels[$key].lo -or $n.hi -ne $levels[$key].hi) { $levels[$key] = $n; $updated++ }
}
# A giver's spot: added unless one is already right there, at most four per quest and kind.
foreach ($key in $inGivers.Keys) {
    if (-not $givers.ContainsKey($key)) { $givers[$key] = New-Object System.Collections.ArrayList }
    foreach ($p in $inGivers[$key]) {
        $near = $givers[$key] | Where-Object { $_.map -eq $p.map -and [math]::Abs($_.x - $p.x) -lt 0.02 -and [math]::Abs($_.y - $p.y) -lt 0.02 }
        if (-not $near -and $givers[$key].Count -lt 4) { [void]$givers[$key].Add($p); $added++ }
    }
}
$gives = @{}
foreach ($r in $rep.Values) { $gives["$($r.npc)"] = $true }
foreach ($key in @($none.Keys)) { if ($gives.ContainsKey($key)) { $none.Remove($key); $updated++ } }
$spotCount = 0
foreach ($v in $spots.Values) { $spotCount += $v.Count }
Write-Host ("From {0}: {1} facts shared ({2} skipped as not valid)." -f $From, $lines.Count, $bad)
Write-Host ("Learned\Facts.lua: {0} added, {1} updated; {2} trainer lines, {3} missing spells, {4} quest spots and {5} reputation-a-kill facts in all." -f $added, $updated, $spells.Count, $lacks.Count, $spotCount, ($rep.Count + $none.Count))
if ($added + $updated -eq 0) { Write-Host "Nothing new: Flow already has all of these."; exit 0 }
if ($DryRun) { Write-Host "(dry run: nothing written)"; exit 0 }

# --- Write it (sorted, so the same data always gives the same file) ----------
# Each fact is written twice: as a "-- S|..." comment line this script reads
# back, and as the Lua the game loads.
function Format-Num([double]$v) { return $v.ToString('0.0000', $inv) }
function Sorted($keys) { return @($keys | Sort-Object { $_ } -Culture $inv) }
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('-- GENERATED by tools/share-facts.ps1 from game facts Flow players shared')
[void]$sb.AppendLine('-- (/flow places share; docs/SHARE-PLACES.md). Do not edit by hand: run the')
[void]$sb.AppendLine('-- script. Game facts only: what class trainers teach (spell, rank, level,')
[void]$sb.AppendLine('-- price), spells they don''t have, where quests were done, and what a creature''s')
[void]$sb.AppendLine('-- kill gives in reputation. Nothing about the players.')
foreach ($key in (Sorted $spells.Keys)) { $s = $spells[$key]; [void]$sb.AppendLine(('-- S|{0}|{1}|{2}|{3}|{4}' -f $s.class, $s.name, $s.rank, $s.level, $s.cost)) }
foreach ($key in (Sorted $lacks.Keys)) { $s = $lacks[$key]; [void]$sb.AppendLine(('-- L|{0}|{1}|{2}' -f $s.class, $s.name, $s.level)) }
foreach ($key in (Sorted $first.Keys)) { $s = $first[$key]; [void]$sb.AppendLine(('-- F|{0}|{1}|{2}' -f $s.class, $s.name, $s.level)) }
foreach ($key in (Sorted $talent.Keys)) { $s = $talent[$key]; [void]$sb.AppendLine(('-- T|{0}|{1}' -f $s.class, $s.name)) }
foreach ($key in (Sorted $prof.Keys)) { $s = $prof[$key]; [void]$sb.AppendLine(('-- P|{0}|{1}|{2}' -f $s.prof, $s.name, $s.skill)) }
foreach ($key in (Sorted $spots.Keys)) {
    $parts = $key -split '\|'
    foreach ($p in $spots[$key]) { [void]$sb.AppendLine(('-- Q|{0}|{1}|{2}|{3}|{4}' -f $parts[0], $parts[1], $p.map, (Format-Num $p.x), (Format-Num $p.y))) }
}
$levelKeys = @($levels.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { ($_ -split '\|')[1] })
foreach ($key in $levelKeys) { $e = $levels[$key]; [void]$sb.AppendLine(('-- D|{0}|{1}|{2}|{3}' -f $e.area, $e.wing, $e.lo, $e.hi)) }
foreach ($key in (Sorted $xp.Keys)) { $x = $xp[$key]; [void]$sb.AppendLine(('-- X|{0}|{1}|{2}|{3}' -f $x.key, $x.pct.ToString($inv), $x.on, $x.secs)) }
$offerKeys = @($offers.Keys | Sort-Object { [int]$_ })
$repKeys = @($rep.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { ($_ -split '\|', 2)[1] })
foreach ($key in $repKeys) { $r = $rep[$key]; [void]$sb.AppendLine(('-- R|{0}|{1}|{2}|{3}|{4}|{5}' -f $r.npc, $r.faction, $r.lo, $r.hi, $r.b, $r.name)) }
$noneKeys = @($none.Keys | Sort-Object { [int]$_ })
foreach ($key in $noneKeys) { $r = $none[$key]; [void]$sb.AppendLine(('-- N|{0}|{1}|{2}' -f $r.npc, $r.kills, $r.name)) }
$foeKeys = @($foes.Keys | Sort-Object { [int]$_ })
foreach ($key in $foeKeys) { $e = $foes[$key]; [void]$sb.AppendLine(('-- A|{0}|{1}|{2}' -f $e.quest, $e.hi, $e.name)) }
$leadKeys = @($lead.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { [int](($_ -split '\|')[1]) })
foreach ($key in $leadKeys) { [void]$sb.AppendLine("-- B|$key") }
$startKeys = @($start.Values | Sort-Object)
foreach ($quest in $startKeys) { [void]$sb.AppendLine("-- E|$quest") }
$waveKeys = @($waves.Values | ForEach-Object { $_.quest } | Sort-Object)
foreach ($quest in $waveKeys) { [void]$sb.AppendLine("-- $(Format-Waves $waves["$quest"])") }
$pickKeys = @($pick.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { [int](($_ -split '\|')[1]) }, { ($_ -split '\|')[2] })
foreach ($key in $pickKeys) { $e = $pick[$key]; [void]$sb.AppendLine(('-- I|{0}|{1}|{2}|{3}|{4}' -f $e.quest, $e.index, $e.area, $e.boss, $e.name)) }
$sellKeys = @($sells.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { [int](($_ -split '\|')[1]) })
foreach ($key in $sellKeys) { $e = $sells[$key]; [void]$sb.AppendLine(('-- V|{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $e.item, $e.npc, $e.map, (Format-Num $e.x), (Format-Num $e.y), $e.price, $e.f, $e.name)) }
$walkKeys = @($walk.Keys | Sort-Object { [int]$_ })
foreach ($key in $walkKeys) {
    $e = $walk[$key]
    if ($e.back -gt 0 -or $e.way) { [void]$sb.AppendLine(('-- W|{0}|{1}|{2}|{3}|{4}' -f $e.npc, $e.lap, $e.half, $e.back, $e.way)) }
    else { [void]$sb.AppendLine(('-- W|{0}|{1}|{2}' -f $e.npc, $e.lap, $e.half)) }
}
$giverKeys = @($givers.Keys | Sort-Object { [int](($_ -split '\|')[0]) }, { ($_ -split '\|')[1] })
foreach ($key in $giverKeys) {
    $parts = $key -split '\|'
    foreach ($p in $givers[$key]) { [void]$sb.AppendLine(('-- G|{0}|{1}|{2}|{3}|{4}|{5}' -f $parts[0], $p.npc, $parts[1], $p.map, (Format-Num $p.x), (Format-Num $p.y))) }
}
foreach ($key in $offerKeys) { $o = $offers[$key]; [void]$sb.AppendLine(('-- O|{0}|{1}|{2}|{3}|{4}|{5}|{6}' -f $o.quest, $o.npc, $o.level, $o.map, (Format-Num $o.x), (Format-Num $o.y), $o.title)) }
[void]$sb.AppendLine('local _, ns = ...')
[void]$sb.AppendLine('ns:Register("sharedFacts", "community", {')
[void]$sb.AppendLine('    spells = {')
$classes = Sorted (@($spells.Values | ForEach-Object { $_.class }) | Select-Object -Unique)
foreach ($class in $classes) {
    [void]$sb.AppendLine("        $class = {")
    foreach ($key in (Sorted ($spells.Keys | Where-Object { $spells[$_].class -eq $class }))) {
        $s = $spells[$key]
        $luaKey = $(if ($s.rank) { "$($s.name) ($($s.rank))" } else { $s.name })
        $rankPart = $(if ($s.rank) { ", rank = `"$($s.rank)`"" } else { '' })
        [void]$sb.AppendLine(('            ["{0}"] = {{ name = "{1}"{2}, level = {3}, cost = {4} }},' -f $luaKey, $s.name, $rankPart, $s.level, $s.cost))
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    lacks = {')
$classes = Sorted (@($lacks.Values | ForEach-Object { $_.class }) | Select-Object -Unique)
foreach ($class in $classes) {
    [void]$sb.AppendLine("        $class = {")
    foreach ($key in (Sorted ($lacks.Keys | Where-Object { $lacks[$_].class -eq $class }))) {
        $s = $lacks[$key]
        [void]$sb.AppendLine(('            ["{0}"] = {1},' -f $s.name, $s.level))
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    first = {')
$classes = Sorted (@($first.Values | ForEach-Object { $_.class }) | Select-Object -Unique)
foreach ($class in $classes) {
    [void]$sb.AppendLine("        $class = {")
    foreach ($key in (Sorted ($first.Keys | Where-Object { $first[$_].class -eq $class }))) {
        $s = $first[$key]
        [void]$sb.AppendLine(('            ["{0}"] = {1},' -f $s.name, $s.level))
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    profLacks = {')
foreach ($pname in (Sorted (@($prof.Values | ForEach-Object { $_.prof }) | Select-Object -Unique))) {
    [void]$sb.AppendLine(('        ["{0}"] = {{' -f $pname))
    foreach ($key in (Sorted ($prof.Keys | Where-Object { $prof[$_].prof -eq $pname }))) {
        [void]$sb.AppendLine(('            ["{0}"] = {1},' -f $prof[$key].name, $prof[$key].skill))
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    spots = {')
$quests = @($spots.Keys | ForEach-Object { [int](($_ -split '\|')[0]) } | Sort-Object -Unique)
foreach ($quest in $quests) {
    [void]$sb.AppendLine("        [$quest] = {")
    foreach ($key in (Sorted ($spots.Keys | Where-Object { ($_ -split '\|')[0] -eq "$quest" }))) {
        $index = ($key -split '\|')[1]
        $luaIndex = $(if ($index -eq 'done') { 'done' } else { "[$index]" })
        $pts = @($spots[$key] | ForEach-Object { '{{ {0}, {1}, {2} }}' -f $_.map, (Format-Num $_.x), (Format-Num $_.y) }) -join ', '
        [void]$sb.AppendLine("            $luaIndex = { $pts },")
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    offers = {')
foreach ($key in $offerKeys) {
    $o = $offers[$key]
    [void]$sb.AppendLine(('        [{0}] = {{ npcId = {1}, level = {2}, map = {3}, x = {4}, y = {5}, title = "{6}" }},' -f $o.quest, $o.npc, $o.level, $o.map, (Format-Num $o.x), (Format-Num $o.y), $o.title))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    rep = {')
$npcs = @($rep.Values | ForEach-Object { $_.npc } | Sort-Object -Unique)
foreach ($npc in $npcs) {
    $mine = @($repKeys | Where-Object { ($_ -split '\|')[0] -eq "$npc" })
    $name = $mine | ForEach-Object { $rep[$_].name } | Where-Object { $_ } | Select-Object -First 1
    $namePart = $(if ($name) { "name = `"$name`", " } else { '' })
    $fs = @($mine | ForEach-Object {
        $r = $rep[$_]
        '["{0}"] = {{ lo = {1}, hi = {2}{3} }}' -f $r.faction, $r.lo, $r.hi, $(if ($r.b -eq 1) { ', b = true' } else { '' })
    }) -join ', '
    [void]$sb.AppendLine("        [$npc] = { $namePart" + "f = { $fs } },")
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    none = {')
foreach ($key in $noneKeys) { [void]$sb.AppendLine(('        [{0}] = {1},' -f $none[$key].npc, $none[$key].kills)) }
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    escortFoes = {')
foreach ($key in $foeKeys) {
    $e = $foes[$key]
    $namePart = $(if ($e.name) { ", name = `"$($e.name)`"" } else { '' })
    [void]$sb.AppendLine(('        [{0}] = {{ hi = {1}{2} }},' -f $e.quest, $e.hi, $namePart))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    notNeeded = {')
foreach ($quest in @($lead.Values | ForEach-Object { $_.quest } | Sort-Object -Unique)) {
    $befores = @($leadKeys | Where-Object { $lead[$_].quest -eq $quest } | ForEach-Object { $lead[$_].before }) -join ', '
    [void]$sb.AppendLine("        [$quest] = { $befores },")
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    startsNow = {')
foreach ($quest in $startKeys) { [void]$sb.AppendLine("        [$quest] = true,") }
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    started = {')
foreach ($quest in $waveKeys) {
    $w = $waves["$quest"]
    $more = ''
    foreach ($k in 'first', 'lo', 'hi', 'again') { if ($w[$k] -gt 0) { $more += ", $k = $($w[$k])" } }
    foreach ($k in 'foe', 'thing') { if ($w[$k]) { $more += ", $k = `"$($w[$k])`"" } }
    [void]$sb.AppendLine(('        [{0}] = {{ n = {{ {1} }}, gaps = {{ {2} }}{3} }},' -f $quest, ($w.n -join ', '), ($w.gaps -join ', '), $more))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    pickups = {')
foreach ($quest in @($pick.Values | ForEach-Object { $_.quest } | Sort-Object -Unique)) {
    [void]$sb.AppendLine("        [$quest] = {")
    foreach ($index in @($pick.Values | Where-Object { $_.quest -eq $quest } | ForEach-Object { $_.index } | Sort-Object -Unique)) {
        $places = @($pickKeys | Where-Object { $pick[$_].quest -eq $quest -and $pick[$_].index -eq $index } | ForEach-Object {
            $e = $pick[$_]
            '{{ area = "{0}"{1}{2} }}' -f $e.area, $(if ($e.boss) { ", after = $($e.boss)" } else { '' }), $(if ($e.name) { ", name = `"$($e.name)`"" } else { '' })
        }) -join ', '
        [void]$sb.AppendLine("            [$index] = { $places },")
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    sells = {')
foreach ($item in @($sells.Values | ForEach-Object { $_.item } | Sort-Object -Unique)) {
    $by = @($sellKeys | Where-Object { $sells[$_].item -eq $item } | ForEach-Object {
        $e = $sells[$_]
        '[{0}] = {{ name = "{1}", map = {2}, x = {3}, y = {4}{5}{6} }}' -f $e.npc, $e.name, $e.map, (Format-Num $e.x), (Format-Num $e.y),
            $(if ($e.price) { ", price = $($e.price)" } else { '' }), $(if ($e.f) { ", f = `"$($e.f)`"" } else { '' })
    }) -join ', '
    [void]$sb.AppendLine("        [$item] = { $by },")
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    walkers = {')
foreach ($key in $walkKeys) {
    $e = $walk[$key]
    $more = ''
    if ($e.back -gt 0) { $more += (', back = {0}' -f $e.back) }
    if ($e.way) { $more += (', way = "{0}"' -f $e.way) }
    [void]$sb.AppendLine(('        [{0}] = {{ period = {1}, half = {2}{3} }},' -f $e.npc, $e.lap, $e.half, $more))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    givers = {')
$giverQuests = @($givers.Keys | ForEach-Object { [int](($_ -split '\|')[0]) } | Sort-Object -Unique)
foreach ($quest in $giverQuests) {
    $yes = $givers["$quest|1"]; $no = $givers["$quest|0"]
    $npc = @(@($yes) + @($no) | Where-Object { $_ } | ForEach-Object { $_.npc })[0]
    $fmt = { param($list) (@($list | Where-Object { $_ } | ForEach-Object { '{{ {0}, {1}, {2} }}' -f $_.map, (Format-Num $_.x), (Format-Num $_.y) }) -join ', ') }
    [void]$sb.AppendLine(('        [{0}] = {{ n = {1}, yes = {{ {2} }}, no = {{ {3} }} }},' -f $quest, $npc, (& $fmt $yes), (& $fmt $no)))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    dungeonLevels = {')
foreach ($key in $levelKeys) {
    $e = $levels[$key]
    $luaKey = $(if ($e.wing) { "$($e.area):$($e.wing)" } else { "$($e.area)" })
    $hiPart = $(if ($e.hi -gt 0) { ", hi = $($e.hi)" } else { '' })
    [void]$sb.AppendLine(('        ["{0}"] = {{ lo = {1}{2} }},' -f $luaKey, $e.lo, $hiPart))
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    talentSpells = {')
$classes = Sorted (@($talent.Values | ForEach-Object { $_.class }) | Select-Object -Unique)
foreach ($class in $classes) {
    [void]$sb.AppendLine("        $class = {")
    foreach ($key in (Sorted ($talent.Keys | Where-Object { $talent[$_].class -eq $class }))) {
        [void]$sb.AppendLine(('            ["{0}"] = true,' -f $talent[$key].name))
    }
    [void]$sb.AppendLine('        },')
}
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('    xpBuffs = {')
foreach ($key in (Sorted $xp.Keys)) { $x = $xp[$key]; [void]$sb.AppendLine(('        {0} = {{ pct = {1}, on = "{2}", secs = {3} }},' -f $x.key, $x.pct.ToString($inv), $x.on, $x.secs)) }
[void]$sb.AppendLine('    },')
[void]$sb.AppendLine('})')
[IO.File]::WriteAllText($Out, $sb.ToString().Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
Write-Host "Written: $Out"
Write-Host "Next: commit it and open a pull request (docs/SHARE-PLACES.md). Data-only pull requests need no version bump or CHANGELOG entry."
