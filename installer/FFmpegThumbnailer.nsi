; FFmpegThumbnailer - instalador NSIS (todo nativo, sin PowerShell hijo)
; Compilar con: ..\build-installer.ps1
Unicode true
SetCompressor /SOLID lzma
RequestExecutionLevel admin

!include "MUI2.nsh"
!include "LogicLib.nsh"
; (sin StrFunc: el reemplazo de barras se hace con un bucle nativo mas abajo)

Var codeBase

Name "FFmpegThumbnailer"
OutFile "..\dist\FFmpegThumbnailerSetup.exe"
InstallDir "$PROGRAMFILES64\FFmpegThumbnailer"
InstallDirRegKey HKLM "Software\FFmpegThumbnailer" "InstallDir"

VIProductVersion "1.0.0.0"
VIAddVersionKey "ProductName" "FFmpegThumbnailer"
VIAddVersionKey "FileDescription" "Proveedor de miniaturas .mp4 para Explorer via FFmpeg"
VIAddVersionKey "CompanyName" "FFmpegThumbnailer (proyecto local)"
VIAddVersionKey "FileVersion" "1.0.0.0"
VIAddVersionKey "LegalCopyright" "Proyecto local"

!define CLSID "{BA7D6D24-8022-406D-847C-141FC47427BD}"
!define MSHANDLER "{9DBD2C50-62AD-11D0-B806-00C04FD706EC}"
!define THUMBKEY "Software\Classes\.mp4\ShellEx\{e357fccd-a995-4576-b01f-234630154e96}"

!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Spanish"

Section "FFmpegThumbnailer (requerido)" SecMain
  SetRegView 64
  ; El surrogate de miniaturas (dllhost) puede tener la DLL cargada: soltarla
  ; para poder sobrescribirla. Los dllhost se recrean solos al momento.
  DetailPrint "Liberando DLL en uso (surrogate de miniaturas)..."
  ExecWait '"$SYSDIR\taskkill.exe" /F /IM dllhost.exe'
  Sleep 300
  SetOutPath "$INSTDIR"
  File "..\bin\FFmpegThumbnailer.dll"
  File "..\README.md"
  WriteRegStr HKLM "Software\FFmpegThumbnailer" "InstallDir" "$INSTDIR"

  ; 1) Backup del handler original de .mp4 (solo si aun es el de Microsoft)
  ReadRegStr $R0 HKLM "${THUMBKEY}" ""
  ${If} $R0 != ""
  ${AndIf} $R0 != "${CLSID}"
    FileOpen $R1 "$INSTDIR\backup-handler-original.txt" w
    FileWrite $R1 "$R0"
    FileClose $R1
    DetailPrint "Handler original guardado: $R0"
  ${EndIf}

  ; 2) Registro COM del proveedor en HKLM (vista 64 bits), estilo RegAsm /codebase.
  ;    Se escribe a mano: no dependemos de lanzar RegAsm desde un proceso WOW64.
  ; CodeBase file:///... con barras '/', construido char a char
  StrCpy $codeBase "$INSTDIR\FFmpegThumbnailer.dll"
  StrLen $R3 "$codeBase"
  StrCpy $R4 ""
  ${ForEach} $R5 0 $R3 + 1
    StrCpy $R6 "$codeBase" 1 $R5
    ${If} $R6 == "\"
      StrCpy $R6 "/"
    ${EndIf}
    StrCpy $R4 "$R4$R6"
  ${Next}
  StrCpy $codeBase "file:///$R4"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}" "" "FFmpegThumbnailer.FFmpegThumbnailProvider"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "" "mscoree.dll"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "ThreadingModel" "Both"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "Class" "FFmpegThumbnailer.FFmpegThumbnailProvider"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "Assembly" "FFmpegThumbnailer, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "RuntimeVersion" "v4.0.30319"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32" "CodeBase" "$codeBase"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32\0.0.0.0" "Class" "FFmpegThumbnailer.FFmpegThumbnailProvider"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32\0.0.0.0" "Assembly" "FFmpegThumbnailer, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32\0.0.0.0" "RuntimeVersion" "v4.0.30319"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\InprocServer32\0.0.0.0" "CodeBase" "$codeBase"
  WriteRegStr HKLM "Software\Classes\CLSID\${CLSID}\ProgId" "" "FFmpegThumbnailer.FFmpegThumbnailProvider"
  WriteRegStr HKLM "Software\Classes\FFmpegThumbnailer.FFmpegThumbnailProvider" "" "FFmpegThumbnailer.FFmpegThumbnailProvider"
  WriteRegStr HKLM "Software\Classes\FFmpegThumbnailer.FFmpegThumbnailProvider\CLSID" "" "${CLSID}"

  ; 3) Handler de miniaturas para .mp4 -> nuestro CLSID
  WriteRegStr HKLM "${THUMBKEY}" "" "${CLSID}"

  ; 4) Carpeta temporal publica low-integrity + log (el host de miniaturas corre low-IL)
  CreateDirectory "C:\Users\Public\Documents\FFmpegThumbnailer"
  nsExec::ExecToLog '"$SYSDIR\icacls.exe" "C:\Users\Public\Documents\FFmpegThumbnailer" /grant Everyone:M'
  nsExec::ExecToLog '"$SYSDIR\icacls.exe" "C:\Users\Public\Documents\FFmpegThumbnailer" /setintegritylevel (OI)(CI)L'
  FileOpen $R1 "C:\Users\Public\Documents\FFmpegThumbnailer.log" a
  FileClose $R1
  nsExec::ExecToLog '"$SYSDIR\icacls.exe" "C:\Users\Public\Documents\FFmpegThumbnailer.log" /grant Everyone:M'
  nsExec::ExecToLog '"$SYSDIR\icacls.exe" "C:\Users\Public\Documents\FFmpegThumbnailer.log" /setintegritylevel (OI)(CI)L'

  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateDirectory "$SMPROGRAMS\FFmpegThumbnailer"
  CreateShortcut "$SMPROGRAMS\FFmpegThumbnailer\Desinstalar FFmpegThumbnailer.lnk" "$INSTDIR\uninstall.exe"

  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "DisplayName" "FFmpegThumbnailer"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "DisplayVersion" "1.0.0"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "Publisher" "FFmpegThumbnailer (proyecto local)"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer" "NoRepair" 1
  DetailPrint "Instalado. Los .mp4 (incluido HEVC) ya deberian mostrar miniatura en Explorer."
