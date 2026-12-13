# Compila la DLL y empaqueta dist\FFmpegThumbnailerSetup.exe con NSIS.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

& (Join-Path $root 'build.ps1')
if ($LASTEXITCODE -ne 0) { throw "build.ps1 fallo" }

$makensis = 'C:\Program Files (x86)\NSIS\makensis.exe'
if (-not (Test-Path $makensis)) { throw "No se encuentra NSIS: $makensis" }

New-Item -ItemType Directory -Force (Join-Path $root 'dist') | Out-Null
Push-Location (Join-Path $root 'installer')
try {
    & $makensis 'FFmpegThumbnailer.nsi'
    if ($LASTEXITCODE -ne 0) { throw "makensis fallo: $LASTEXITCODE" }
} finally { Pop-Location }

$setup = Join-Path $root 'dist\FFmpegThumbnailerSetup.exe'
Write-Host "OK: $setup ($([math]::Round((Get-Item $setup).Length/1KB)) KB)"
