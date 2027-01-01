$ErrorActionPreference = "Stop"

$Root    = $PSScriptRoot
$RepoTop = (Resolve-Path (Join-Path $Root "..\..")).Path
$Swfmill = Join-Path $RepoTop "tools\swfmill\swfmill.exe"
$Mtasc   = Join-Path $RepoTop "tools\mtasc\mtasc.exe"
$UsbDir  = Join-Path $Root "..\usb"
$FontDir = Join-Path $Root "fonts"

# Ensure Arial TTF fonts exist locally (copied from Windows Fonts at build time; not committed to git)
if (-not (Test-Path $FontDir)) { New-Item -ItemType Directory -Path $FontDir | Out-Null }
foreach ($f in @("arial.ttf", "arialbd.ttf")) {
    $dst = Join-Path $FontDir $f
    if (-not (Test-Path $dst)) {
        $src = Join-Path "$env:WINDIR\Fonts" $f
        if (Test-Path $src) {
            Copy-Item -Force $src $dst
        } else {
            throw "Missing $dst and could not find $src. Place $f in $FontDir before building."
        }
    }
}

$SharedWidgets = @(
    @{ Class = "FlightWidget.as";       Out = "flight.swf" },
    @{ Class = "LedBoardWidget.as";     Out = "ledboard.swf" },
    @{ Class = "LedWallWidget.as";      Out = "ledwall.swf" },
    @{ Class = "DuoSpotlightWidget.as"; Out = "duo.swf" },
    @{ Class = "OverheadWidget.as";     Out = "overhead.swf" },
    @{ Class = "WeatherWidget.as";      Out = "weather.swf" }
)

Push-Location $Root
try {
    Write-Host "[1/4] Bundling shared fonts with swfmill (800x600)..."
    & $Swfmill simple resources.xml base.swf
    if ($LASTEXITCODE -ne 0) { throw "swfmill failed on resources.xml ($LASTEXITCODE)" }

    Write-Host "[2/4] Compiling $($SharedWidgets.Count) shared-font widgets with mtasc..."
    foreach ($w in $SharedWidgets) {
        & $Mtasc -version 8 -swf base.swf -out $w.Out -main -cp src $w.Class
        if ($LASTEXITCODE -ne 0) { throw "mtasc failed on $($w.Class) ($LASTEXITCODE)" }
        if (Test-Path $UsbDir) {
            Copy-Item -Force $w.Out (Join-Path $UsbDir $w.Out)
        }
        $info = Get-Item $w.Out
        Write-Host ("  OK: {0,-15} ({1:N0} bytes)" -f $w.Out, $info.Length)
    }

    Write-Host "[3/4] Bundling & compiling OSM Dark Radar (radar.swf, 800x600)..."
    & $Swfmill simple radar_resources.xml radar_base.swf
    if ($LASTEXITCODE -ne 0) { throw "swfmill failed on radar_resources.xml ($LASTEXITCODE)" }
    & $Mtasc -version 8 -swf radar_base.swf -out radar.swf -main -cp src RadarWidget.as
    if ($LASTEXITCODE -ne 0) { throw "mtasc failed on RadarWidget.as ($LASTEXITCODE)" }
    if (Test-Path $UsbDir) { Copy-Item -Force radar.swf (Join-Path $UsbDir "radar.swf") }
    $rInfo = Get-Item radar.swf
    Write-Host ("  OK: {0,-15} ({1:N0} bytes)" -f $rInfo.Name, $rInfo.Length)

    Write-Host "[4/4] Bundling & compiling Gehry Clock (gehry.swf, 800x600)..."
    & $Swfmill simple gehry_resources.xml gehry_base.swf
    if ($LASTEXITCODE -ne 0) { throw "swfmill failed on gehry_resources.xml ($LASTEXITCODE)" }
    & $Mtasc -version 8 -swf gehry_base.swf -out gehry.swf -main -cp src GehryWidget.as
    if ($LASTEXITCODE -ne 0) { throw "mtasc failed on GehryWidget.as ($LASTEXITCODE)" }
    if (Test-Path $UsbDir) { Copy-Item -Force gehry.swf (Join-Path $UsbDir "gehry.swf") }
    $gInfo = Get-Item gehry.swf
    Write-Host ("  OK: {0,-15} ({1:N0} bytes)" -f $gInfo.Name, $gInfo.Length)
} finally {
    Pop-Location
}
