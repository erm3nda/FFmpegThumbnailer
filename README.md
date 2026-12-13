# FFmpegThumbnailer

Proveedor de miniaturas para el Explorador de Windows (`.mp4`) que usa
`ffmpeg.exe` como subproceso y captura un fotograma JPEG por stdout.

**Verificado en esta mÃ¡quina:** los 54 vÃ­deos de `Videos\Driving` enseÃ±an
miniatura, incluidos los 15 HEVC que antes salÃ­an como icono de VLC.

Camino que funciona (tras dos intentos muertos):
1. `IInitializeWithStream` vuelca el stream **sÃ­ncronamente** a un temporal en
   `C:\Users\Public\Documents\FFmpegThumbnailer\` (etiqueta de integridad baja;
   el host de miniaturas corre en low-integrity y no puede escribir en %TEMP%).
2. `GetThumbnail` lanza FFmpeg con ese archivo como entrada (nada de bombear
   por stdin desde otro hilo: eso deadlockea dentro del surrogate) y lee el
   JPEG de stdout (`image2pipe`), ~120 ms por miniatura a 512 px.
3. Para recompilar hay que matar el `dllhost.exe` surrogate que tiene la DLL
   cargada (Handle de Sysinternals: `handle -p dllhost FFmpegThumbnailer.dll`).

Motivo: Windows no trae decodificador HEVC en esta mÃ¡quina, asÃ­ que los
`.mp4` HEVC no enseÃ±an miniatura. FFmpeg sÃ­ los decodifica (medido: ~100-150 ms
por miniatura a 256 px, y Explorer cachea el resultado en `thumbcache`).

## Piezas

- `src\Interfaces.cs` â€” `IThumbnailProvider` {e357fccd-...},
  `IInitializeWithStream` {b824b49d-...}, `IInitializeWithFile` {b7d14566-...}
  (GUIDs verificados contra los IDL de Wine / cabeceras de Windows).
- `src\FFmpegThumbnailProvider.cs` â€” CLSID {BA7D6D24-8022-406D-847C-141FC47427BD}.
  Implementa stream y archivo; la imagen sale por `image2pipe` (mjpeg) y se
  devuelve como `HBITMAP` 32bpp (`WTSAT_RGB`).
- `src\TestProvider.cs` â€” prueba directa sin Explorer (+ modo `--com` por CLSID).
- `test\probes\com_probe.vbs` â€” activaciÃ³n COM desde proceso nativo (VBScript):
  los tests dentro de procesos .NET/Python dan falsos `CLASSNOTREG`.

## Uso

```powershell
.\build.ps1          # compila bin\FFmpegThumbnailer.dll y bin\TestProvider.exe
.\register.ps1       # registro por usuario (HKCU) - puede no bastar
.\register-admin.ps1 # registro HKLM (UAC) - el que usa Explorer
```

Log del proveedor (multi-ruta, el host de miniaturas corre con integridad baja):
`C:\Users\Public\Documents\FFmpegThumbnailer.log`, `<carpeta dll>\logs\provider.log`, `%TEMP%\FFmpegThumbnailer\provider.log`.

## Deshacer

```powershell
.\unregister.ps1        # quita el override HKCU
.\unregister-admin.ps1  # elevado: restaura el handler de Microsoft en HKLM y desregistra
```

El handler original de Microsoft (`{9DBD2C50-62AD-11D0-B806-00C04FD706EC}`)
queda guardado en `backup-handler-original.txt` antes de tocar HKLM.

HUD: si Explorer no regenera, las miniaturas fallidas pueden estar cacheadas;
una copia nueva del archivo (nombre distinto) o limpiar `thumbcache_*.db`
fuerzan regeneraciÃ³n.



