# Runs Studio tests one at a time, taking tools\studio.lock around each test (shared by all agents).
#   pwsh scripts\runall.ps1 -Place LastBus_P.rbxl -Tests gameplay,solo [-Agent Opus-P] [-Max 330] [-Repeat 1]
# Lock: created atomically; if it exists we wait 15 s and retry; a lock not refreshed for 6 min is stale and removed.
# While our Studio runs we refresh the lock every 30 s so other agents never see it as stale. Only the Studio we
# started is ever killed (after -Max seconds).
param(
  [string]$Place = "LastBus_P.rbxl",
  [string[]]$Tests = @("gameplay","solo","layout","a_hide","a_items","a_lobby","a_effigy","a_night","a_pass2","a_mods","b_audio","b_client","b_layout","c_visuals","c_intro","a_terrain","a_perf","a_assets"),
  [string]$Agent = "Opus-P",
  [int]$Max = 330,
  [int]$Repeat = 1
)
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$lock = Join-Path $root "tools\studio.lock"
if ($Tests.Count -eq 1 -and $Tests[0] -like "*,*") { $Tests = $Tests[0].Split(",") }

function Get-Lock {
  while ($true) {
    try {
      New-Item -ItemType File $lock -Value "$Agent $(Get-Date -Format s)" -ErrorAction Stop | Out-Null
      return
    } catch {
      $f = Get-Item $lock -ErrorAction SilentlyContinue
      if ($f -and ((Get-Date) - $f.LastWriteTime).TotalMinutes -gt 6) {
        $who = Get-Content $lock -ErrorAction SilentlyContinue
        Remove-Item $lock -Force -ErrorAction SilentlyContinue
        Write-Output "   (removed stale lock: $who)"
      } else { Start-Sleep 15 }
    }
  }
}
function Clear-Lock {
  $who = Get-Content $lock -ErrorAction SilentlyContinue
  if ($who -like "$Agent *") { Remove-Item $lock -Force -ErrorAction SilentlyContinue }
}

foreach ($n in 1..$Repeat) {
  foreach ($t in $Tests) {
    $name = if ($t -match '[\\/]' -or $t -like '*.luau') { [IO.Path]::GetFileNameWithoutExtension($t) } else { $t }
    $log = Join-Path $root "tools\$name.log"
    Get-Lock
    try {
      Remove-Item $log -ErrorAction SilentlyContinue
      $out = & (Join-Path $root "studio.ps1") $t $Place
      $procId = [int](($out -join " ") -replace '\D', '')
      $s = 0
      while ((Get-Process -Id $procId -ErrorAction SilentlyContinue) -and $s -lt $Max) {
        Start-Sleep 3; $s += 3
        if ($s % 30 -eq 0) { Set-Content $lock "$Agent $(Get-Date -Format s)" -ErrorAction SilentlyContinue }
      }
      $killed = ""
      if (Get-Process -Id $procId -ErrorAction SilentlyContinue) { Stop-Process -Id $procId -Force; $killed = " TIMEOUT (killed $procId)" }
      Start-Sleep 1
      $last = if (Test-Path $log) { (Get-Content $log | Where-Object { $_.Trim() } | Select-Object -Last 2) -join " // " } else { "(no log)" }
      $stamp = Get-Date -Format "HH:mm"
      Write-Output "== [$stamp] $t (${s}s)${killed}: $last"
    } finally {
      Clear-Lock
    }
  }
}
