using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using FFmpegThumbnailer;

// Test directo (sin Explorer): instancia el proveedor, pide una miniatura
// de 256 px para el archivo indicado y verifica el HBITMAP devuelto.
class TestProvider
{
    [StructLayout(LayoutKind.Sequential)]
    struct BITMAP { public int bmType, bmWidth, bmHeight, bmWidthBytes; public ushort bmPlanes, bmBitsPixel; public IntPtr bmBits; }

    [DllImport("gdi32.dll")] static extern int GetObject(IntPtr h, int c, out BITMAP bm);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);

    static int Main(string[] args)
    {
        if (args.Length < 1) { Console.WriteLine("uso: TestProvider.exe [--com] <video>"); return 2; }
        string file = args[0];
        FFmpegThumbnailProvider p;
        if (args[0] == "--com")
        {
            file = args[1];
            Type t = Type.GetTypeFromCLSID(new Guid("ba7d6d24-8022-406d-847c-141fc47427bd"));
            object o = Activator.CreateInstance(t);
            p = (FFmpegThumbnailProvider)o;
            Console.WriteLine("Creado por COM CLSID: " + o.GetType().Assembly.Location);
        }
        else p = new FFmpegThumbnailProvider();
        int hr = ((IInitializeWithFile)p).Initialize(file, 0);
        Console.WriteLine("Initialize(hr=0x{0:X8})", hr);
        Stopwatch sw = Stopwatch.StartNew();
        IntPtr hbm; uint alpha;
        hr = p.GetThumbnail(256, out hbm, out alpha);
        sw.Stop();
        Console.WriteLine("GetThumbnail(hr=0x{0:X8}, alpha={1}, {2} ms)", hr, alpha, sw.ElapsedMilliseconds);
        if (hr != 0 || hbm == IntPtr.Zero) { Console.WriteLine("RESULTADO: FALLO"); return 1; }
        BITMAP bm;
        GetObject(hbm, Marshal.SizeOf(typeof(BITMAP)), out bm);
        Console.WriteLine("Bitmap: {0}x{1}, {2} bpp", bm.bmWidth, bm.bmHeight, bm.bmBitsPixel);
        DeleteObject(hbm);
        Console.WriteLine(File.Exists(file) ? "RESULTADO: OK" : "RESULTADO: OK (bitmap valido)");
        return 0;
    }
}