SectionEnd

Section "Uninstall"
  SetRegView 64
  DetailPrint "Restaurando el handler original de Microsoft para .mp4..."

  ; Handler original: el del backup del instalador, o el de Microsoft por defecto
  StrCpy $R0 "${MSHANDLER}"
  ${If} ${FileExists} "$INSTDIR\backup-handler-original.txt"
    FileOpen $R1 "$INSTDIR\backup-handler-original.txt" r
    FileRead $R1 $R2
    FileClose $R1
    StrLen $R1 "$R2"
    ${If} $R1 > 40
      StrCpy $R2 "$R2" 40
    ${EndIf}
    ${If} $R2 != ""
      StrCpy $R0 "$R2"
    ${EndIf}
  ${EndIf}
  WriteRegStr HKLM "${THUMBKEY}" "" "$R0"
  DetailPrint "Handler restaurado: $R0"

  DeleteRegKey HKLM "Software\Classes\CLSID\${CLSID}"
  DeleteRegKey HKLM "Software\Classes\FFmpegThumbnailer.FFmpegThumbnailProvider"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FFmpegThumbnailer"
  DeleteRegKey HKLM "Software\FFmpegThumbnailer"
  Delete "$SMPROGRAMS\FFmpegThumbnailer\Desinstalar FFmpegThumbnailer.lnk"
  RMDir "$SMPROGRAMS\FFmpegThumbnailer"

  ; Soltar la DLL del surrogate antes de borrarla (si no, queda huerfana)
  ExecWait '"$SYSDIR\taskkill.exe" /F /IM dllhost.exe'
  Sleep 300
  Delete "$INSTDIR\FFmpegThumbnailer.dll"
  RMDir /r "C:\Users\Public\Documents\FFmpegThumbnailer"
  RMDir /r "$INSTDIR"
  DetailPrint "Desinstalado. Explorer vuelve a usar su handler original para .mp4."
SectionEnd

