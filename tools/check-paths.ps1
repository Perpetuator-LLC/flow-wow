# Finds texture paths with single backslashes ("Interface\Icons\X"): in Lua
# "\I" silently becomes "I" and the texture is blank. Run before committing.
# (0.35.755) The pattern was '"Interface\[A-Za-z]': in a regex "\[" is a literal "[", so it looked for
# "Interface[" and never found anything. A backslash is "\\" in a regex.
$bad = Get-ChildItem -Path (Join-Path $PSScriptRoot '..') -Recurse -Filter *.lua |
    Select-String -Pattern '"Interface\\[A-Za-z]'
if ($bad) { $bad | ForEach-Object { "$($_.Path):$($_.LineNumber): $($_.Line.Trim())" }; exit 1 }
"texture paths OK"
