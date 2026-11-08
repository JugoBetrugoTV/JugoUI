# JugoUI flat icon generator (64x64 TGA, white glyph on alpha)
$out = "C:\Users\yu199\Desktop\JugoUI RETAILS\JugoUI\Textures\Icons\Flat"

function Write-TGA($path, $alphaGrid) {
    $w = 64; $h = 64
    $bytes = New-Object System.Collections.Generic.List[byte]
    $hdr = @(0,0,2, 0,0,0,0,0, 0,0,0,0, ($w -band 255),($w -shr 8),($h -band 255),($h -shr 8), 32, 8)
    foreach ($b in $hdr) { $bytes.Add([byte]$b) }
    for ($row = $h - 1; $row -ge 0; $row--) {
        for ($x = 0; $x -lt $w; $x++) {
            $a = $alphaGrid[$row * 64 + $x]
            $bytes.Add(255); $bytes.Add(255); $bytes.Add(255); $bytes.Add([byte]$a)
        }
    }
    [System.IO.File]::WriteAllBytes($path, $bytes.ToArray())
}

function InRect($x,$y,$x0,$y0,$x1,$y1) { ($x -ge $x0) -and ($x -le $x1) -and ($y -ge $y0) -and ($y -le $y1) }
function InCirc($x,$y,$cx,$cy,$r) { (($x-$cx)*($x-$cx)+($y-$cy)*($y-$cy)) -le ($r*$r) }

function Make-Icon($name, $test) {
    $grid = New-Object byte[] (64*64)
    for ($y = 0; $y -lt 64; $y++) {
        for ($x = 0; $x -lt 64; $x++) {
            if (& $test $x $y) { $grid[$y*64+$x] = 255 }
        }
    }
    Write-TGA "$out\$name.tga" $grid
    Write-Host "ok $name"
}

Make-Icon "general" { param($x,$y)
    (InRect $x $y 8 15 56 20) -or (InRect $x $y 8 29 56 34) -or (InRect $x $y 8 43 56 48) -or
    (InCirc $x $y 40 17 7) -or (InCirc $x $y 22 31 7) -or (InCirc $x $y 44 45 7) }

Make-Icon "unitframes" { param($x,$y)
    ((InRect $x $y 6 12 58 52) -and -not (InRect $x $y 12 18 52 46)) -or (InCirc $x $y 21 32 6) -or (InRect $x $y 32 28 50 36) }

Make-Icon "raidframes" { param($x,$y)
    (InRect $x $y 8 8 29 29) -or (InRect $x $y 35 8 56 29) -or (InRect $x $y 8 35 29 56) -or (InRect $x $y 35 35 56 56) }

Make-Icon "castbar" { param($x,$y)
    ((InRect $x $y 6 22 58 42) -and -not (InRect $x $y 11 27 53 37)) -or (InRect $x $y 11 27 38 37) -or (InCirc $x $y 44 32 5) }

Make-Icon "actionbars" { param($x,$y)
    $cx = (($x -ge 8) -and ($x -le 20)) -or (($x -ge 26) -and ($x -le 38)) -or (($x -ge 44) -and ($x -le 56))
    $cy = (($y -ge 8) -and ($y -le 20)) -or (($y -ge 26) -and ($y -le 38)) -or (($y -ge 44) -and ($y -le 56))
    $cx -and $cy }

Make-Icon "buffs" { param($x,$y) (InRect $x $y 26 8 38 56) -or (InRect $x $y 8 26 56 38) }

Make-Icon "nameplates" { param($x,$y)
    (InRect $x $y 8 12 56 26) -or (([math]::Abs($x-32)+[math]::Abs($y-44)) -le 12) }

Make-Icon "fct" { param($x,$y)
    if (-not (InCirc $x $y 32 32 26)) { return $false }
    ([math]::Abs($x-$y) -le 5) -or ([math]::Abs($x+$y-63) -le 5) -or (InRect $x $y 28 6 36 58) -or (InRect $x $y 6 28 58 36) }

Make-Icon "chat" { param($x,$y)
    (InRect $x $y 6 10 58 40) -or (($x -ge 16) -and ($y -ge 40) -and ((($x-16)+($y-40)) -le 14)) }

Make-Icon "minimap" { param($x,$y)
    $body = (InCirc $x $y 32 24 15) -or (($y -ge 24) -and ($y -le 54) -and ([math]::Abs($x-32) -le (54-$y)*0.5))
    $body -and -not (InCirc $x $y 32 24 6) }

Make-Icon "tooltip" { param($x,$y)
    ((InRect $x $y 6 8 58 56) -and -not (InRect $x $y 11 13 53 51)) -or
    (InRect $x $y 14 18 44 23) -or (InRect $x $y 14 29 50 34) -or (InRect $x $y 14 40 50 45) }

Make-Icon "bags" { param($x,$y)
    (InRect $x $y 12 26 52 56) -or ((InCirc $x $y 32 26 11) -and -not (InCirc $x $y 32 26 5) -and ($y -le 26)) }

Make-Icon "xpbar" { param($x,$y)
    ((InRect $x $y 6 24 58 42) -and -not (InRect $x $y 11 29 53 37)) -or (InRect $x $y 11 29 36 37) }

Make-Icon "skins" { param($x,$y)
    ((InCirc $x $y 32 32 23) -and -not (InCirc $x $y 32 32 15)) -or (InCirc $x $y 26 26 4) -or (InCirc $x $y 38 24 4) -or (InCirc $x $y 40 38 4) }

Make-Icon "qol" { param($x,$y)
    (($x -ge 12) -and ($x -le 27) -and ([math]::Abs($y-($x+20)) -le 5)) -or
    (($x -ge 25) -and ($x -le 52) -and ([math]::Abs($y-(72-$x)) -le 5)) }

Make-Icon "pvp" { param($x,$y)
    (InRect $x $y 8 8 56 56) -and (([math]::Abs($x-$y) -le 6) -or ([math]::Abs($x+$y-63) -le 6)) }

Make-Icon "pve" { param($x,$y)
    $s = (InCirc $x $y 32 27 18) -or (InRect $x $y 24 38 40 52)
    $s -and -not ((InCirc $x $y 25 25 4) -or (InCirc $x $y 39 25 4) -or (([math]::Abs($x-32)+[math]::Abs($y-34)) -le 3)) }

Make-Icon "profiles" { param($x,$y)
    (InCirc $x $y 32 20 10) -or ((InCirc $x $y 32 50 18) -and ($y -le 50)) }

Make-Icon "debug" { param($x,$y)
    $t = ($y -ge 10) -and ($y -le 52) -and ([math]::Abs($x-32) -le ($y-10)*0.58)
    $t -and -not ((InRect $x $y 29 22 35 38) -or (InCirc $x $y 32 45 3)) }

Make-Icon "credits" { param($x,$y)
    (InCirc $x $y 23 25 11) -or (InCirc $x $y 41 25 11) -or (($y -ge 25) -and ($y -le 52) -and ([math]::Abs($x-32) -le (52-$y)*0.74)) }
