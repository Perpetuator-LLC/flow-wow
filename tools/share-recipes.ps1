<#
.SYNOPSIS
  Merges a Flow player's recipe book (every recipe their Flow saw whole in a
  profession window, their own or one linked in chat: Modules/Crafting/Recipes.lua,
  0.35.924) into Learned\Recipes.lua, the book that comes with Flow. A pull
  request then brings it to every Flow player.

  What's shared: game facts only, the same for every player: a profession's
  name, a recipe's name, the item it makes and its materials (item numbers and
  how many). Not when it was seen, not whose window it was, nothing about the
  player.

  Only from a player who chose to share: /flow places share (then /reload), or
  "share what Flow learns" answered yes.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\share-recipes.ps1
      your own saved data (WoW folder and account found by themselves)
  powershell -ExecutionPolicy Bypass -File tools\share-recipes.ps1 -From <path\to\Flow.lua>
      someone else's saved data (WTF\Account\<name>\SavedVariables\Flow.lua)
  -DryRun   say what would change, write nothing
  -Out      write somewhere else than Learned\Recipes.lua (tests)

  Then commit Learned\Recipes.lua and open a pull request: docs/SHARE-PLACES.md.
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
if (-not $Out) { $Out = Join-Path $root 'Learned\Recipes.lua' }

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

# Did the player choose to share? (/flow places share leaves "at"; the Flow Hub question leaves optIn.)
$share = Get-Block $text 'share'
if (-not $share -or ($share -notmatch '\["at"\]\s*=' -and $share -notmatch '\["optIn"\]\s*=\s*true')) {
    Write-Host "This player hasn't chosen to share. In game: /flow places share, then /reload, then run this again."
    exit 1
}
$bookText = Get-Block $text 'recipeBook'
if (-not $bookText) {
    Write-Host "No recipe book in $From (Flow 0.35.924 or later keeps one). Open a profession window in game, /reload, then run this again."
    exit 1
}

