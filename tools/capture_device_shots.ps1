$ErrorActionPreference = "Stop"
$raw = "e:\PlugMap\assets\store\raw"
New-Item -ItemType Directory -Force -Path $raw | Out-Null

function Capture([string]$name) {
  $path = Join-Path $raw $name
  cmd /c "adb exec-out screencap -p > `"$path`""
  $len = (Get-Item $path).Length
  Write-Output "captured $name ($len bytes)"
}

adb shell am force-stop com.nokorikastudio.plugmap
Start-Sleep -Seconds 1
adb shell am start -n com.nokorikastudio.plugmap/.MainActivity | Out-Null
Start-Sleep -Seconds 3

# 06 spare-focused
adb shell input swipe 540 2100 540 900 300
Start-Sleep -Seconds 1
Capture "plugmap-spare.png"

# back to top-ish then detail
adb shell input swipe 540 900 540 2100 300
Start-Sleep -Seconds 1
adb shell input tap 252 491
Start-Sleep -Seconds 1
Capture "plugmap-detail.png"

adb shell input keyevent 4
Start-Sleep -Seconds 1

# 08 add menu
adb shell input tap 975 216
Start-Sleep -Seconds 1
Capture "plugmap-add-menu.png"

adb shell input keyevent 4
python "e:\PlugMap\tools\inspect_raw.py"
