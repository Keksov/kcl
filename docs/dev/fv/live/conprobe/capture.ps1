# capture.ps1 SECONDS — the live driver's screen polling without the driver: CopyFromScreen of a
# 1080x600 region plus a byte copy every 120 ms; ends by itself
param([int]$Seconds = 40)
Add-Type -AssemblyName System.Drawing
$sw = [System.Diagnostics.Stopwatch]::StartNew(); $n = 0
while ($sw.Elapsed.TotalSeconds -lt $Seconds) {
    $bmp = [System.Drawing.Bitmap]::new(1080, 600, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen(100, 100, 0, 0, [System.Drawing.Size]::new(1080, 600))
    $g.Dispose()
    $d = $bmp.LockBits([System.Drawing.Rectangle]::new(0, 0, 1080, 600), [System.Drawing.Imaging.ImageLockMode]::ReadOnly, $bmp.PixelFormat)
    $buf = [byte[]]::new($d.Stride * 600)
    [System.Runtime.InteropServices.Marshal]::Copy($d.Scan0, $buf, 0, $buf.Length)
    $bmp.UnlockBits($d); $bmp.Dispose(); $n++
    Start-Sleep -Milliseconds 120
}
"captures: $n in $([int]$sw.Elapsed.TotalSeconds) s"
