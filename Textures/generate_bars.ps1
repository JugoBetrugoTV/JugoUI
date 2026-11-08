# HD glossy statusbar textures (256x256, white + baked luminance gloss).
# White so SetStatusBarColor tints them; the vertical gloss gives the HD look.
$out = "C:\Users\yu199\Desktop\JugoUI RETAILS\JugoUI\Textures"

function Write-TGA($path, $rgb) {
    $w = 256; $h = 256
    $bytes = New-Object System.Collections.Generic.List[byte]
    $hdr = @(0,0,2, 0,0,0,0,0, 0,0,0,0, ($w -band 255),($w -shr 8),($h -band 255),($h -shr 8), 32, 8)
    foreach ($b in $hdr) { $bytes.Add([byte]$b) }
    for ($row = $h - 1; $row -ge 0; $row--) {
        for ($x = 0; $x -lt $w; $x++) {
            $L = $rgb[$row]
            $bytes.Add([byte]$L); $bytes.Add([byte]$L); $bytes.Add([byte]$L); $bytes.Add(255)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $bytes.ToArray())
}

function Gloss($topSheen) {
    $col = New-Object byte[] 256
    for ($y = 0; $y -lt 256; $y++) {
        $v = $y / 255.0                      # 0 top -> 1 bottom
        $L = 0.80 + 0.20 * (1.0 - $v)        # bright top, slightly darker bottom
        # bright sheen band near the top
        $d = ($v - 0.13) / 0.07
        $L += $topSheen * [math]::Exp(-1.0 * $d * $d)
        # faint reflection near the bottom
        $d2 = ($v - 0.92) / 0.05
        $L += 0.06 * [math]::Exp(-1.0 * $d2 * $d2)
        if ($L -gt 1.0) { $L = 1.0 }
        if ($L -lt 0.0) { $L = 0.0 }
        $col[$y] = [math]::Round($L * 255)
    }
    return $col
}

Write-TGA "$out\HQ_HealthBar.tga" (Gloss 0.18)
Write-TGA "$out\HQ_PowerBar.tga"  (Gloss 0.16)
Write-TGA "$out\HQ_StatusBar.tga" (Gloss 0.18)
Write-Host "done"
