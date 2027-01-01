<#
.SYNOPSIS
    Optimizes photos (.jpg, .png, .heic, .webp, .bmp, .gif) for the Kindle Paperwhite 11th Gen (1236x1648 e-ink screen).
.DESCRIPTION
    Easiest way to use:
      - Drag-and-drop photos or a folder onto Convert-Photos-To-Kindle.bat
      - OR double-click Convert-Photos-To-Kindle.bat to pick a folder via a normal Windows dialog
    Automatically detects your plugged-in Kindle drive (any drive letter labeled "Kindle").
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory = $false)]
    [string]$InputFolder,

    [Parameter(Mandatory = $false)]
    [string]$OutputFolder,

    [ValidateSet('Crop', 'Fit')]
    [string]$Mode = 'Crop',

    [ValidateSet('White', 'Black')]
    [string]$BorderColor = 'White',

    [double]$Contrast = 1.12,

    [switch]$Interactive,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$DroppedPaths
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$targetW = 1236
$targetH = 1648
$extensions = @('.jpg', '.jpeg', '.png', '.bmp', '.gif', '.heic', '.heif', '.webp')

function Find-KindlePhotosFolder {
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
        try {
            if ($d.IsReady -and ($d.VolumeLabel -eq 'Kindle' -or (Test-Path (Join-Path $d.RootDirectory.FullName 'photoframe')))) {
                return (Join-Path $d.RootDirectory.FullName 'photoframe\photos')
            }
        } catch {}
    }
    return $null
}

# Collect input files from DroppedPaths, InputFolder, or interactive folder picker
$files = New-Object System.Collections.Generic.List[System.IO.FileInfo]

if ($DroppedPaths -and $DroppedPaths.Count -gt 0) {
    foreach ($p in $DroppedPaths) {
        if (Test-Path $p -PathType Container) {
            foreach ($f in (Get-ChildItem -Path $p -File)) {
                if ($extensions -contains $f.Extension.ToLower()) { $files.Add($f) }
            }
        } elseif (Test-Path $p -PathType Leaf) {
            $fi = Get-Item $p
            if ($extensions -contains $fi.Extension.ToLower()) { $files.Add($fi) }
        }
    }
} elseif ($InputFolder) {
    if (-not (Test-Path $InputFolder)) {
        throw "Input folder not found: $InputFolder"
    }
    foreach ($f in (Get-ChildItem -Path $InputFolder -File)) {
        if ($extensions -contains $f.Extension.ToLower()) { $files.Add($f) }
    }
} elseif ($Interactive) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Select the folder containing the photos you want to put on your Kindle'
    $dlg.SelectedPath = [Environment]::GetFolderPath('UserProfile') + '\Downloads'
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        Write-Host 'Cancelled.'
        exit 0
    }
    foreach ($f in (Get-ChildItem -Path $dlg.SelectedPath -File)) {
        if ($extensions -contains $f.Extension.ToLower()) { $files.Add($f) }
    }
} else {
    throw 'Please pass -InputFolder, drop files onto Convert-Photos-To-Kindle.bat, or use -Interactive.'
}

if ($files.Count -eq 0) {
    Write-Host 'No supported images (.jpg, .png, .heic, .webp, .bmp, .gif) found.'
    exit 0
}

# Resolve output folder (auto-detect plugged-in Kindle if not specified)
if (-not $OutputFolder) {
    $kindleOut = Find-KindlePhotosFolder
    if ($kindleOut) {
        $OutputFolder = $kindleOut
        Write-Host "Found Kindle automatically -> $OutputFolder"
    } else {
        $OutputFolder = Join-Path $PSScriptRoot 'converted_photos'
        Write-Host "Kindle not plugged in via USB -> saving converted PNGs to: $OutputFolder"
        Write-Host "  (You can drag those PNGs into your Kindle's photoframe\photos\ folder later.)"
    }
}

if (-not (Test-Path $OutputFolder)) {
    New-Item -ItemType Directory -Path $OutputFolder -Force | Out-Null
}

function Apply-OrientationToBitmap([System.Drawing.Bitmap]$bmp, [int]$orient) {
    switch ($orient) {
        2 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX) }
        3 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipNone) }
        4 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipX) }
        5 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipX) }
        6 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipNone) }
        7 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate270FlipX) }
        8 { $bmp.RotateFlip([System.Drawing.RotateFlipType]::Rotate270FlipNone) }
    }
}

