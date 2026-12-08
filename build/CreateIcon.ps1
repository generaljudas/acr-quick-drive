# Convert the original artwork into a multi-resolution Windows icon.
param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Drawing
$source = [Drawing.Image]::FromFile((Join-Path $root 'app/QuickDrive.png'))
$frames = @()
try {
    foreach ($size in @(16,20,24,32,40,48,64,128,256)) {
        $bitmap = New-Object Drawing.Bitmap($size,$size,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        $stream = New-Object IO.MemoryStream
        $attributes = New-Object Drawing.Imaging.ImageAttributes
        try {
            $graphics.CompositingMode = 'SourceCopy'
            $graphics.CompositingQuality = 'HighQuality'
            $graphics.InterpolationMode = 'HighQualityBicubic'
            $graphics.PixelOffsetMode = 'HighQuality'
            $attributes.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
            $rectangle = New-Object Drawing.Rectangle(0,0,$size,$size)
            $graphics.DrawImage($source,$rectangle,0,0,$source.Width,$source.Height,
                [Drawing.GraphicsUnit]::Pixel,$attributes)
            if ($size -eq 256) {
                $bitmap.Save($stream,[Drawing.Imaging.ImageFormat]::Png)
                $bytes = $stream.ToArray()
            } else {
                # DIB frames keep small icons compatible with .NET Framework WinForms.
                $bitmap.Save($stream,[Drawing.Imaging.ImageFormat]::Bmp)
                $bmp = $stream.ToArray()
                if ([BitConverter]::ToInt32($bmp,14) -ne 40 -or
                    [BitConverter]::ToInt32($bmp,10) -ne 54) { throw 'Unexpected bitmap header.' }
                $maskLength = [int]([Math]::Ceiling($size / 32) * 4 * $size)
                $bytes = New-Object byte[] ($bmp.Length - 14 + $maskLength)
                [Array]::Copy($bmp,14,$bytes,0,$bmp.Length - 14)
                [BitConverter]::GetBytes([int]($size * 2)).CopyTo($bytes,8)
            }
            $frames += [pscustomobject]@{Size=$size;Bytes=$bytes}
        } finally {
            $attributes.Dispose()
            $stream.Dispose()
            $graphics.Dispose()
            $bitmap.Dispose()
        }
    }
} finally { $source.Dispose() }

$output = Join-Path $root 'app/QuickDrive.ico'
$stream = [IO.File]::Create($output)
$writer = New-Object IO.BinaryWriter($stream)
try {
    $writer.Write([uint16]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]$frames.Count)
    $offset = 6 + 16 * $frames.Count
    foreach ($frame in $frames) {
        $dimension = if ($frame.Size -eq 256) {0} else {$frame.Size}
        $writer.Write([byte]$dimension)
        $writer.Write([byte]$dimension)
        $writer.Write([byte]0)
        $writer.Write([byte]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]32)
        $writer.Write([uint32]$frame.Bytes.Length)
        $writer.Write([uint32]$offset)
        $offset += $frame.Bytes.Length
    }
    foreach ($frame in $frames) { $writer.Write([byte[]]$frame.Bytes) }
} finally { $writer.Dispose(); $stream.Dispose() }
Write-Output "Created $output with $($frames.Count) sizes."
