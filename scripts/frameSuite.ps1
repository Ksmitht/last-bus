# Runs older tests with the test-only frame driver, for PCs where hidden Studio clients never render.
# Inserted at the top of a temporary copy, so tests and exported games stay untouched.
param([string]$Place,[string]$Tests,[string]$Agent="Lead",[int]$Max=330)
$ErrorActionPreference="Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
$driver=(Get-Content -Raw -LiteralPath "tests/frameDriver.luau")+[Environment]::NewLine+(Get-Content -Raw -LiteralPath "tests/frameCamera.luau")
foreach ($name in $Tests.Split(",")) {
 if ($name -notmatch '^\w+$') {throw "Bad test name $name"}
 $path="tools/frame_$name.luau"
 Set-Content -LiteralPath $path -Encoding utf8NoBOM -Value ($driver+[Environment]::NewLine+(Get-Content -Raw -LiteralPath "tests/$name.luau"))
 & .\scripts\runall.ps1 -Place $Place -Tests $path -Agent $Agent -Max $Max
 Start-Sleep 18 # let agents waiting on the Studio lock take a turn
}
