# Registro como administrador (HKLM), igual que cualquier instalador de shell extensions.
# - Guarda el handler original de HKLM\.mp4 en backup-handler-original.txt (solo si aun es el de Microsoft)
# - RegAsm /codebase (registra el CLSID en HKLM)
# - HKLM\SOFTWARE\Classes\.mp4\ShellEx\{e357fccd-...} -> nuestro CLSID
param(
  [string]$DllPath,
  [string[]]$Extensions = @('mp4','mov','mkv','m4v','webm','avi','wmv','mpg','mpeg','3gp','ts','m2ts')
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$log  = Join-Path $root 'logs\admin-register.log'
New-Item -ItemType Directory -Force (Join-Path $root 'logs') | Out-Null
function L($m) { $m | Tee-Object -FilePath $log -Append }

L "inicio $(Get-Date -Format o) usuario=$env:USERNAME"
$clsid    = '{BA7D6D24-8022-406D-847C-141FC47427BD}'
$thumbIid = '{e357fccd-a995-4576-b01f-234630154e96}'

foreach ($ext in $Extensions) {
    $key = "HKLM:\SOFTWARE\Classes\.$ext\ShellEx\$thumbIid"
    New-Item -Path $key -Force | Out-Null
    $orig = (Get-ItemProperty $key -ErrorAction SilentlyContinue).'(default)'
    L "handler HKLM actual .$ext : $orig"
    # Backup = el handler que haya AHORA en esta maquina (lo que sea, de quien sea),
    # salvo que ya seamos nosotros (reinstalacion): en ese caso se conserva el backup existente.
    if ($orig -and $orig -ne $clsid) {
        $orig | Set-Content (Join-Path $root "backup-handler-original.$ext.txt") -Encoding UTF8
        if ($ext -eq 'mp4') { $orig | Set-Content (Join-Path $root 'backup-handler-original.txt') -Encoding UTF8 }
        L "backup guardado .$ext : $orig"
    }
}

$dll = if ($DllPath) { $DllPath } else { Join-Path $root 'bin\FFmpegThumbnailer.dll' }
if (-not (Test-Path $dll)) { L "ERROR no existe la DLL: $dll"; exit 1 }
$ErrorActionPreference = 'Continue'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe' $dll /codebase
$rc = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
L "RegAsm exit=$rc"
if ($rc -ne 0) { L "ERROR RegAsm exit=$rc"; exit 1 }

foreach ($ext in $Extensions) {
    $key = "HKLM:\SOFTWARE\Classes\.$ext\ShellEx\$thumbIid"
    Set-ItemProperty -Path $key -Name '(default)' -Value $clsid
    L "ShellEx .$ext (HKLM) -> $clsid"
}

# Import manual del .reg de RegAsm en HKLM (el CLSID de RegAsm /codebase no quedo en HKLM en esta maquina)
$tmpReg = Join-Path $root 'logs\regasm-export.reg'
& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe' $dll "/regfile:$tmpReg" /codebase | Out-Null
$reg = Get-Content $tmpReg -Raw
$reg = $reg -replace '\[HKEY_CLASSES_ROOT\\', '[HKEY_LOCAL_MACHINE\SOFTWARE\Classes\'
$hklmReg = Join-Path $root 'logs\registro-hklm.reg'
Set-Content $hklmReg $reg -Encoding Unicode
& regedit.exe /s $hklmReg
L "reg import HKLM exit=$LASTEXITCODE"
L "CLSID existe en HKLM: $(Test-Path 'HKLM:\SOFTWARE\Classes\CLSID\{BA7D6D24-8022-406D-847C-141FC47427BD}')"

# Carpeta temporal publica con etiqueta baja (el host de miniaturas corre low-integrity)
$pubDir = 'C:\Users\Public\Documents\FFmpegThumbnailer'
New-Item -ItemType Directory -Force $pubDir | Out-Null
& icacls.exe $pubDir /grant 'Everyone:M' | Out-Null
& icacls.exe $pubDir /setintegritylevel '(OI)(CI)L' | Out-Null
$pubLog = 'C:\Users\Public\Documents\FFmpegThumbnailer.log'
if (-not (Test-Path $pubLog)) { New-Item $pubLog -ItemType File | Out-Null }
& icacls.exe $pubLog /grant 'Everyone:M' | Out-Null
& icacls.exe $pubLog /setintegritylevel '(OI)(CI)L' | Out-Null
L "Public temp preparada: $pubDir"
L "OK $(Get-Date -Format o)"




