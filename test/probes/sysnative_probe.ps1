Write-Host ("hijo 32-bit: arch=" + $env:PROCESSOR_ARCHITECTURE + " 64bit=" + [Environment]::Is64BitProcess)
& 'C:\Windows\Sysnative\powershell.exe' -NoProfile -Command "Write-Host ('sysnative: arch=' + `$env:PROCESSOR_ARCHITECTURE + ' 64bit=' + [Environment]::Is64BitProcess)"
Write-Host ("exit sysnative: " + $LASTEXITCODE)
