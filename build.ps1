# Compila FFmpegThumbnailer.dll (x64, .NET Framework) + TestProvider.exe
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$csc  = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$dll  = Join-Path $root 'bin\FFmpegThumbnailer.dll'
$exe  = Join-Path $root 'bin\TestProvider.exe'
New-Item -ItemType Directory -Force (Join-Path $root 'bin') | Out-Null

& $csc /nologo /target:library /platform:x64 /out:$dll `
  /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
  (Join-Path $root 'src\Interfaces.cs') (Join-Path $root 'src\FFmpegThumbnailProvider.cs')
if ($LASTEXITCODE -ne 0) { throw "csc (dll) fallo: $LASTEXITCODE" }

& $csc /nologo /target:exe /platform:x64 /out:$exe `
  /reference:System.Drawing.dll /reference:$dll `
  (Join-Path $root 'src\TestProvider.cs')
if ($LASTEXITCODE -ne 0) { throw "csc (test) fallo: $LASTEXITCODE" }

Write-Host "OK: $dll"
Write-Host "OK: $exe"




