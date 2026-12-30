# Finds texture paths with single backslashes ("Interface\Icons\X"): in Lua
# "\I" silently becomes "I" and the texture is blank. Run before committing.
# (0.35.755) The pattern was '"Interface\[A-Za-z]': in a regex "\[" is a literal "[", so it looked for
# "Interface[" and never found anything. A backslash is "\\" in a regex.
# (26.53.60) Not the worktrees of other sessions in .claude: each checks its own. By the path under the repo's root: a
# worktree's own root has .claude in it.
$root = Split-Path $PSScriptRoot -Parent
$bad = Get-ChildItem -Path $root -Directory -Force | Where-Object { $_.Name -notin '.claude', '.git' } |
    ForEach-Object { Get-ChildItem -Path $_.FullName -Recurse -Filter *.lua }
$bad = @(Get-ChildItem -Path $root -Filter *.lua) + @($bad) |
    Select-String -Pattern '"Interface\\[A-Za-z]'
if ($bad) { $bad | ForEach-Object { "$($_.Path):$($_.LineNumber): $($_.Line.Trim())" }; exit 1 }
"texture paths OK"
