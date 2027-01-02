<#
.SYNOPSIS
  Lands this worktree's commits on flow-0.10, in the folder the game reads, and pushes them to GitHub's main
  (the maintainer's sessions only). One session at a time; nothing is changed when it refuses.

  Several sessions land within minutes of each other. On 1 January (26.53.232) one landed a tree made from an
  older base, and took out what another had brought in eight minutes before: three files and lines in nine more.

.USAGE
  Commit, rebase on flow-0.10, take the next free version, lint. Then:
  powershell -ExecutionPolicy Bypass -File tools\land.ps1
  powershell -ExecutionPolicy Bypass -File tools\land.ps1 -Check                      # only look: no lint, no landing
  powershell -ExecutionPolicy Bypass -File tools\land.ps1 -Next                       # only say the next free version
  powershell -ExecutionPolicy Bypass -File tools\land.ps1 -SelfTest                   # try the version's rule on samples
  powershell -ExecutionPolicy Bypass -File tools\land.ps1 -Means "README.md,Nav.lua"  # yes, those lines or files go

  It refuses when
    - something isn't committed, or flow-0.10 has moved: rebase, and look at the version again
    - a file goes that no commit message here names
    - lines go that somebody else's commit brought in lately, in a file that no commit message here names. Lately: since
      this worktree began, and the last 30 commits at least. A line moved, or the same but for its version, isn't gone
    - the version isn't the next free one by today's date (taken, a number left out, last week's), or there's none though something the game loads has changed
    - tools\lint.ps1 isn't clean
  A name is a file's name, with or without its folder or ending; -Means is for when the message shouldn't say it. Read
  what it lists first: lines you never touched mean that your tree is older than flow-0.10, and -Means would undo them.

  It waits while another session lands, and while the game is loading (its saved data is under 30 seconds old).
  It can't see a login that has just begun; Flow says so itself then (Modules\HalfLoad.lua).
  Exit code: 0 landed (or nothing against it, with -Check), 1 refused, 2 landed here but not pushed.
#>
param([string]$Means = '', [switch]$Check, [switch]$Next, [switch]$SelfTest)
. (Join-Path $PSScriptRoot 'Common.ps1')
$root = Split-Path $PSScriptRoot -Parent
$LAND = 'flow-0.10'
$LATELY = 30
Set-Location $root
# (File names and words come back as they are.)
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
function Git { & git.exe -c core.quotepath=false @args }
function Get-Version([string]$commit) { ((Git show "${commit}:Flow.toc") | Select-String '^## Version:\s*(\S+)' | Select-Object -First 1).Matches.Groups[1].Value }

# YY.WW.patch, the next free one after $newest on that day: the count goes on within a week and starts at 1 in a new one.
# Never down: a branch already ahead of the day's week goes on from where it is. The year and the week are ISO 8601's, both
# those of the week's Thursday (.NET's GetWeekOfYear is wrong around New Year, and its ISOWeek isn't in PowerShell 5.1).
function Get-NextVersion([string]$newest, [datetime]$day) {
    $thursday = $day.Date.AddDays(3 - (([int]$day.DayOfWeek + 6) % 7))
    $week = "$($thursday.Year % 100).$([int][Math]::Floor(($thursday.DayOfYear - 1) / 7) + 1)"
    $v = [version]$newest
    if ([version]"$week.0" -gt $v) { return "$week.1" }
    return "$($v.Major).$($v.Minor).$($v.Build + 1)"
}

# What's wrong with landing $now on a branch at $was, as one line, or nothing. $heads: the versions whose headings the
# changelog gets. Several pull requests land at once with a number each: then they run on from the next free one.
function Get-VersionFault([string]$was, [string]$now, [string[]]$heads, [datetime]$day) {
    $next = Get-NextVersion $was $day
    if ($now -eq $next) { return }
    $n = [version]$next; $v = [version]$now
    $mine = @($heads | Where-Object { $_ -and [version]$_ -gt [version]$was } | Select-Object -Unique)
    if ($v.Major -eq $n.Major -and $v.Minor -eq $n.Minor -and $v.Build -gt $n.Build -and
        @($n.Build..$v.Build | Where-Object { $mine -notcontains "$($n.Major).$($n.Minor).$_" }).Count -eq 0) { return }
    $today = $day.ToString('dddd d MMMM yyyy', [Globalization.CultureInfo]::InvariantCulture)
    $many = if ($mine.Count -gt 1) { " You bring $($mine.Count) versions: number them from $next to $($n.Major).$($n.Minor).$($n.Build + $mine.Count - 1), the last one in Flow.toc." } else { '' }
    return "version $now isn't the next free one. Take ${next}: $LAND is at $was, and today is $today.$many " +
        "Change it in Flow.toc (## Version:), in your heading in CHANGELOG.md and wherever else you wrote it (git grep -nF $now), " +
        "run tools\lint.ps1 (it writes Version.lua and AtEnd.lua), then git commit -a --amend with $next in the message, and land again"
}

if ($SelfTest) {
    $bad = 0
    function Test-Same([string]$what, $is, $want) { if ("$is" -cne "$want") { "WRONG  ${what}: $is, not $want"; $script:bad++ } else { "ok     ${what}: $is" } }
    # The turns of the years, a Sunday and the Monday after it: after the last one of the old week.
    foreach ($t in @(
        @('26.53.315', '2027-01-03', '26.53.316'), @('26.53.315', '2027-01-04', '27.1.1'),
        @('27.52.9', '2028-01-02', '27.52.10'), @('27.52.9', '2028-01-03', '28.1.1'),
        @('28.52.9', '2028-12-31', '28.52.10'), @('28.52.9', '2029-01-01', '29.1.1'),
        @('29.52.9', '2029-12-30', '29.52.10'), @('29.52.9', '2029-12-31', '30.1.1'),   # (a Monday still in December)
        @('32.53.9', '2033-01-02', '32.53.10'), @('32.53.9', '2033-01-03', '33.1.1'),
        @('27.1.4', '2027-01-10', '27.1.5'), @('27.9.4', '2027-03-08', '27.10.1'),     # (by number, not as text)
        @('27.1.4', '2027-01-03', '27.1.5'), @('27.3.2', '2027-01-05', '27.3.3')       # (never down)
    )) { Test-Same "after $($t[0]) on $($t[1])" (Get-NextVersion $t[0] ([datetime]$t[1])) $t[2] }
    # What may land after 26.53.315.
    foreach ($t in @(
        @('26.53.316', @('26.53.316'), '2027-01-03', $true), @('27.1.1', @('27.1.1'), '2027-01-04', $true),
        @('26.53.316', @('26.53.316'), '2027-01-04', $false), @('27.1.1', @('27.1.1'), '2027-01-03', $false),
        @('26.53.315', @(), '2027-01-03', $false), @('26.53.317', @('26.53.317'), '2027-01-03', $false),
        @('26.53.318', @('26.53.318', '26.53.317', '26.53.316'), '2027-01-03', $true),
        @('26.53.318', @('26.53.318', '26.53.317', '26.53.316'), '2027-01-04', $false)
    )) { Test-Same "$($t[0]) with $(@($t[1]).Count) heading(s) lands on $($t[2])" (-not (Get-VersionFault '26.53.315' $t[0] $t[1] ([datetime]$t[2]))) $t[3] }
    if ($bad) { "self-test: $bad wrong"; exit 1 }
    'self-test OK'; exit 0
}
if ($Next) { Get-NextVersion (Get-Version $LAND) (Get-Date); exit 0 }

$main = ((Git worktree list --porcelain) | Select-Object -First 1) -replace '^worktree ', ''
if ((Git -C $main branch --show-current) -ne $LAND) { "REFUSED: $main isn't on $LAND"; exit 1 }

# What's against landing head on base, as lines.
function Get-Against([string]$base, [string]$head, [string]$means) {
    $out = @()
    $mine = @(Git log --format=%H "$base..$head")
    $said = ((Git log --format=%B "$base..$head") -join "`n")
    $names = @($means -split '[,;]' | ForEach-Object { $_.Trim() -replace '\\', '/' } | Where-Object { $_ })
    function Test-Meant([string]$path) {
        $leaf = ($path -split '/')[-1]
        if ($names -contains $path -or $names -contains $leaf -or $names -contains ($leaf -replace '\.\w+$', '')) { return $true }
        # (In the message a whole word; a name without its ending only when it couldn't be an ordinary word: DefendQuest, not Menu.)
        $words = @($leaf); $bare = $leaf -replace '\.\w+$', ''
        if ($bare -cmatch '[a-z][A-Z]') { $words += $bare }
        foreach ($w in $words) { if ($said -cmatch ('(?<!\w)' + [regex]::Escape($w) + '(?!\w)')) { return $true } }
        return $false
    }

    # Files that go (a renamed one doesn't).
    $gone = @(Git diff -M --diff-filter=D --name-only $base $head)
    foreach ($f in $gone) { if (-not (Test-Meant $f)) { $out += "$f goes, and the commit message doesn't name it" } }

    # The version: the next free one, when something the game loads has changed.
    $was = Get-Version $base; $now = Get-Version $head
    $loaded = @(Git diff --name-only $base $head | Where-Object { $_ -match '\.(lua|toc|xml|tga|blp|ttf|ogg|mp3)$' -and $_ -notmatch '^(tools|docs|art)/' })
    $taken = @(Git log -400 --format=%s $base | ForEach-Object { if ($_ -match '^Flow (\d+\.\d+\.\d+):') { $Matches[1] } })
    if ($now -ne $was) {
        $heads = @(Git diff -U0 $base $head -- CHANGELOG.md | ForEach-Object { if ($_ -match '^\+## (\d+\.\d+\.\d+)\s*$') { $Matches[1] } })
        $out += @(Get-VersionFault $was $now $heads (Get-Date))
    } elseif ($loaded.Count -gt 0) { $out += "no version of its own ($LAND is at $was too), though the game loads $($loaded[0]): take $(Get-NextVersion $was (Get-Date))" }
    $seen = @{}
    foreach ($s in (Git log --format=%s "$base..$head")) {
        if ($s -match '^Flow (\d+\.\d+\.\d+):') {
            $v = $Matches[1]
            if ($seen[$v] -or ($taken -contains $v -and $v -ne $now)) { $out += "version $v is taken: a commit here says it again" }
            $seen[$v] = $true
        }
    }

    # Lines that go. Whose they are: git blame on flow-0.10, for the lines taken out only, no further back than lately.
    $began = (Git reflog --format=%H HEAD | Select-Object -Last 1)
    $from = if ($began) { Git merge-base $began $base } else { $null }
    $far = (Git rev-list --first-parent "--max-count=$($LATELY + 1)" $base | Select-Object -Last 1)
    if ($from) { Git merge-base --is-ancestor $from $far; if ($LASTEXITCODE -eq 0) { $far = $from } }
    $own = @{}; $old = @{}
    foreach ($l in (Git reflog '--format=%H %gs' HEAD)) { if ($l -match '^(\w+) (commit|rebase[^:]*\(pick\)|cherry-pick)') { $own[$Matches[1]] = $true } }
    $cut = @{}; $put = @{}; $file = $null; $at = 0; $n = 0; $added = New-Object 'System.Collections.Generic.HashSet[string]'
    $plain = { param($s) ($s.Trim() -replace '\d+\.\d+\.\d+', '#') }
    foreach ($l in (Git diff -M -U0 --no-color --no-ext-diff $base $head)) {
        if ($l -match '^diff --git ') { $file = $null; $body = $false; continue }
        if (-not $body -and $l -match '^--- (?:a/)?(.+?)\t?$') { $file = $Matches[1]; continue }
        if ($l -match '^@@ -(\d+)') { $at = [int]$Matches[1]; $body = $true; $n++; $put[$n] = @(); continue }
        if (-not $body -or $l.Length -eq 0) { continue }
        if ($l[0] -eq '+') { $p = & $plain $l.Substring(1); [void]$added.Add($p); if ($p.Length -gt 2) { $put[$n] += $p } }
        elseif ($l[0] -eq '-') {
            if ($file -ne '/dev/null' -and $l.Substring(1).Trim().Length -gt 2) {
                if (-not $cut[$file]) { $cut[$file] = New-Object System.Collections.ArrayList }
                [void]$cut[$file].Add(@($at, $l.Substring(1), $n))
            }
            $at++
        }
    }
    foreach ($f in ($cut.Keys | Sort-Object)) {
        if (($gone -contains $f) -or (Test-Meant $f)) { continue }
        $lost = @($cut[$f] | Where-Object { -not $added.Contains((& $plain $_[1])) })
        if ($lost.Count -eq 0) { continue }
        $place = @{}; foreach ($x in $lost) { $place[$x[0]] = $x[2] }
        # (Ranges by the hundred: a command line has an end.)
        $by = @{}
        for ($i = 0; $i -lt $lost.Count; $i += 200) {
            $ranges = @($lost[$i..([Math]::Min($i + 199, $lost.Count - 1))] | ForEach-Object { '-L'; "$($_[0]),$($_[0])" })
            foreach ($l in (Git blame -l -s @ranges "$far..$base" -- $f)) {
                if ($l -notmatch '^([0-9a-f]{40}) (?:\S+\s+)?(\d+)\) ?(.*)$') { continue }
                $c = $Matches[1]; $line = [int]$Matches[2]; $words = $Matches[3].Trim()
                if ($own[$c]) { continue }
                # Written anew is work like any other. Back to what it was before that commit, or to nothing, is undoing it.
                if (-not $old["$c $f"]) {
                    $old["$c $f"] = New-Object 'System.Collections.Generic.HashSet[string]'
                    Git cat-file -e "${c}^:$f" 2>$null
                    if ($LASTEXITCODE -eq 0) { foreach ($o in (Git show "${c}^:$f")) { [void]$old["$c $f"].Add((& $plain $o)) } }
                }
                if (@($put[$place[$line]] | Where-Object { -not $old["$c $f"].Contains($_) }).Count -gt 0) { continue }
                if (-not $by[$c]) { $by[$c] = @() }
                $by[$c] += $words
            }
        }
        foreach ($c in $by.Keys) {
            $subject = (Git log -1 --format=%s $c)
            if ($subject.Length -gt 60) { $subject = $subject.Substring(0, 57) + '...' }
            $brought = ((Git show --numstat --format= $c -- $f) -split '\s+')[0]
            $first = $by[$c][0]; if ($first.Length -gt 90) { $first = $first.Substring(0, 87) + '...' }
            $out += "${f}: $($by[$c].Count) of the $brought lines go that $($c.Substring(0, 9)) brought in ($subject), such as: $first"
        }
    }
    return $out
}

function Stop-Refused($lines) {
    "REFUSED, nothing is changed:"
    foreach ($l in $lines) { "  - $l" }
    exit 1
}
function Get-First {
    if (@(Git status --porcelain).Count -gt 0) { return @('something here is not committed (git status)') }
    Git merge-base --is-ancestor $LAND HEAD
    if ($LASTEXITCODE -ne 0) { return @("$LAND has moved: git rebase $LAND, take the next free version ($(Get-NextVersion (Get-Version $LAND) (Get-Date)) now), lint, and look at git diff --stat $LAND") }
    if ((Git rev-parse HEAD) -eq (Git rev-parse $LAND)) { return @("nothing to land: this is $LAND") }
    return @()
}

$no = @(Get-First)
if ($no.Count -gt 0) { Stop-Refused $no }
"to land on ${LAND}:"
Git log --reverse '--format=  %h %<(100,trunc)%s' "$LAND..HEAD"
Git diff -M --stat=110 $LAND HEAD
$no = @(Get-Against $LAND 'HEAD' $Means)
if ($no.Count -gt 0) {
    # (About lines and files only: a wrong version is no sign of an old tree.)
    if (-not ($no -match ' goes, and the commit message | lines go that ')) { Stop-Refused $no }
    Stop-Refused ($no + "Is your tree older than $LAND there? Then put those lines back. Did you mean it? Name the file in the commit message, or -Means `"file,file`"")
}
if ($Check) { "nothing against it (not linted, not landed)"; exit 0 }

# One at a time: the lock is a folder beside git's own files, which all worktrees share. One left behind by a run that was
# stopped counts for nothing after ten minutes.
$lock = Join-Path (Git rev-parse --path-format=absolute --git-common-dir) 'flow-landing.lock'
$told = $false
while ($true) {
    try { New-Item -ItemType Directory -Path $lock -ErrorAction Stop | Out-Null; break } catch {
        $d = Get-Item $lock -ErrorAction SilentlyContinue
        if ($d -and ((Get-Date) - $d.CreationTime).TotalMinutes -gt 10) { Remove-Item $lock -Force -ErrorAction SilentlyContinue; continue }
        if (-not $told) { "another session is landing: waiting for it"; $told = $true }
        Start-Sleep -Seconds 3
    }
}
try {
    $head = Git rev-parse HEAD
    $no = @(Get-First)
    if ($no.Count -gt 0) { Stop-Refused $no }
    "linting (about a minute; the others wait)"
    $lint = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'lint.ps1'))
    if ($LASTEXITCODE -ne 0) { Stop-Refused (@('tools\lint.ps1 fails; what it said but for the files that are OK:') + @($lint | Where-Object { $_.Trim() -and $_ -notmatch '\sOK\s*$' } | Select-Object -Last 60)) }
    # The game writes its saved data as a reload begins, and reads Flow's files in the seconds after.
    $wow = Find-WowDir; $told = $false
    while ($wow) {
        $saved = Get-ChildItem (Join-Path $wow 'WTF\Account\*\SavedVariables\Flow.lua') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $saved -or [Math]::Abs(((Get-Date) - $saved.LastWriteTime).TotalSeconds) -ge 30) { break }
        if (-not $told) { "the game is loading: waiting"; $told = $true }
        Start-Sleep -Seconds 2
    }
    $no = @(Get-First)   # (somebody may have landed by hand meanwhile)
    if ($no.Count -eq 0 -and (Git rev-parse HEAD) -ne $head) { $no = @('HEAD has changed while this ran') }
    if ($no.Count -gt 0) { Stop-Refused $no }
    Git -C $main merge --ff-only --quiet $head
    if ($LASTEXITCODE -ne 0) { Stop-Refused @("git wouldn't fast-forward $main (its words are above)") }
    "landed: $LAND is at $(Git rev-parse --short $LAND)"
    # (docs\PUBLISHING.md has the same command: gh signs in, nothing is stored.)
    Git -c credential.helper= -c 'credential.helper=!\"C:/Program Files/GitHub CLI/gh.exe\" auth git-credential' push github "${LAND}:main"
    if ($LASTEXITCODE -ne 0) { "LANDED HERE BUT NOT PUSHED: see docs\PUBLISHING.md for the command"; exit 2 }
    "pushed to GitHub's main"
} finally { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
exit 0
