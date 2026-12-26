# A hidden Studio client can have a live world and never receive a render callback.
# Make isolated test scripts so normal Studio runs and exported games stay untouched.
param([string]$Place,[string[]]$Tests=@("x_fear","x_tools","x_progress","x_lobby"))
$ErrorActionPreference="Stop"
$root=Split-Path $PSScriptRoot -Parent
Set-Location $root
$driver=Get-Content -Raw -LiteralPath "tests/frameDriver.luau"
foreach ($name in $Tests) {
 if ($name -notmatch '^x_[a-z]+$') {throw "Expected an expansion test name"}
 $code=Get-Content -Raw -LiteralPath "tests/$name.luau"
 $idx=$code.LastIndexOf('print("X_')
 if ($name -eq "x_fear") {$idx=$code.LastIndexOf('local result')}
 if ($idx -lt 0 -or $idx -gt $code.LastIndexOf("ExecuteMultiplayerTestAsync")) {throw "Unknown structure in $name"}
 $path="tools/frame_$name.luau"
 Set-Content -LiteralPath $path -Encoding utf8NoBOM -Value ($code.Insert($idx,$driver + [Environment]::NewLine))
 & .\scripts\runall.ps1 -Place $Place -Tests $path -Agent FrameTest -Max 230
}
