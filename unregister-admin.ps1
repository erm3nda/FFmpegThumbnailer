# Deshace register-admin.ps1 (HKLM): restaura el handler original de Microsoft
# para .mp4 y elimina el CLSID/ProgId de FFmpegThumbnailer de HKLM.
# Ejecutar elevado (lo lanza desinstalar.ps1 o RunAs manual).
$ErrorActionPreference = 'Continue'
$root = $PSScriptRoot
$log  = Join-Path $root 'admin-unregister.log'
function L($m) { $m | Tee-Object -FilePath $log -Append }

$clsid    = '{BA7D6D24-8022-406D-847C-141FC47427BD}'
$thumbIid = '{e357fccd-a995-4576-b01f-234630154e96}'
$orig = '{9DBD2C50-62AD-11D0-B806-00C04FD706EC}'
$bk = Join-Path $root 'backup-handler-original.txt'
if (Test-Path $bk) { $v = (Get-Content $bk -Raw).Trim(); if ($v -like '{9DBD2C50*') { $orig = $v } }

$key = "HKLM:\SOFTWARE\Classes\.mp4\ShellEx\$thumbIid"
Set-ItemProperty -Path $key -Name '(default)' -Value $orig
L "ShellEx .mp4 (HKLM) restaurado a $orig"

& 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe' (Join-Path $root 'FFmpegThumbnailer.dll') /unregister
L "RegAsm /unregister exit=$LASTEXITCODE"
Remove-Item "HKLM:\SOFTWARE\Classes\CLSID\$clsid" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "HKLM:\SOFTWARE\Classes\FFmpegThumbnailer.FFmpegThumbnailProvider" -Recurse -Force -ErrorAction SilentlyContinue
L "OK $(Get-Date -Format o)"
