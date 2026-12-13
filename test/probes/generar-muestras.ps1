# Genera la muestra de ejemplo en test\probes\samples\muestra.mp4:
# un fragmento de 8 s re-codificado en HEVC 720p (CRF 26), ~4 MB.
#
# Uso:
#   .\generar-muestras.ps1 -SourceVideo C:\ruta\a\tu-video.mp4
param(
    [Parameter(Mandatory = $true)][string]$SourceVideo,
    [string]$Ffmpeg = 'ffmpeg'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $SourceVideo)) { throw "No existe el video fuente: $SourceVideo" }

$outDir = Join-Path $PSScriptRoot 'samples'
New-Item -ItemType Directory -Force $outDir | Out-Null
$out = Join-Path $outDir 'muestra.mp4'

& $Ffmpeg -y -v error -ss 5 -t 8 -i $SourceVideo `
    -vf 'scale=1280:-2' -c:v libx265 -crf 26 -preset medium -tag:v hvc1 `
    -c:a aac -b:a 96k -movflags +faststart $out
if ($LASTEXITCODE -ne 0) { throw "ffmpeg fallo al generar $out" }

Write-Host "Muestra generada: $out ($([math]::Round((Get-Item $out).Length/1MB,2)) MB)"
