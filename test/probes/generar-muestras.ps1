# Genera las muestras de ejemplo (con y sin miniatura) en test\probes\samples\.
# Recorta dos fragmentos de 5 s de un video fuente y los re-codifica en HEVC
# 640x360 (CRF 32) para que ocupen poco (~0,4 MB cada uno). Las copias van a
# samples\no-thumbnail\ (NO abrir nunca en Explorer) y samples\thumbnail\
# (abrir para que se genere la miniatura).
#
# Uso:
#   .\generar-muestras.ps1 -SourceVideo C:\ruta\a\tu-video.mp4
param(
    [Parameter(Mandatory = $true)][string]$SourceVideo,
    [string]$Ffmpeg = 'ffmpeg'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $SourceVideo)) { throw "No existe el video fuente: $SourceVideo" }

$base = Join-Path $PSScriptRoot 'samples'
$tmp  = Join-Path $base 'tmp'
New-Item -ItemType Directory -Force "$base\no-thumbnail", "$base\thumbnail", $tmp | Out-Null

function Trim-Hevc($src, $seconds, $out) {
    & $Ffmpeg -y -v error -ss $seconds -t 5 -i $src `
        -vf 'scale=640:-2' -c:v libx265 -crf 32 -preset faster -tag:v hvc1 `
        -c:a aac -b:a 64k -movflags +faststart $out
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg fallo al generar $out" }
}

Write-Host "Generando fragmentos desde: $SourceVideo"
Trim-Hevc $SourceVideo 2  (Join-Path $tmp 'muestra-1.mp4')
Trim-Hevc $SourceVideo 20 (Join-Path $tmp 'muestra-2.mp4')

foreach ($folder in 'no-thumbnail', 'thumbnail') {
    Copy-Item (Join-Path $tmp 'muestra-1.mp4') (Join-Path $base "$folder\muestra-1.mp4") -Force
    Copy-Item (Join-Path $tmp 'muestra-2.mp4') (Join-Path $base "$folder\muestra-2.mp4") -Force
}
Remove-Item $tmp -Recurse -Force

Write-Host ""
Write-Host "Muestras generadas en: $base"
Write-Host "OJO: no abras samples\no-thumbnail\ en Explorer (es el ejemplo 'sin invocar')."
Write-Host "Abre samples\thumbnail\ para generar sus miniaturas."
