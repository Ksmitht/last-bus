# Renders each art page to PNG with headless Chrome. Usage: ./art/render.ps1 [names...]
param([string[]]$Pages=@("icon","thumbnail-1-street","thumbnail-2-window","badges/FirstEscape","badges/Rescuer","badges/NeverSeen","badges/Survivor10"),[string]$Place="LastBus_A.rbxl")
$chrome="C:\Program Files\Google\Chrome\Application\chrome.exe"
$dir=$PSScriptRoot
$models=@("night-caller-skin","night-caller-hunt","night-caller-face","cobble-house","intro-twerk","castle","spiral")
if ($Pages | Where-Object { $_ -in $models }) {
  $cache=Join-Path $dir ".cache"
  New-Item -ItemType Directory -Path $cache -Force | Out-Null
  $lib=Join-Path $cache "three.min.js"
  if (-not (Test-Path $lib)) { Invoke-WebRequest https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.min.js -OutFile $lib }
  if ((Get-FileHash $lib).Hash -ne "170C6789F43217C96B3170F4B42FAFE135DE7F7CD48497A4218F9757EE1D49FA") { throw "Renderer checksum" }
  & tools/lune.exe run art/scenes $Place
  if ($LASTEXITCODE) { throw "Scene export failed" }
}
foreach ($p in $Pages) {
  $size= if ($p -eq "icon" -or $p -like "badges/*") { "512,512" } else { "1920,1080" }
  $html=(Join-Path $dir "$p.html"); $png=(Join-Path $dir "$p.png")
  Remove-Item $png -ErrorAction SilentlyContinue
  $flags=if ($p -in $models) { "--enable-unsafe-swiftshader","--use-angle=swiftshader","--virtual-time-budget=7000" } else { "--disable-gpu" }
  & $chrome --headless=new @flags --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=1 "--window-size=$size" "--screenshot=$png" "file:///$($html -replace '\\','/')" 2>$null | Out-Null
  $i=0; while (-not (Test-Path $png) -and $i -lt 40) { Start-Sleep -Milliseconds 250; $i++ }
  if (Test-Path $png) { "$p.png $((Get-Item $png).Length) bytes" } else { "$p FAILED" }
}
