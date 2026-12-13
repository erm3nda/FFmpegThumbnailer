# Registra el proveedor SOLO para el usuario actual (HKCU), sin admin.
# 1) Genera el .reg con RegAsm (misma salida que una instalacion real)
# 2) Lo reescribe a HKCU\Software\Classes y lo importa
# 3) HKCU\Software\Classes\.mp4\ShellEx\<IID_IThumbnailProvider> -> nuestro CLSID
# El handler original de HKCR (shell32) queda intacto; se guarda en backup-handler-original.txt.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$dll  = Join-Path $root 'bin\FFmpegThumbnailer.dll'
if (-not (Test-Path $dll)) { & (Join-Path $root 'build.ps1'); if (-not (Test-Path $dll)) { throw "No se genero la DLL" } }

$clsid    = '{BA7D6D24-8022-406D-847C-141FC47427BD}'
$thumbIid = '{e357fccd-a995-4576-b01f-234630154e96}'

# Backup del handler original: leer HKLM directamente (HKCR ya mezcla nuestro HKCU)
$origPath = 'HKLM:\SOFTWARE\Classes\.mp4\ShellEx\' + $thumbIid
$orig = (Get-ItemProperty $origPath -ErrorAction SilentlyContinue).'(default)'
$bkFile = Join-Path $root 'backup-handler-original.txt'
if ($orig -and $orig -ne $clsid) { $orig | Set-Content $bkFile -Encoding UTF8 }
elseif (-not (Test-Path $bkFile)) { '{9DBD2C50-62AD-11D0-B806-00C04FD706EC}' | Set-Content $bkFile -Encoding UTF8 }
Write-Host "Handler original (HKCR, intacto): $orig"

# .reg exacto de RegAsm -> HKCU
New-Item -ItemType Directory -Force (Join-Path $root 'logs') | Out-Null
$regasm = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe'
$tmpReg = Join-Path $root 'logs\regasm-export.reg'
& $regasm $dll "/regfile:$tmpReg" /codebase | Out-Null
if ($LASTEXITCODE -ne 0) { throw "RegAsm /regfile fallo: $LASTEXITCODE" }
$reg = Get-Content $tmpReg -Raw
$reg = $reg -replace '\[HKEY_CLASSES_ROOT\\', '[HKEY_CURRENT_USER\Software\Classes\'
$hkcuReg = Join-Path $root 'logs\registro-hkcu.reg'
Set-Content $hkcuReg $reg -Encoding Unicode
& regedit.exe /s $hkcuReg
if ($LASTEXITCODE -ne 0) { throw "reg import fallo: $LASTEXITCODE" }

# ShellEx de .mp4 -> nuestro CLSID (override por usuario)
$shellEx = "HKCU:\Software\Classes\.mp4\ShellEx\$thumbIid"
New-Item -Path $shellEx -Force | Out-Null
Set-ItemProperty -Path $shellEx -Name '(default)' -Value $clsid

Write-Host "Registrado para .mp4 (HKCU): $clsid"
Write-Host "Para deshacer: .\unregister.ps1"



