param([string]$Name = 'zt_shot', [int]$Width = 1600, [int[]]$Crop)
# Takes an in-game screenshot and saves a smaller JPEG next to this script. -Crop x,y,w,h in full-res pixels.
$g = Join-Path $PSScriptRoot 'game.ps1'
$r = ((& $g screenshot_capture "{`"Filename`":`"$Name`",`"show_ui`":true,`"unique_suffix`":true}" 2000 | Select-Object -Skip 1) -join '') | ConvertFrom-Json
do { Start-Sleep 1; $st = ((& $g screenshot_get_last '{}' 2000 | Select-Object -Skip 1) -join '') | ConvertFrom-Json } until ($st.saved)
Add-Type -AssemblyName System.Drawing
$img = [Drawing.Image]::FromFile($r.path)
$rect = if ($Crop) { New-Object Drawing.Rectangle $Crop[0], $Crop[1], $Crop[2], $Crop[3] } else { New-Object Drawing.Rectangle 0, 0, $img.Width, $img.Height }
$h = [int]($rect.Height * $Width / $rect.Width)
$b = New-Object Drawing.Bitmap $Width, $h
$gr = [Drawing.Graphics]::FromImage($b)
$gr.DrawImage($img, (New-Object Drawing.Rectangle 0, 0, $Width, $h), $rect, [Drawing.GraphicsUnit]::Pixel)
$out = Join-Path $PSScriptRoot "$Name.jpg"
$b.Save($out, [Drawing.Imaging.ImageFormat]::Jpeg)
$img.Dispose(); $b.Dispose(); $gr.Dispose()
Remove-Item $r.path
$out
