<#
.SYNOPSIS
  Writes Modules/Nav/BossLootData.lua: which items each dungeon and raid
  boss can drop, as ids only, from a local AllTheThings checkout (MIT
  licence; notice in THIRD_PARTY.md). The checkout is read, never copied or
  committed. Build time only; nothing here runs in the game.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\flow-boss-loot.ps1 -Att <AllTheThings checkout>
      [-Out file] [-Build 1.60.1] [-Commit sha] [-Root path]

  -Att     the checkout; its ".contrib/.db/forever/dungeons & raids/*.lua" files are read
           (or, with -Files, exactly the files of that folder)
  -Files   a folder of instance files to read instead
  -Out     the file to write (default Modules/Nav/BossLootData.lua)
  -Commit  the AllTheThings commit to record (default: read with git from -Att)
  Exit code 0 = written, 1 = a file could not be read, 2 = could not run.

  Lua 5.1 (the game's Lua) is found via $env:FLOW_LUA, then lua5.1 / lua51
  on PATH, then %USERPROFILE%\tools\lua51\lua5.1.exe.
#>
param(
    [string]$Att,
    [string]$Files,
    [string]$Out,
    [string]$Build = '1.60.1',
    [string]$Commit,
    [string]$Root
)
$ErrorActionPreference = 'Stop'

function Find-FlowLua {
    if ($env:FLOW_LUA) {
        if (Test-Path -LiteralPath $env:FLOW_LUA) { return $env:FLOW_LUA }
        throw "FLOW_LUA is set to '$($env:FLOW_LUA)', which doesn't exist"
    }
    foreach ($name in 'lua5.1', 'lua51') {
        $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    if ($env:USERPROFILE) {
        $p = Join-Path $env:USERPROFILE 'tools\lua51\lua5.1.exe'
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}

if (-not $Root) { $Root = Join-Path $PSScriptRoot '..' }
if (-not (Test-Path -LiteralPath (Join-Path $Root 'Flow.toc'))) {
    Write-Output "flow-boss-loot: no Flow.toc under '$Root'"
    exit 2
}
$repo = (Resolve-Path -LiteralPath $Root).Path
$lua = Find-FlowLua
if (-not $lua) {
    Write-Output 'flow-boss-loot: no Lua 5.1 found (set FLOW_LUA, or put lua5.1 on PATH)'
    exit 2
}
$version = (& $lua -e 'io.write(_VERSION)' | Out-String).Trim()
if ($version -notmatch 'Lua 5\.1') {
    Write-Output "flow-boss-loot: $lua is '$version', not Lua 5.1 (the game's Lua)"
    exit 2
}
if (-not $Files) {
    if (-not $Att) {
        Write-Output 'flow-boss-loot: give -Att <AllTheThings checkout> or -Files <folder>'
        exit 2
    }
    $Files = Join-Path $Att '.contrib/.db/forever/dungeons & raids'
    if (-not $Commit) {
        $Commit = (& git -C $Att rev-parse HEAD 2>$null | Out-String).Trim()
    }
}
if (-not (Test-Path -LiteralPath $Files)) {
    Write-Output "flow-boss-loot: no folder '$Files'"
    exit 2
}
if (-not $Commit) {
    Write-Output 'flow-boss-loot: the AllTheThings commit is not known; give -Commit'
    exit 2
}
if (-not $Out) { $Out = Join-Path $repo 'Modules/Nav/BossLootData.lua' }
$list = [System.IO.Path]::GetTempFileName()
try {
    $paths = Get-ChildItem -LiteralPath $Files -Filter '*.lua' -File | Sort-Object Name | ForEach-Object { $_.FullName }
    [System.IO.File]::WriteAllLines($list, [string[]]$paths, (New-Object System.Text.UTF8Encoding($false)))
    & $lua (Join-Path $PSScriptRoot 'flow-boss-loot.lua') $Out $Commit $Build $list
    exit $LASTEXITCODE
} finally {
    Remove-Item -LiteralPath $list -ErrorAction SilentlyContinue
}
