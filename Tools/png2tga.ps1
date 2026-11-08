# =============================================================================
# JugoUI - PNG -> TGA Konverter
# Wandelt von ChatGPT gelieferte PNGs (RGBA, transparent) in 32-bit
# unkomprimierte TGAs um, die WoW lesen kann. Spiegelt die Ordnerstruktur.
#
# NUTZUNG (in PowerShell, im JugoUI-Ordner):
#   .\Tools\png2tga.ps1 -Source ".\ChatGPT_PNG" -Dest ".\Textures"
#
#   -Source     Ordner mit den PNGs (Unterordner wie in Textures/ spiegeln:
#               z.B. ChatGPT_PNG\Icons\Flat\pve.png)
#   -Dest       Zielordner (Standard: .\Textures  -> ueberschreibt die alten TGAs)
#   -ForceWhite Faerbt RGB aller Bilder auf reines Weiss (Alpha bleibt) -
#               nutzen fuer die [TINT]-Assets (Balken/Glows/Raender/Schatten*),
#               damit das Addon sie sauber einfaerben kann.
#               (*Schatten brauchen Schwarz -> die NICHT mit -ForceWhite laufen.)
#   -WhatIf     Nur anzeigen, nichts schreiben.
#
# BEISPIELE:
#   # Bunte WoW-Icons (Farbe behalten):
#   .\Tools\png2tga.ps1 -Source ".\ChatGPT_PNG\Icons" -Dest ".\Textures\Icons"
#   # Tint-Primitive auf Weiss ziehen:
#   .\Tools\png2tga.ps1 -Source ".\ChatGPT_PNG\Bars" -Dest ".\Textures" -ForceWhite
# =============================================================================

param(
    [string]$Source = ".\ChatGPT_PNG",
    [string]$Dest   = ".\Textures",
    [switch]$ForceWhite,
    [switch]$WhatIf
)

Add-Type -AssemblyName System.Drawing

function Test-Pow2([int]$n) {
    return ($n -gt 0) -and (($n -band ($n - 1)) -eq 0)
}

function Convert-OnePng {
    param([string]$InPath, [string]$OutPath, [bool]$White)

    $bmp = [System.Drawing.Bitmap]::FromFile($InPath)
    try {
        $w = $bmp.Width; $h = $bmp.Height

        # Direkt vom Original lesen (LockBits konvertiert verlustfrei nach
        # 32bpp ARGB; Speicher-Layout = BGRA, top-down). Kein DrawImage ->
        # keine Gamma-/Interpolations-Abweichung.
        $rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
        $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $stride = $data.Stride
        $bytes = New-Object byte[] ($stride * $h)
        [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
        $bmp.UnlockBits($data)

        # TGA-Header (18 Byte): unkomprimiert True-Color, 32bpp, top-left Origin
        $hdr = New-Object byte[] 18
        $hdr[2]  = 2                       # image type 2 = uncompressed truecolor
        $hdr[12] = $w -band 0xFF
        $hdr[13] = ($w -shr 8) -band 0xFF
        $hdr[14] = $h -band 0xFF
        $hdr[15] = ($h -shr 8) -band 0xFF
        $hdr[16] = 32                      # bits per pixel
        $hdr[17] = 0x28                    # top-left origin + 8 alpha bits

        $out = New-Object byte[] (18 + $w * $h * 4)
        [Array]::Copy($hdr, 0, $out, 0, 18)

        # Scanlines kopieren (LockBits ist BGRA top-down -> passt direkt zu TGA)
        $dst = 18
        for ($y = 0; $y -lt $h; $y++) {
            $row = $y * $stride
            for ($x = 0; $x -lt $w; $x++) {
                $i = $row + $x * 4
                $b = $bytes[$i]; $gr = $bytes[$i+1]; $r = $bytes[$i+2]; $a = $bytes[$i+3]
                if ($White) { $b = 255; $gr = 255; $r = 255 }
                $out[$dst]   = $b
                $out[$dst+1] = $gr
                $out[$dst+2] = $r
                $out[$dst+3] = $a
                $dst += 4
            }
        }

        if (-not $WhatIf) {
            $dir = Split-Path $OutPath -Parent
            if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
            [System.IO.File]::WriteAllBytes($OutPath, $out)
        }

        $warn = ""
        if (-not (Test-Pow2 $w) -or -not (Test-Pow2 $h)) { $warn = "  <-- WARNUNG: keine Zweierpotenz ($w x $h)" }
        return @{ ok = $true; w = $w; h = $h; warn = $warn }
    }
    catch {
        $bmp.Dispose()
        return @{ ok = $false; err = $_.Exception.Message }
    }
    finally {
        if ($bmp) { $bmp.Dispose() }
    }
}

# ---- Lauf ----
$Source = (Resolve-Path $Source -ErrorAction SilentlyContinue)
if (-not $Source) { Write-Host "Quelle nicht gefunden." -ForegroundColor Red; return }
$pngs = Get-ChildItem -Path $Source -Recurse -Filter *.png
if ($pngs.Count -eq 0) { Write-Host "Keine PNGs in '$Source'." -ForegroundColor Yellow; return }

$srcRoot = (Get-Item $Source).FullName.TrimEnd('\')
$ok = 0; $fail = 0; $warns = 0
Write-Host ("Konvertiere {0} PNG(s)  (ForceWhite={1}, WhatIf={2})" -f $pngs.Count, [bool]$ForceWhite, [bool]$WhatIf) -ForegroundColor Cyan

foreach ($p in $pngs) {
    $rel = $p.FullName.Substring($srcRoot.Length).TrimStart('\')
    $rel = [System.IO.Path]::ChangeExtension($rel, ".tga")
    $outPath = Join-Path $Dest $rel
    $res = Convert-OnePng -InPath $p.FullName -OutPath $outPath -White:$ForceWhite
    if ($res.ok) {
        $ok++
        if ($res.warn) { $warns++ }
        Write-Host ("  OK  {0}  ({1}x{2}){3}" -f $rel, $res.w, $res.h, $res.warn) -ForegroundColor ($(if ($res.warn) { "Yellow" } else { "Green" }))
    } else {
        $fail++
        Write-Host ("  FEHLER  {0}  -> {1}" -f $rel, $res.err) -ForegroundColor Red
    }
}

Write-Host ("`nFertig: {0} ok, {1} Warnung(en), {2} Fehler." -f $ok, $warns, $fail) -ForegroundColor Cyan
if (-not $WhatIf) { Write-Host "TGAs liegen in: $Dest" -ForegroundColor Cyan }
