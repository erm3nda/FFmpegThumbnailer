# Instalador portable (sin Setup.exe): compila si hace falta y registra el
# proveedor de miniaturas. Se eleva solo (UAC) si no va como administrador.
#   .\install.ps1                          -> solo .mp4
#   .\install.ps1 -Extensions mp4,mkv,mov  -> varias extensiones
param(
  [string[]]$Extensions = @('mp4','mov','mkv','m4v','webm','avi','wmv','mpg','mpeg','3gp','ts','m2ts'),
  [switch]$NoBuild
)
$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Elevando (UAC)..."
    $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Extensions', ($Extensions -join ','))
    if ($NoBuild) { $args += '-NoBuild' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $args -Wait
    exit
}

$extArgs = @{ Extensions = $Extensions }
if (-not $NoBuild -and (Test-Path (Join-Path $PSScriptRoot 'src\FFmpegThumbnailProvider.cs'))) {
    & (Join-Path $PSScriptRoot 'build.ps1')
}
& (Join-Path $PSScriptRoot 'register-admin.ps1') -DllPath (Join-Path $PSScriptRoot 'bin\FFmpegThumbnailer.dll') @extArgs

Write-Host ""
Write-Host "FFmpegThumbnailer instalado para: $($Extensions -join ', ')"
Write-Host "Si Explorer no regenera alguna miniatura antigua, una copia nueva"
Write-Host "del archivo (nombre distinto) fuerza la regeneracion."

