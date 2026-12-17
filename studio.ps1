param([string]$Test="probe",[string]$Place="")
# Runs one Studio RunScript hidden: tests\<Test>.luau, or a script path such as scripts\meshids.luau.
# Output goes to tools\<name>.log. Prints the Studio PID; the caller waits for it (scripts\runall.ps1 also takes the lock).
$ErrorActionPreference="Stop"
$studio=(Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions\*\RobloxStudioBeta.exe" | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
$root=$PSScriptRoot
if ($Test -match '[\\/]' -or $Test -like '*.luau') {
  $script=(Join-Path $root $Test); $name=[IO.Path]::GetFileNameWithoutExtension($Test)
} else {
  $script="$root\tests\$Test.luau"; $name=$Test
}
$argsList=@("--task","RunScript","--runScriptFile", ('"{0}"' -f $script), "--outputFile", ('"{0}\tools\{1}.log"' -f $root,$name), "--quitAfterExecution")
if ($Place) { $argsList+=@("--localPlaceFile",('"{0}\{1}"' -f $root,$Place)) }
$process = Start-Process $studio -WindowStyle Hidden -ArgumentList $argsList -PassThru
Write-Output "Studio PID $($process.Id)"
