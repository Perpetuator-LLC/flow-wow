<#
.SYNOPSIS
  Links this repo into the game as a developer install: Interface\AddOns\Flow -> this folder, and
  (0.35.772) Interface\AddOns\FlowPrices -> this folder's FlowPrices\ (the price history's own add-on,
  loaded on demand). Makes only the links that are missing; never replaces a folder that's there.

.USAGE
  powershell -ExecutionPolicy Bypass -File tools\link-dev.ps1
  powershell -ExecutionPolicy Bypass -File tools\link-dev.ps1 -WowDir "G:\Blizzard\World of Warcraft\_forever_"
#>
param([string]$WowDir = "")
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')
$root = Split-Path $PSScriptRoot -Parent
if (-not $WowDir) { $WowDir = Find-WowDir }
if (-not $WowDir) { Write-Host "Can't find your WoW: Forever folder. Pass -WowDir or set FLOW_WOW_DIR."; exit 1 }
$addons = Join-Path $WowDir 'Interface\AddOns'
if (-not (Test-Path $addons)) { Write-Host "No AddOns folder at $addons."; exit 1 }

$links = @(
    @{ name = 'Flow'; target = $root },
    @{ name = 'FlowPrices'; target = (Join-Path $root 'FlowPrices') }
)
foreach ($l in $links) {
    $path = Join-Path $addons $l.name
    if (Test-Path $path) {
        $item = Get-Item $path -Force
        $to = ($item.Target -join ',')
        if ($item.LinkType -and $to -eq $l.target) { Write-Host "$($l.name): linked already ($to)" }
        else { Write-Host "$($l.name): there already, not a link to this repo ($($item.LinkType) $to); left as it is" }
        continue
    }
    New-Item -ItemType Junction -Path $path -Target $l.target | Out-Null
    Write-Host "$($l.name): linked $path -> $($l.target)"
}
Write-Host "In game: /reload (a new add-on folder loads at a /reload too)."
