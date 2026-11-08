# HD glossy nameplate health bar (256x256, white + baked gloss for tinting)
$out = "C:\Users\yu199\Desktop\JugoUI RETAILS\JugoUI\Textures\Nameplates"
New-Item -ItemType Directory -Force $out | Out-Null

function Write-TGA-Lum($path, $col) {
    $w = 256; $h = 256
    $bytes = New-Object System.Collections.Generic.List[byte]
    $hdr = @(0,0,2, 0,0,0,0,0, 0,0,0,0, ($w -band 255),($w -shr 8),($h -band 255),($h -shr 8), 32, 8)
    foreach ($b in $hdr) { $bytes.Add([byte]$b) }
    for ($row = $h - 1; $row -ge 0; $row--) {
        for ($x = 0; $x -lt $w; $x++) {
            $L = $col[$row]
            $bytes.Add([byte]$L); $bytes.Add([byte]$L); $bytes.Add([byte]$L); $bytes.Add(255)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $bytes.ToArray())
}

$col = New-Object byte[] 256
for ($y = 0; $y -lt 256; $y++) {
    $v = $y / 255.0
    $L = 0.82 + 0.18 * (1.0 - $v)
    $d = ($v - 0.16) / 0.08
    $L += 0.16 * [math]::Exp(-1.0 * $d * $d)
    if ($L -gt 1.0) { $L = 1.0 }
    $col[$y] = [math]::Round($L * 255)
}
Write-TGA-Lum "$out\HealthBar.tga" $col
Write-Host "done"
