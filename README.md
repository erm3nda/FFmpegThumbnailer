# FFmpegThumbnailer

Proveedor de miniaturas para el Explorador de Windows (`.mp4`) que usa
`ffmpeg.exe` como subproceso externo y captura un fotograma JPEG por stdout.

> **Nota de origen:** esto lo ha hecho una IA — Muse Ember 1.1 Free, vía
> OpenCode — en apenas media hora, a petición de un humano que no estaba
> dispuesto a pagar los ~2 € de la extensión HEVC de la Microsoft Store.
> El humano puso la idea y las ganas de pelearse con el registro de Windows;
> el código lo escribió la IA. Y funciona.

**Verificado en esta máquina:** los 54 vídeos de `Videos\Driving` enseñan
miniatura, incluidos los 15 HEVC que antes salían como icono de VLC.

Camino que funciona (tras dos intentos muertos):
1. `IInitializeWithStream` vuelca el stream **síncronamente** a un temporal en
   `C:\Users\Public\Documents\FFmpegThumbnailer\` (etiqueta de integridad baja;
   el host de miniaturas corre en low-integrity y no puede escribir en %TEMP%).
2. `GetThumbnail` lanza FFmpeg con ese archivo como entrada (nada de bombear
   por stdin desde otro hilo: eso deadlockea dentro del surrogate) y lee el
   JPEG de stdout (`image2pipe`), ~120 ms por miniatura a 512 px.
3. Para recompilar hay que matar el `dllhost.exe` surrogate que tiene la DLL
   cargada (Handle de Sysinternals: `handle -p dllhost FFmpegThumbnailer.dll`).

Motivo: Windows no trae decodificador HEVC en esta máquina, así que los
`.mp4` HEVC no enseñan miniatura. FFmpeg sí los decodifica (medido: ~100-150 ms
por miniatura a 256 px, y Explorer cachea el resultado en `thumbcache`).

## Requisitos

- Windows 10/11 (x64) y .NET Framework 4.x (incluido en Windows).
- **`ffmpeg.exe` instalado** (este proyecto **no** incluye el binario de
  FFmpeg: solo lo invoca). Se busca en este orden: variable
  `FFMPEG_THUMBNAILER_FFMPEG`, `C:\Windows\System32\ffmpeg.exe`, y el `PATH`.

## Piezas

- `src\Interfaces.cs` — `IThumbnailProvider` {e357fccd-...},
  `IInitializeWithStream` {b824b49d-...}, `IInitializeWithFile` {b7d14566-...}
  (GUIDs verificados contra los IDL de Wine / cabeceras de Windows).
- `src\FFmpegThumbnailProvider.cs` — CLSID {BA7D6D24-8022-406D-847C-141FC47427BD}.
  Implementa stream y archivo; la imagen sale por `image2pipe` (mjpeg) y se
  devuelve como `HBITMAP` 32bpp (`WTSAT_RGB`).
- `src\TestProvider.cs` — prueba directa sin Explorer (+ modo `--com` por CLSID).
- `test\probes\` — sondas de diagnóstico, como ejemplo para quien quiera
  trastear: `com_probe.vbs` es la que funciona (activación COM desde proceso
  nativo); las de Python (`com_probe.py`, `com_probe2.py`) y `sysnative_probe.ps1`
  quedan como registro de callejones sin salida — desde procesos .NET/Python
  la activación COM devuelve falsos `CLASSNOTREG` incluso con clases del
  sistema, y `Sysnative` no resuelve desde PowerShell de 32 bits.

## Muestras de prueba

En `test\probes\samples\` van dos copias de las mismas muestras (HEVC
recortados a 5 s, ~0,4 MB cada uno; entre los cuatro, ~1,6 MB):

- `no-thumbnail\` — carpeta que **nunca se ha abierto** en Explorer: nadie ha
  invocado al generador de miniaturas para estos ficheros.
- `thumbnail\` — las mismas copias, pero la carpeta sí se abrió y el
  proveedor generó las miniaturas.

Ojo al matiz: la miniatura no va dentro del fichero (queda en la caché
`thumbcache` de Windows de quien abre la carpeta), así que en otro ordenador
ambas carpetas parten sin miniatura… hasta que abres `thumbnail\` con el
proveedor instalado y salta la generación. Sin el proveedor, verás iconos
genéricos en ambas, que es justo el problema original.

Para rehacer las muestras con un vídeo tuyo, en tu ordenador:

```powershell
.\test\probes\generar-muestras.ps1 -SourceVideo C:\ruta\a\tu-video.mp4
```

## Instalación

Lo primero que busca cualquiera: **hay instalador**.

- Descarga `FFmpegThumbnailerSetup.exe` desde
  [Releases](releases/latest/download/FFmpegThumbnailerSetup.exe) (este enlace
  es relativo: funcionará en cuanto el repositorio `FFmpegThumbnailer` esté
  publicado en GitHub y exista la primera Release) o compílalo tú con
  `.\build-installer.ps1`.
- Ejecútalo (pedirá permisos de administrador) y listo: los `.mp4` —incluido
  HEVC— ya enseñarán miniatura en Explorer.
- Requisito: tener `ffmpeg.exe` instalado (no se incluye; ver Requisitos).

> **Al desinstalar se restaura el handler que hubiera antes**, el que hubiera
> en ese equipo: al instalar se guarda una copia del handler previo de esa
> máquina (`backup-handler-original.txt` en la carpeta de instalación) y el
> desinstalador lo repone tal cual. Si no hubiera backup, se restaura el
> handler de Microsoft por defecto.

## Compilando

Para compilar desde código e instalar a mano:

```powershell
.\build.ps1          # compila bin\FFmpegThumbnailer.dll y bin\TestProvider.exe
.\register.ps1       # registro por usuario (HKCU) - puede no bastar
.\register-admin.ps1 # registro HKLM (UAC) - el que usa Explorer
```

O con el instalador portable por script: `.\install.ps1` (se eleva solo).

Log del proveedor (multi-ruta, el host de miniaturas corre con integridad baja):
`C:\Users\Public\Documents\FFmpegThumbnailer.log`, `<carpeta dll>\logs\provider.log`, `%TEMP%\FFmpegThumbnailer\provider.log`.

## Deshacer

```powershell
.\unregister.ps1        # quita el override HKCU
.\unregister-admin.ps1  # elevado: restaura el handler de Microsoft en HKLM y desregistra
```

El handler que había antes de instalar queda guardado en
`backup-handler-original.txt` (en la carpeta de instalación) antes de tocar
HKLM, y el desinstalador lo restaura tal cual estaba en esa máquina.

Nota: si Explorer no regenera, las miniaturas fallidas pueden estar cacheadas;
una copia nueva del archivo (nombre distinto) o limpiar `thumbcache_*.db`
fuerzan regeneración.

## Licencia

MIT — ver `LICENSE`. Sin binarios de terceros incluidos: FFmpeg se invoca
como programa externo instalado por el usuario, así que no se arrastran sus
licencias.
