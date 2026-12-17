# Renders each art page to PNG with headless Chrome. Usage: ./art/render.ps1 [names...]
param([string[]]$Pages=@("icon","thumbnail-1-street","thumbnail-2-window","badges/FirstEscape","badges/Rescuer","badges/NeverSeen","badges/Survivor10"))
$chrome="C:\Program Files\Google\Chrome\Application\chrome.exe"
$dir=$PSScriptRoot
foreach ($p in $Pages) {
  $size= if ($p -eq "icon" -or $p -like "badges/*") { "512,512" } else { "1920,1080" }
  $html=(Join-Path $dir "$p.html"); $png=(Join-Path $dir "$p.png")
  Remove-Item $png -ErrorAction SilentlyContinue
  & $chrome --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --force-device-scale-factor=1 "--window-size=$size" "--screenshot=$png" "file:///$($html -replace '\\','/')" 2>$null | Out-Null
  $i=0; while (-not (Test-Path $png) -and $i -lt 40) { Start-Sleep -Milliseconds 250; $i++ }
  if (Test-Path $png) { "$p.png $((Get-Item $png).Length) bytes" } else { "$p FAILED" }
}
