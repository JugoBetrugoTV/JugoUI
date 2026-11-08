# High-res anti-aliased cursor ring (256x256, 32-bit TGA, white + alpha)
$out = "C:\Users\yu199\Desktop\JugoUI RETAILS\JugoUI\Textures\Cursor"
New-Item -ItemType Directory -Force $out | Out-Null

function Write-TGA($path, $alpha) {
    $w = 256; $h = 256
    $bytes = New-Object System.Collections.Generic.List[byte]
    $hdr = @(0,0,2, 0,0,0,0,0, 0,0,0,0, ($w -band 255),($w -shr 8),($h -band 255),($h -shr 8), 32, 8)
    foreach ($b in $hdr) { $bytes.Add([byte]$b) }
    for ($row = $h - 1; $row -ge 0; $row--) {
        for ($x = 0; $x -lt $w; $x++) {
            $a = $alpha[$row * $w + $x]
            $bytes.Add(255); $bytes.Add(255); $bytes.Add(255); $bytes.Add([byte]$a)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $bytes.ToArray())
}

# Coverage of a thin ring with smooth (anti-aliased) edges via a distance band.
function Ring($cx, $cy, $rOuter, $rInner) {
    $grid = New-Object byte[] (256*256)
    $mid = ($rOuter + $rInner) / 2
    $half = ($rOuter - $rInner) / 2
    for ($y = 0; $y -lt 256; $y++) {
        for ($x = 0; $x -lt 256; $x++) {
            $dx = $x - $cx; $dy = $y - $cy
            $d = [math]::Sqrt($dx*$dx + $dy*$dy)
            # distance from the ring centre-line; 0 = full, >half = empty, AA over 1.5px
            $edge = $half - [math]::Abs($d - $mid)
            $a = 0.0
            if ($edge -ge 1.5) { $a = 1.0 }
            elseif ($edge -gt 0) { $a = $edge / 1.5 }
            $grid[$y*256+$x] = [byte]([math]::Round($a * 255))
        }
    }
    return $grid
}

# Main ring: crisp, fairly thin
Write-TGA "$out\Ring.tga" (Ring 128 128 120 100)
# Thinner inner accent ring for layering
Write-TGA "$out\RingThin.tga" (Ring 128 128 74 66)
Write-Host "done"