function Load-ImageAsBitmap([string]$path) {
    $ext = [System.IO.Path]::GetExtension($path).ToLower()
    if ($ext -in @('.heic', '.heif', '.webp')) {
        $fs = [System.IO.File]::OpenRead($path)
        try {
            $decoder = [System.Windows.Media.Imaging.BitmapDecoder]::Create(
                $fs,
                [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,
                [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            )
            $frame = $decoder.Frames[0]

            $orient = 1
            try {
                $meta = $frame.Metadata -as [System.Windows.Media.Imaging.BitmapMetadata]
                if ($meta) {
                    foreach ($q in @('System.Photo.Orientation', '/app1/ifd/{ushort=274}', '/ifd/{ushort=274}')) {
                        if ($meta.ContainsQuery($q)) {
                            $val = $meta.GetQuery($q)
                            if ($val) { $orient = [int]$val; break }
                        }
                    }
                }
            } catch {}

            $enc = New-Object System.Windows.Media.Imaging.BmpBitmapEncoder
            $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($frame))
            $ms = New-Object System.IO.MemoryStream
            $enc.Save($ms)
            $ms.Position = 0
            $tmp = New-Object System.Drawing.Bitmap($ms)
            $bmp = New-Object System.Drawing.Bitmap($tmp)
            $tmp.Dispose()
            $ms.Dispose()

            Apply-OrientationToBitmap $bmp $orient
            return $bmp
        } finally {
            $fs.Dispose()
        }
    } else {
        $img = [System.Drawing.Image]::FromFile($path)
        try {
            $orient = 1
            $orientId = 0x0112
            if ($img.PropertyIdList -contains $orientId) {
                $prop = $img.GetPropertyItem($orientId)
                $orient = [BitConverter]::ToUInt16($prop.Value, 0)
            }
            $bmp = New-Object System.Drawing.Bitmap($img)
            Apply-OrientationToBitmap $bmp $orient
            return $bmp
        } finally {
            $img.Dispose()
        }
    }
}

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class EinkDither {
    public static Bitmap Process(Bitmap src, double contrast) {
        int w = src.Width;
        int h = src.Height;
        Bitmap dst = new Bitmap(w, h, PixelFormat.Format24bppRgb);

        Rectangle rect = new Rectangle(0, 0, w, h);
        BitmapData sData = src.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
        BitmapData dData = dst.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format24bppRgb);

        int sStride = sData.Stride;
        int dStride = dData.Stride;
        byte[] sBytes = new byte[Math.Abs(sStride) * h];
        byte[] dBytes = new byte[Math.Abs(dStride) * h];
        Marshal.Copy(sData.Scan0, sBytes, 0, sBytes.Length);
        src.UnlockBits(sData);

        double[] lum = new double[w * h];
        for (int y = 0; y < h; y++) {
            int row = y * sStride;
            for (int x = 0; x < w; x++) {
                int idx = row + x * 3;
                double b = sBytes[idx];
                double g = sBytes[idx + 1];
                double r = sBytes[idx + 2];
                double gray = 0.299 * r + 0.587 * g + 0.114 * b;
                gray = (gray - 128.0) * contrast + 128.0;
                if (gray < 0) gray = 0;
                if (gray > 255) gray = 255;
                lum[y * w + x] = gray;
            }
        }

        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int p = y * w + x;
                double oldVal = lum[p];
                double newVal = Math.Round(oldVal / 17.0) * 17.0;
                if (newVal < 0) newVal = 0;
                if (newVal > 255) newVal = 255;
                double err = oldVal - newVal;

                byte outByte = (byte)newVal;
                int dIdx = y * dStride + x * 3;
                dBytes[dIdx]     = outByte;
                dBytes[dIdx + 1] = outByte;
                dBytes[dIdx + 2] = outByte;

                if (x + 1 < w) lum[p + 1] += err * 7.0 / 16.0;
                if (y + 1 < h) {
                    if (x > 0)     lum[p + w - 1] += err * 3.0 / 16.0;
                                   lum[p + w]     += err * 5.0 / 16.0;
                    if (x + 1 < w) lum[p + w + 1] += err * 1.0 / 16.0;
                }
            }
        }

        Marshal.Copy(dBytes, 0, dData.Scan0, dBytes.Length);
        dst.UnlockBits(dData);
        return dst;
    }
}
"@

Write-Host "Converting $($files.Count) photo(s) -> $OutputFolder ($Mode, 1236x1648 e-ink grayscale)..."
$i = 0
$failed = 0
foreach ($f in $files) {
    $i++
    try {
        $img = Load-ImageAsBitmap $f.FullName
        try {
            $canvas = New-Object System.Drawing.Bitmap($targetW, $targetH, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
            $g = [System.Drawing.Graphics]::FromImage($canvas)
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

            $bg = if ($BorderColor -eq 'Black') { [System.Drawing.Color]::Black } else { [System.Drawing.Color]::White }
            $g.Clear($bg)

            $scaleX = $targetW / [double]$img.Width
            $scaleY = $targetH / [double]$img.Height
            $scale = if ($Mode -eq 'Crop') { [Math]::Max($scaleX, $scaleY) } else { [Math]::Min($scaleX, $scaleY) }

            $drawW = [int][Math]::Round($img.Width * $scale)
            $drawH = [int][Math]::Round($img.Height * $scale)
            $drawX = [int][Math]::Floor(($targetW - $drawW) / 2.0)
            $drawY = [int][Math]::Floor(($targetH - $drawH) / 2.0)

            $g.DrawImage($img, $drawX, $drawY, $drawW, $drawH)
            $g.Dispose()

            $dithered = [EinkDither]::Process($canvas, $Contrast)
            $canvas.Dispose()

            $outName = [System.IO.Path]::GetFileNameWithoutExtension($f.Name) + '.png'
            $outPath = Join-Path $OutputFolder $outName
            $dithered.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
            $dithered.Dispose()

            Write-Host ("  [{0}/{1}] {2} -> {3}" -f $i, $files.Count, $f.Name, $outName)
        } finally {
            $img.Dispose()
        }
    } catch {
        $failed++
        Write-Warning ("  [{0}/{1}] Failed on {2}: {3}" -f $i, $files.Count, $f.Name, $_.Exception.Message)
    }
}

if ($failed -gt 0) {
    Write-Host "Completed with $failed failure(s). For .heic/.webp files, make sure Windows 'HEIF Image Extensions' and 'WebP Image Extensions' are installed from the Microsoft Store."
} else {
    Write-Host "Done! All $($files.Count) photo(s) converted. If your Kindle is plugged in, safely eject it when ready."
}
