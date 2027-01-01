param(
    [double]$Lat = 39.7392,
    [double]$Lon = -104.9903,
    [double]$RadiusNm = 20.0,
    [string]$OutPath = (Join-Path $PSScriptRoot "radar_assets\map_cache_20.jpg")
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http

$Zoom = if ($RadiusNm -gt 25) { 10 } else { 11 }
$MaxR = 280
$OutSize = $MaxR * 2
$N = [math]::Pow(2, $Zoom)
$LatRad = $Lat * [math]::PI / 180.0
$XTileF = ($Lon + 180.0) / 360.0 * $N
$Asinh = [math]::Log([math]::Tan($LatRad) + (1.0 / [math]::Cos($LatRad)))
$YTileF = (1.0 - $Asinh / [math]::PI) / 2.0 * $N
$CxT = [int][math]::Floor($XTileF)
$CyT = [int][math]::Floor($YTileF)
$OffX = [int][math]::Floor(($XTileF - $CxT) * 256)
$OffY = [int][math]::Floor(($YTileF - $CyT) * 256)

$nmPerPxTile = (21600.0 * [math]::Cos($LatRad)) / (256.0 * $N)
$targetNmPerPx = $RadiusNm / [double]$MaxR
$scale = $nmPerPxTile / $targetNmPerPx
$cropHalf = [int][math]::Ceiling($MaxR / $scale)

# Compute exact tile range needed to cover the full circle with zero gaps
$minDx = [int][math]::Floor(($OffX - $cropHalf) / 256.0)
$maxDx = [int][math]::Floor(($OffX + $cropHalf) / 256.0)
$minDy = [int][math]::Floor(($OffY - $cropHalf) / 256.0)
$maxDy = [int][math]::Floor(($OffY + $cropHalf) / 256.0)

$cols = $maxDx - $minDx + 1
$rows = $maxDy - $minDy + 1
$grid = New-Object System.Drawing.Bitmap ($cols * 256), ($rows * 256)
$gGrid = [System.Drawing.Graphics]::FromImage($grid)
$gGrid.Clear([System.Drawing.Color]::FromArgb(255, 242, 239, 233))

$client = New-Object System.Net.Http.HttpClient
$client.Timeout = [TimeSpan]::FromSeconds(10)
$client.DefaultRequestHeaders.Add("User-Agent", "Chumby8DeskRadar/1.0 (https://github.com/rr0mer0/chumby-flash-and-kindle-photoframe)")

$total = $cols * $rows
Write-Host "Fetching ${cols}x${rows} ($total) OSM tiles at zoom $Zoom centered on ($Lat, $Lon)..."
$fetched = 0
for ($dx = $minDx; $dx -le $maxDx; $dx++) {
    for ($dy = $minDy; $dy -le $maxDy; $dy++) {
        $tx = $CxT + $dx
        $ty = $CyT + $dy
        $url = "https://tile.openstreetmap.org/$Zoom/$tx/$ty.png"
        try {
            $bytes = $client.GetByteArrayAsync($url).GetAwaiter().GetResult()
            $ms = New-Object System.IO.MemoryStream(,$bytes)
            $tile = New-Object System.Drawing.Bitmap $ms
            $gGrid.DrawImage($tile, ($dx - $minDx) * 256, ($dy - $minDy) * 256, 256, 256)
            $tile.Dispose()
            $ms.Dispose()
            $fetched++
        } catch {
            Write-Warning "Failed tile $url : $_"
        }
        Start-Sleep -Milliseconds 110
    }
}
$gGrid.Dispose()
$client.Dispose()

if ($fetched -lt [int]($total * 0.7)) {
    $grid.Dispose()
    throw "Only fetched $fetched / $total OSM tiles. Check internet access and try again."
}

$centerX = (-$minDx) * 256 + $OffX
$centerY = (-$minDy) * 256 + $OffY

$cropped = New-Object System.Drawing.Bitmap $OutSize, $OutSize
$gCrop = [System.Drawing.Graphics]::FromImage($cropped)
$gCrop.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBilinear
$srcRect = New-Object System.Drawing.Rectangle ($centerX - $cropHalf), ($centerY - $cropHalf), ($cropHalf * 2), ($cropHalf * 2)
$dstRect = New-Object System.Drawing.Rectangle 0, 0, $OutSize, $OutSize
$gCrop.DrawImage($grid, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
$gCrop.Dispose()
$grid.Dispose()

# Apply dark radar blue-slate invert tint + circular mask
$outBmp = New-Object System.Drawing.Bitmap $OutSize, $OutSize
$r2Max = $MaxR * $MaxR
for ($y = 0; $y -lt $OutSize; $y++) {
    $dy = $y - $MaxR
    for ($x = 0; $x -lt $OutSize; $x++) {
        $dx = $x - $MaxR
        if (($dx * $dx + $dy * $dy) -gt $r2Max) {
            $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 10, 14, 20))
            continue
        }
        $p = $cropped.GetPixel($x, $y)
        $lum = [int](0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B)
        $inv = 255 - $lum
        $d = [math]::Max(16, [math]::Min(165, [int]([math]::Pow($inv, 1.15) * 0.42)))
        $r = [math]::Min(255, [int]($d * 0.85))
        $g = [math]::Min(255, [int]($d * 1.10))
        $b = [math]::Min(255, [int]($d * 1.40))
        $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $g, $b))
    }
}
$cropped.Dispose()

New-Item -ItemType Directory -Force -Path (Split-Path $OutPath -Parent) | Out-Null
$jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$encParams = New-Object System.Drawing.Imaging.EncoderParameters 1
$encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 88L
$outBmp.Save($OutPath, $jpegCodec, $encParams)
$outBmp.Dispose()
Write-Host "Saved dark OSM radar basemap ($OutSize x $OutSize) to $OutPath"
