Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase, System.Drawing

function Get-IconPngBytes([int]$size) {
    $visual = New-Object System.Windows.Media.DrawingVisual
    $ctx = $visual.RenderOpen()
    $scale = $size / 1024.0
    $ctx.PushTransform((New-Object System.Windows.Media.ScaleTransform($scale, $scale)))
    
    # 1. Dark squircle background (#0a0a0a, rx=230) matching Atsuko _Final.svg exactly
    $bgBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(255, 10, 10, 10))
    $ctx.DrawRoundedRectangle($bgBrush, $null, (New-Object System.Windows.Rect(0, 0, 1024, 1024)), 230, 230)
    
    # 2. Subtle white border (stroke="#fff" stroke-opacity=".10" stroke-width="6", rx=227)
    $borderPen = New-Object System.Windows.Media.Pen(
        (New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Color]::FromArgb(25, 255, 255, 255))),
        6.0
    )
    $ctx.DrawRoundedRectangle($null, $borderPen, (New-Object System.Windows.Rect(3, 3, 1018, 1018)), 227, 227)
    
    # 3. Logo path geometry (stroke="#fff" stroke-width="65.8" round caps/joins)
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
    
    $ctx.Pop()
    $ctx.Close()
    
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($size, $size, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($visual)
    
    $encoder = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $null = $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    
    $ms = New-Object System.IO.MemoryStream
    $encoder.Save($ms)
    $bytes = $ms.ToArray()
    $ms.Close()
    return ,$bytes
}

function Save-Png([int]$size, [string]$outputPath) {
    [byte[]]$bytes = Get-IconPngBytes $size
    [System.IO.File]::WriteAllBytes($outputPath, $bytes)
    Write-Host "Saved PNG: $outputPath ($size x $size, $($bytes.Length) bytes)"
}

# 1. Update SVG files
$svgContent = [System.IO.File]::ReadAllText("Atsuko _Final.svg")
[System.IO.File]::WriteAllText("assets/atsuko-app-icon.svg", $svgContent)
[System.IO.File]::WriteAllText("assets/Atsuko - AppIcon.svg", $svgContent)
Write-Host "Saved SVGs."

# 2. Update all PNG icon resolutions
Save-Png 512 "assets/icons/icon-512.png"
Save-Png 384 "assets/icons/icon-384.png"
Save-Png 192 "assets/icons/icon-192.png"
Save-Png 152 "assets/icons/icon-152.png"
Save-Png 144 "assets/icons/icon-144.png"
Save-Png 128 "assets/icons/icon-128.png"
Save-Png 96  "assets/icons/icon-96.png"
Save-Png 72  "assets/icons/icon-72.png"

# Maskable icons now ALSO use the exact squircle so Windows shortcuts NEVER get sharp 90-degree black squares
Save-Png 512 "assets/icons/icon-maskable-512.png"
Save-Png 192 "assets/icons/icon-maskable-192.png"

# Root assets
Save-Png 512 "assets/app icon main.png"
Save-Png 512 "assets/App Icon Main for Mobile Only.png"
Save-Png 512 "assets/AppIconMain.png"
Save-Png 512 "assets/AppIconMainForMobileOnly.png"

# 3. Create Windows Multi-Resolution ICO
$icoSizes = @(256, 128, 64, 48, 32, 16)
$icoFrames = [System.Collections.Generic.List[PSObject]]::new()
foreach ($sz in $icoSizes) {
    [byte[]]$frameBytes = Get-IconPngBytes $sz
    $icoFrames.Add([PSCustomObject]@{
        Size = $sz
        Bytes = $frameBytes
    })
}

$msIco = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter($msIco)

# ICONDIR Header (6 bytes)
$bw.Write([UInt16]0)                 # Reserved
$bw.Write([UInt16]1)                 # Type 1 = ICO
$bw.Write([UInt16]$icoFrames.Count)  # Image count

# Directory entries offset starts after header (6 bytes) + (count * 16 bytes)
$dataOffset = 6 + ($icoFrames.Count * 16)

# Write ICONDIRENTRY (16 bytes each)
foreach ($frame in $icoFrames) {
    $szByte = if ($frame.Size -ge 256) { [byte]0 } else { [byte]$frame.Size }
    $bw.Write($szByte)                               # Width
    $bw.Write($szByte)                               # Height
    $bw.Write([byte]0)                               # Color count
    $bw.Write([byte]0)                               # Reserved
    $bw.Write([UInt16]1)                             # Color planes
    $bw.Write([UInt16]32)                            # Bit depth
    $bw.Write([UInt32]$frame.Bytes.Length)           # Image size in bytes
    $bw.Write([UInt32]$dataOffset)                   # Offset of image data
    $dataOffset += $frame.Bytes.Length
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
Write-Host "Generated favicon.ico ($($icoBytes.Length) bytes)"

# 4. Verify ICO is valid
$testIcon = New-Object System.Drawing.Icon("favicon.ico")
Write-Host "Verification: favicon.ico loaded successfully! Size: $($testIcon.Width)x$($testIcon.Height)"
$testIcon.Dispose()
