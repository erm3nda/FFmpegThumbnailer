# FFmpegThumbnailer

Proveedor de miniaturas para Explorer (`.mp4`) que usa `ffmpeg.exe` como
subproceso externo y captura un fotograma por stdout. Windows sin códec HEVC
no genera miniaturas para esos vídeos; FFmpeg sí los decodifica
(~120 ms por miniatura, y Explorer cachea el resultado). Verificado: los 54
vídeos de una carpeta local enseñan miniatura, incluidos los 15 HEVC que
antes salían como icono de VLC.

> **Nota de origen:** esto lo ha hecho una IA — Muse Ember 1.1 Free, vía
> OpenCode — en apenas media hora, a petición de un humono que no estaba
> dispuesto a pagar los ~2 € de la extensión HEVC de la Microsoft Store.
> El humono puso la idea y las ganas de pelearse con el registro de Windows;
> el código lo escribió la IA. Y funciona.

Notas técnicas (el camino que funciona):
- El stream se vuelca **síncronamente** a un temporal en
  `C:\Users\Public\Documents\FFmpegThumbnailer\` (etiqueta baja: el host de
  miniaturas corre en low-integrity y no puede escribir en %TEMP%). Si supera
  ~96 MB no se copia entero (un 9 GB tardaba ~1 min): solo los primeros 16 MB
  (con el `mdat` recortado a lo presente) y el `moov` extraído de la cola.
- FFmpeg recibe ese archivo, no un pipe por stdin desde otro hilo (eso
  deadlockea en el surrogate); la imagen vuelve por stdout (`image2pipe`, MJPEG).
- Para recompilar, matar antes el `dllhost.exe` que tenga la DLL cargada
  (`handle -p dllhost FFmpegThumbnailer.dll`, Sysinternals).

Probado con 20 clones HEVC 1440p en Explorer: 21 miniaturas en 3,4 s, máx. 1 `ffmpeg.exe` a la vez (pico 273 MB) + 23 MB de `dllhost` = 292,8 MB; en cola, el pico no crece con más ficheros, solo el tiempo.

## Requisitos

Windows 10/11 x64, .NET Framework 4.x (incluido) y **`ffmpeg.exe` instalado**
(no se incluye el binario; se busca en `FFMPEG_THUMBNAILER_FFMPEG`,
System32 y el `PATH`).

## Instalación

Hay instalador: descarga `FFmpegThumbnailerSetup.exe` desde
[Releases](releases/latest/download/FFmpegThumbnailerSetup.exe) (enlace
relativo: apuntará a las Releases de este repositorio en cuanto se publique)
o compílalo con `.\build-installer.ps1`. Ejecútalo (pedirá admin) y listo.

> **Al desinstalar se restaura el handler que hubiera antes**, el que hubiera
> en ese equipo: al instalar se guarda el handler previo de esa máquina y el
> desinstalador lo repone tal cual (si no hubiera backup, el de Microsoft).

## Compilando

```powershell
.\build.ps1          # compila bin\FFmpegThumbnailer.dll y bin\TestProvider.exe
.\register.ps1       # registro por usuario (HKCU) - puede no bastar
.\register-admin.ps1 # registro HKLM (UAC) - el que usa Explorer
.\install.ps1        # instalador portable por script (se eleva solo)
```

Log del proveedor: `C:\Users\Public\Documents\FFmpegThumbnailer.log`
(rutas de reserva junto a la DLL y en %TEMP%).

## Piezas

- `src\Interfaces.cs` — interfaces COM (`IThumbnailProvider`,
  `IInitializeWithStream`, `IInitializeWithFile`; GUIDs de los IDL de Wine).
- `src\FFmpegThumbnailProvider.cs` — el proveedor (CLSID
  {BA7D6D24-8022-406D-847C-141FC47427BD}); devuelve un `HBITMAP` 32bpp.
- `src\TestProvider.cs` — prueba directa sin Explorer.
- `test\probes\` — sondas de diagnóstico como ejemplo para trastear: la
  válida es `com_probe.vbs` (activación COM nativa); las demás son callejones
  sin salida ya explorados (falsos `CLASSNOTREG` desde .NET/Python).

## Muestras de prueba

En `test\probes\samples\` hay un vídeo corto (`muestra.mp4`, HEVC 720p, ~4 MB)
para probar: ábrelo en Explorer con el proveedor instalado y enseña
fotograma; sin proveedor se ve el icono genérico. Para regenerarlo desde un
vídeo tuyo: `.\test\probes\generar-muestras.ps1 -SourceVideo C:\ruta\video.mp4`

## Deshacer

```powershell
.\unregister.ps1        # quita el override HKCU
.\unregister-admin.ps1  # elevado: restaura el handler previo en HKLM y desregistra
```

Si una miniatura vieja no se regenera, su fallo puede estar cacheado:
renombra el archivo o limpia `thumbcache_*.db` para forzar regeneración.

## Licencia

MIT — ver `LICENSE`. Sin binarios de terceros incluidos: FFmpeg se invoca
como programa externo instalado por el usuario.
