using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;

// IID_IThumbnailProvider = {e357fccd-a995-4576-b01f-234630154e96}
// (thumbcache.idl; coincide con la clave ShellEx de .mp4 en HKCR)
[ComImport]
[Guid("e357fccd-a995-4576-b01f-234630154e96")]
[InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IThumbnailProvider
{
    [PreserveSig]
    int GetThumbnail(uint cx, out IntPtr phbmp, out uint pdwAlpha);
}

// IID_IInitializeWithStream = {b824b49d-22ac-4161-ac8a-9916e8fa3f7f} (propsys.idl)
// Es la via que usa el ThumbnailExtractionHost (aislado / out-of-proc).
[ComImport]
[Guid("b824b49d-22ac-4161-ac8a-9916e8fa3f7f")]
[InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IInitializeWithStream
{
    [PreserveSig]
    int Initialize(IStream pstream, uint grfMode);
}

// IID_IInitializeWithFile = {b7d14566-0509-4cce-a71f-0a554233bd9b} (propsys.idl)
// Via comoda para pruebas directas y clientes in-proc.
[ComImport]
[Guid("b7d14566-0509-4cce-a71f-0a554233bd9b")]
[InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IInitializeWithFile
{
    [PreserveSig]
    int Initialize([MarshalAs(UnmanagedType.LPWStr)] string pszFilePath, uint grfMode);
}