# --- Reading and checking the book ---------------------------------------------
# The game writes one key a line: ["Profession"] = {, ["Recipe"] = {, ["item"] = n,
# ["reagents"] = {, [itemID] = n, and }, to close. A stack of keys says where a line is.
function Test-Name([string]$s) { return ($s.Length -ge 1 -and $s.Length -le 80 -and $s -notmatch '[\x00-\x1f"\\|]') }
function Unquote([string]$s) { return ($s -replace '\\"', '"' -replace '\\\\', '\') }

$incoming = @{}   # "prof|recipe" -> @{ prof; name; item; r = @{ id = n } }
$bad = 0; $seen = 0
$stack = New-Object System.Collections.ArrayList
$cur = $null
foreach ($raw in ($bookText -split "`n")) {
    $l = $raw.Trim()
    if ($l -eq '') { continue }
    $m = [regex]::Match($l, '^\["((?:[^"\\]|\\.)*)"\]\s*=\s*\{\s*$')
    if ($m.Success) {
        [void]$stack.Add((Unquote $m.Groups[1].Value))
        if ($stack.Count -eq 2) { $cur = @{ prof = $stack[0]; name = $stack[1]; item = 0; r = @{} } }
        continue
    }
    if ($l -match '^\}\s*,?\s*$') {
        if ($stack.Count -eq 2 -and $cur) {
            $seen++
            $ok = (Test-Name $cur.prof) -and (Test-Name $cur.name) -and $cur.r.Count -ge 1 -and $cur.r.Count -le 12 -and $cur.item -ge 0
            if ($ok) { $incoming[$cur.prof + '|' + $cur.name] = $cur } else { $bad++ }
            $cur = $null
        }
        if ($stack.Count -gt 0) { $stack.RemoveAt($stack.Count - 1) }
        continue
    }
    if (-not $cur) { continue }
    if ($stack.Count -eq 2) {
        $m = [regex]::Match($l, '^\["item"\]\s*=\s*(\d+)\s*,')
        if ($m.Success) { $cur.item = [int]$m.Groups[1].Value }
        continue
    }
    if ($stack.Count -eq 3 -and $stack[2] -eq 'reagents') {
        $m = [regex]::Match($l, '^\[(\d+)\]\s*=\s*(\d+)\s*,')
        if ($m.Success) {
            $id = [int]$m.Groups[1].Value; $n = [int]$m.Groups[2].Value
            if ($id -gt 0 -and $id -lt 10000000 -and $n -ge 1 -and $n -le 1000) { $cur.r["$id"] = $n } else { $cur.item = -1 }
        } else { $cur.item = -1 }
    }
}

# --- What Flow already ships ----------------------------------------------------
# The file below is written one recipe a line, so it reads back the same way.
$book = @{}
if (Test-Path $Out) {
    $prof = $null
    foreach ($l in (Get-Content $Out -Encoding UTF8)) {
        $m = [regex]::Match($l, '^    \["((?:[^"\\]|\\.)*)"\] = \{\s*$')
        if ($m.Success) { $prof = $m.Groups[1].Value; continue }
        $m = [regex]::Match($l, '^        \["((?:[^"\\]|\\.)*)"\] = \{ (?:item = (\d+), )?r = \{ (.*) \} \},\s*$')
        if ($m.Success -and $prof) {
            $r = @{}
            foreach ($p in [regex]::Matches($m.Groups[3].Value, '\[(\d+)\] = (\d+)')) { $r[$p.Groups[1].Value] = [int]$p.Groups[2].Value }
            $item = if ($m.Groups[2].Success) { [int]$m.Groups[2].Value } else { 0 }
            $book[$prof + '|' + $m.Groups[1].Value] = @{ prof = $prof; name = $m.Groups[1].Value; item = $item; r = $r }
        }
    }
}

# --- Merge ----------------------------------------------------------------------
# New recipes are added. One Flow already has keeps its materials unless the shared
# read differs (the game's own answer, read later): then the shared one wins, and
# the script names it so whoever reviews the pull request sees it.
function Same($a, $b) {
    if ($a.item -ne $b.item -or $a.r.Count -ne $b.r.Count) { return $false }
    foreach ($k in $a.r.Keys) { if ($b.r[$k] -ne $a.r[$k]) { return $false } }
    return $true
}
$added = 0; $changed = New-Object System.Collections.ArrayList
foreach ($key in $incoming.Keys) {
    $n = $incoming[$key]
    if (-not $book.ContainsKey($key)) { $book[$key] = $n; $added++; continue }
    $o = $book[$key]
    if ($n.item -eq 0 -and $o.item -gt 0) { $n.item = $o.item }
    if (-not (Same $o $n)) { $book[$key] = $n; [void]$changed.Add($key) }
}
$profs = @($book.Values | ForEach-Object { $_.prof } | Sort-Object -Unique -Culture $inv)
Write-Host ("From {0}: {1} recipes in the book ({2} skipped as not valid)." -f $From, $seen, $bad)
Write-Host ("Learned\Recipes.lua: {0} added, {1} changed; {2} recipes in {3} professions in all." -f $added, $changed.Count, $book.Count, $profs.Count)
foreach ($key in ($changed | Select-Object -First 20)) { Write-Host "  changed: $key" }
if ($added + $changed.Count -eq 0) { Write-Host "Nothing new: Flow already has all of these."; exit 0 }
if ($DryRun) { Write-Host "(dry run: nothing written)"; exit 0 }

# --- Write it (sorted, so the same data always gives the same file) ------------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('-- GENERATED by tools/share-recipes.ps1 from the recipe books Flow players shared')
[void]$sb.AppendLine('-- (docs/SHARE-PLACES.md). Do not edit by hand: run the script. Game facts only:')
[void]$sb.AppendLine('-- a recipe''s name, the item it makes (item) and its materials (r: item number = how')
[void]$sb.AppendLine('-- many), as WoW: Forever''s profession windows show them. Nothing about the players.')
[void]$sb.AppendLine('local _, ns = ...')
[void]$sb.AppendLine('ns:Register("sharedRecipes", "community", {')
foreach ($prof in $profs) {
    [void]$sb.AppendLine(('    ["{0}"] = {{' -f $prof))
    $names = @($book.Values | Where-Object { $_.prof -eq $prof } | ForEach-Object { $_.name } | Sort-Object -Culture $inv)
    foreach ($name in $names) {
        $e = $book[$prof + '|' + $name]
        $r = @($e.r.Keys | Sort-Object { [int]$_ } | ForEach-Object { '[{0}] = {1}' -f $_, $e.r[$_] }) -join ', '
        $itemPart = $(if ($e.item -gt 0) { "item = $($e.item), " } else { '' })
        [void]$sb.AppendLine(('        ["{0}"] = {{ {1}r = {{ {2} }} }},' -f $name, $itemPart, $r))
    }
    [void]$sb.AppendLine('    },')
}
[void]$sb.AppendLine('})')
[IO.File]::WriteAllText($Out, $sb.ToString().Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
Write-Host "Written: $Out"
Write-Host "Next: commit it and open a pull request (docs/SHARE-PLACES.md). Data-only pull requests need no version bump or CHANGELOG entry."
