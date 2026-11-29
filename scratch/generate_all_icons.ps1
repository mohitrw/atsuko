Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase, System.Drawing

function Render-AtsukoIconBytes([int]$size, [bool]$maskable = $false) {
    $visual = New-Object System.Windows.Media.DrawingVisual
    $ctx = $visual.RenderOpen()
    
    $scale = $size / 1024.0
    $transform = New-Object System.Windows.Media.ScaleTransform($scale, $scale)
    $ctx.PushTransform($transform)
    
    # 1. Background dark rounded rect or full bleed for maskable
    $bgBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(255, 10, 10, 10))
    if ($maskable) {
        # Full bleed square for maskable so OS masks (circles/squircles) never show transparent corner artifacts
        $ctx.DrawRectangle($bgBrush, $null, (New-Object System.Windows.Rect(0, 0, 1024, 1024)))
    } else {
        # Squircle matching Atsuko _Final.svg
        $ctx.DrawRoundedRectangle($bgBrush, $null, (New-Object System.Windows.Rect(0, 0, 1024, 1024)), 230, 230)
    }
    
    # 2. Subtle border rect: stroke="#fff" stroke-opacity=".10" stroke-width="6"
    $borderPen = New-Object System.Windows.Media.Pen(
        (New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(25, 255, 255, 255))),
        6.0
    )
    $ctx.DrawRoundedRectangle($null, $borderPen, (New-Object System.Windows.Rect(3, 3, 1018, 1018)), 227, 227)
    
    # 3. Logo strokes: stroke="#fff" stroke-width="65.8" stroke-linecap="round" stroke-linejoin="round"
    $logoPen = New-Object System.Windows.Media.Pen(
        (New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Colors]::White)),
        65.8
    )
    $logoPen.StartLineCap = [System.Windows.Media.PenLineCap]::Round
    $logoPen.EndLineCap = [System.Windows.Media.PenLineCap]::Round
    $logoPen.LineJoin = [System.Windows.Media.PenLineJoin]::Round
    
    $path1 = [System.Windows.Media.Geometry]::Parse("M 207.4,759.7 L 494.1,287.8 L 790.2,764.4")
    $path2 = [System.Windows.Media.Geometry]::Parse("M 790.2,764.4 L 393.6,764.4 L 602.2,507.8")
    $path3 = [System.Windows.Media.Geometry]::Parse("M 681.2,404.4 L 827.8,639.4")
    
    $ctx.DrawGeometry($null, $logoPen, $path1)
    $ctx.DrawGeometry($null, $logoPen, $path2)
    $ctx.DrawGeometry($null, $logoPen, $path3)
    
    $ctx.Pop() # transform
    $ctx.Close()
    
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($size, $size, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($visual)
    
    $encoder = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    
    $ms = New-Object System.IO.MemoryStream
    $encoder.Save($ms)
    $bytes = $ms.ToArray()
    $ms.Close()
    return $bytes
}

function Save-Icon([int]$size, [string]$outputPath, [bool]$maskable = $false) {
    $bytes = Render-AtsukoIconBytes $size $maskable
    [System.IO.File]::WriteAllBytes($outputPath, $bytes)
    Write-Host "Saved: $outputPath ($size x $size)"
}

# 1. Update SVG files
$svgContent = [System.IO.File]::ReadAllText("Atsuko _Final.svg")
[System.IO.File]::WriteAllText("assets/atsuko-app-icon.svg", $svgContent)
[System.IO.File]::WriteAllText("assets/Atsuko - AppIcon.svg", $svgContent)
Write-Host "Updated assets/atsuko-app-icon.svg and assets/Atsuko - AppIcon.svg"

# 2. Update assets/icons/*.png
Save-Icon 512 "assets/icons/icon-512.png" $false
Save-Icon 384 "assets/icons/icon-384.png" $false
Save-Icon 192 "assets/icons/icon-192.png" $false
Save-Icon 152 "assets/icons/icon-152.png" $false
Save-Icon 144 "assets/icons/icon-144.png" $false
Save-Icon 128 "assets/icons/icon-128.png" $false
Save-Icon 96  "assets/icons/icon-96.png"  $false
Save-Icon 72  "assets/icons/icon-72.png"  $false

Save-Icon 512 "assets/icons/icon-maskable-512.png" $true
Save-Icon 192 "assets/icons/icon-maskable-192.png" $true

# 3. Update root assets PNG icons
Save-Icon 512 "assets/app icon main.png" $false
Save-Icon 512 "assets/App Icon Main for Mobile Only.png" $false
Save-Icon 512 "assets/AppIconMain.png" $false
Save-Icon 512 "assets/AppIconMainForMobileOnly.png" $false

# 4. Generate multi-resolution .ico for Windows 11 Taskbar & Browser Favicon
# Sizes in ico: 256, 128, 64, 48, 32, 16
$icoSizes = @(256, 128, 64, 48, 32, 16)
$icoFrames = @()
foreach ($sz in $icoSizes) {
    $icoFrames += @{
        Size = $sz
        Bytes = Render-AtsukoIconBytes $sz $false
    }
}

$msIco = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($msIco)

# ICONDIR Header (6 bytes)
$bw.Write([UInt16]0) # Reserved
$bw.Write([UInt16]1) # Type 1 = ICO
$bw.Write([UInt16]$icoFrames.Count) # Image count

$offset = 6 + ($icoFrames.Count * 16)

# Write ICONDIRENTRY (16 bytes each)
foreach ($frame in $icoFrames) {
    $szByte = if ($frame.Size -ge 256) { [byte]0 } else { [byte]$frame.Size }
    $bw.Write($szByte) # Width
    $bw.Write($szByte) # Height
    $bw.Write([byte]0) # Color count
    $bw.Write([byte]0) # Reserved
    $bw.Write([UInt16]1) # Color planes
    $bw.Write([UInt16]32) # Bit depth
    $bw.Write([UInt32]$frame.Bytes.Length) # Image size in bytes
    $bw.Write([UInt32]$offset) # Offset
    $offset += $frame.Bytes.Length
}

# Write PNG payloads
foreach ($frame in $icoFrames) {
    $bw.Write($frame.Bytes)
}

$bw.Flush()
$icoBytes = $msIco.ToArray()
$bw.Close()
$msIco.Close()

[System.IO.File]::WriteAllBytes("favicon.ico", $icoBytes)
[System.IO.File]::WriteAllBytes("assets/favicon.ico", $icoBytes)
Write-Host "Generated multi-resolution favicon.ico and assets/favicon.ico"
Write-Host "All icons generated successfully!"
