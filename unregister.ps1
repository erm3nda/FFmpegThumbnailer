# Deshace register.ps1: borra las claves HKCU creadas.
# Al quitar el override de HKCU, .mp4 vuelve solo al handler de HKCR (shell32).
$ErrorActionPreference = 'Continue'
$clsid    = '{ba7d6d24-8022-406d-847c-141fc47427bd}'
$thumbIid = '{e357fccd-a995-4576-b01f-234630154e96}'
Remove-Item "HKCU:\Software\Classes\.mp4\ShellEx\$thumbIid" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item "HKCU:\Software\Classes\CLSID\$clsid" -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Desregistrado. .mp4 vuelve al handler original de HKCR:"
reg query "HKCR\.mp4\ShellEx\$thumbIid" /ve
