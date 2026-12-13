using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;

namespace FFmpegThumbnailer
{
    // CLSID propio de este proveedor.
    [ComVisible(true)]
    [Guid("ba7d6d24-8022-406d-847c-141fc47427bd")]
    [ClassInterface(ClassInterfaceType.None)]
    [ProgId("FFmpegThumbnailer.FFmpegThumbnailProvider")]
    public class FFmpegThumbnailProvider : IThumbnailProvider, IInitializeWithStream, IInitializeWithFile
    {
        private string _filePath;   // inicializacion por archivo
        private string _tempVideo;  // inicializacion por stream: copia temporal en carpeta publica
        private bool _partial;      // temporal = cabeza+cola dispersa (stream grande)

        // Stream grande: solo la primera cabeza (con el mdat recortado a lo
        // presente) y el moov sacado de la cola. Nunca se copia entero.
        private const long PartialLimit = 96L * 1024 * 1024;
        private const long HeadTailBytes = 16L * 1024 * 1024;

        private const int S_OK = 0;
        private const int E_FAIL = unchecked((int)0x80004005);
        private const int E_INVALIDARG = unchecked((int)0x80070057);
        private const uint WTSAT_RGB = 1;

        private static void Log(string msg)
        {
            string line = DateTime.Now.ToString("HH:mm:ss.fff") + " " + msg + "\r\n";
            string[] candidates = new string[] {
                @"C:\Users\Public\Documents\FFmpegThumbnailer.log",
                Path.Combine(Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location ?? ""), "logs", "provider.log"),
                Path.Combine(Path.GetTempPath(), "FFmpegThumbnailer", "provider.log")
            };
            foreach (string p in candidates)
            {
                try
                {
                    string d = Path.GetDirectoryName(p);
                    if (!string.IsNullOrEmpty(d)) Directory.CreateDirectory(d);
                    lock (typeof(FFmpegThumbnailProvider)) File.AppendAllText(p, line);
                    return;
                }
                catch { }
            }
        }

        private static string PublicTempDir()
        {
            // C:\Users\Public\Documents\FFmpegThumbnailer con etiqueta de integridad
            // BAJA (preparada por setup): el host de miniaturas corre con integridad
            // baja y no puede escribir en %TEMP% (integridad media).
            string dir = @"C:\Users\Public\Documents\FFmpegThumbnailer";
            Directory.CreateDirectory(dir);
            return dir;
        }

        // ---------- IInitializeWithFile ----------
        public int Initialize(string pszFilePath, uint grfMode)
        {
            Log("InitializeWithFile: " + pszFilePath);
            _filePath = pszFilePath; _tempVideo = null;
            _partial = false;
            return S_OK;
        }

        // ---------- IInitializeWithStream ----------
        public int Initialize(IStream pstream, uint grfMode)
        {
            try
            {
                long total = GetStreamLength(pstream);
                string path = Path.Combine(PublicTempDir(), Guid.NewGuid().ToString("N") + ".mp4");
                _partial = total > PartialLimit;
                Log(_partial
                    ? "InitializeWithStream: stream grande (" + total + " bytes), copia parcial cabeza+cola..."
                    : "InitializeWithStream: volcando a temporal...");
                using (FileStream fs = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    if (_partial)
                    {
                        // Temporal = cabeza (con el tamano del mdat parcheado
                        // a lo presente) + atomo moov extraido de la cola.
                        // Las offsets de las muestras no cambian: apuntan a la
                        // cabeza, que queda en su sitio. Un temporal disperso
                        // de varios GB salia lentisimo al cerrarse (Defender).
                        byte[] head = ReadRange(pstream, 0, HeadTailBytes);
                        int mdatPos; bool mdat64; bool moovInHead;
                        ScanHeadAtoms(head, out mdatPos, out mdat64, out moovInHead);
                        if (!moovInHead && mdatPos >= 0) PatchMdatSize(head, mdatPos, mdat64);
                        fs.Write(head, 0, head.Length);
                        if (!moovInHead)
                        {
                            // El moov de un video larguisimo puede pasar de la
                            // cola inicial: se amplia por pasos (16/64/256 MB),
                            // nunca hasta el archivo entero.
                            long[] tailSizes = new long[] { HeadTailBytes, 64L * 1024 * 1024, 256L * 1024 * 1024 };
                            foreach (long tailSize in tailSizes)
                            {
                                if (tailSize >= total) break;
                                byte[] tail = ReadRange(pstream, total - tailSize, tailSize);
                                int moovStart, moovLen;
                                if (FindMoov(tail, out moovStart, out moovLen))
                                {
                                    fs.Write(tail, moovStart, moovLen);
                                    break;
                                }
                            }
                        }
                    }
                    else
                    {
                        DumpRange(pstream, fs, 0, 0, -1);
                    }
                }
                _tempVideo = path; _filePath = null;
                Log("InitializeWithStream OK (parcial=" + _partial + "): " + total + " bytes -> " + path);
                return S_OK;
            }
            catch (Exception ex)
            {
                Log("InitializeWithStream FALLO: " + ex.GetType().Name + ": " + ex.Message);
                return E_FAIL;
            }
        }

        private static long GetStreamLength(IStream s)
        {
            try
            {
                System.Runtime.InteropServices.ComTypes.STATSTG st;
                s.Stat(out st, 1);
                if (st.cbSize > 0) return st.cbSize;
            }
            catch { }
            try
            {
                IntPtr pp = Marshal.AllocHGlobal(8);
                try
                {
                    s.Seek(0, 2, pp); // STREAM_SEEK_END
                    return Marshal.ReadInt64(pp);
                }
                finally { Marshal.FreeHGlobal(pp); }
            }
            catch { }
            return -1;
        }

        // Copia count bytes (o hasta EOF si count<0) desde srcPos en el stream
        // a destPos en el destino. Devuelve los bytes copiados.
        private static long DumpRange(IStream s, FileStream fs, long srcPos, long destPos, long count)
        {
            s.Seek(srcPos, 0, IntPtr.Zero);
            fs.Seek(destPos, SeekOrigin.Begin);
            IntPtr pRead = Marshal.AllocHGlobal(8);
            long done = 0;
            try
            {
                byte[] buf = new byte[1024 * 1024];
                while (count < 0 || done < count)
                {
                    int want = count < 0 ? buf.Length : (int)Math.Min((long)buf.Length, count - done);
                    Marshal.WriteInt32(pRead, 0, 0);
                    s.Read(buf, want, pRead);
                    int n = Marshal.ReadInt32(pRead);
                    if (n <= 0) break;
                    fs.Write(buf, 0, Math.Min(n, want));
                    done += n;
                    if (n < want) break;
                }
            }
            finally { Marshal.FreeHGlobal(pRead); }
            return done;
        }

        private static byte[] ReadRange(IStream s, long srcPos, long count)
        {
            s.Seek(srcPos, 0, IntPtr.Zero);
            IntPtr pRead = Marshal.AllocHGlobal(8);
            try
            {
                using (MemoryStream ms = new MemoryStream())
                {
                    byte[] buf = new byte[1024 * 1024];
                    long done = 0;
                    while (done < count)
                    {
                        int want = (int)Math.Min((long)buf.Length, count - done);
                        Marshal.WriteInt32(pRead, 0, 0);
                        s.Read(buf, want, pRead);
                        int n = Marshal.ReadInt32(pRead);
                        if (n <= 0) break;
                        ms.Write(buf, 0, Math.Min(n, want));
                        done += n;
                        if (n < want) break;
                    }
                    return ms.ToArray();
                }
            }
            finally { Marshal.FreeHGlobal(pRead); }
        }

        private static long Be32(byte[] b, int p)
        {
            return ((long)b[p] << 24) | ((long)b[p + 1] << 16) | ((long)b[p + 2] << 8) | b[p + 3];
        }

        private static long Be64(byte[] b, int p)
        {
            return (Be32(b, p) << 32) | Be32(b, p + 4);
        }

        private static bool TypeIs(byte[] b, int p, string t)
        {
            return b[p] == t[0] && b[p + 1] == t[1] && b[p + 2] == t[2] && b[p + 3] == t[3];
        }

        // Recorre los atomos de la cabeza hasta mdat o moov (lo primero).
        private static void ScanHeadAtoms(byte[] head, out int mdatPos, out bool mdat64, out bool moovInHead)
        {
            mdatPos = -1; mdat64 = false; moovInHead = false;
            long pos = 0;
            while (pos + 8 <= head.Length)
            {
                long sz32 = Be32(head, (int)pos);
                long sz; int hdr = 8;
                if (sz32 == 1)
                {
                    if (pos + 16 > head.Length) break;
                    sz = Be64(head, (int)pos + 8); hdr = 16;
                }
                else if (sz32 == 0) { break; }
                else sz = sz32;
                if (TypeIs(head, (int)pos + 4, "moov")) { moovInHead = true; break; }
                if (TypeIs(head, (int)pos + 4, "mdat"))
                {
                    mdatPos = (int)pos; mdat64 = (sz32 == 1);
                    break;
                }
                if (sz < hdr) break;
                pos += sz;
            }
        }

        private static void PatchMdatSize(byte[] head, int mdatPos, bool mdat64)
        {
            long newSize = head.Length - mdatPos;
            if (mdat64)
            {
                int p = mdatPos + 8;
                for (int i = 7; i >= 0; i--) { head[p + i] = (byte)(newSize & 0xFF); newSize >>= 8; }
            }
            else
            {
                int p = mdatPos;
                for (int i = 3; i >= 0; i--) { head[p + i] = (byte)(newSize & 0xFF); newSize >>= 8; }
            }
        }

        // Busca el atomo moov en la cola: su tamano debe acabar (casi) en EOF.
        private static bool FindMoov(byte[] tail, out int start, out int len)
        {
            start = -1; len = 0;
            for (int i = tail.Length - 4; i >= 4; i--)
            {
                if (tail[i] != 'm' || tail[i + 1] != 'o' || tail[i + 2] != 'o' || tail[i + 3] != 'v') continue;
                long sz = Be32(tail, i - 4);
                long st = i - 4;
                if (sz >= 8 && st + sz <= tail.Length && tail.Length - (st + sz) < 4 * 1024 * 1024)
                {
                    start = (int)st; len = (int)sz;
                    return true;
                }
            }
            return false;
        }

        // ---------- IThumbnailProvider ----------
        public int GetThumbnail(uint cx, out IntPtr phbmp, out uint pdwAlpha)
        {
            phbmp = IntPtr.Zero;
            pdwAlpha = WTSAT_RGB;
            string src = _filePath != null ? _filePath : _tempVideo;
            Log("GetThumbnail cx=" + cx + " src=" + (src ?? "-"));
            try
            {
                if (string.IsNullOrEmpty(src) || !File.Exists(src)) { Log("  -> E_INVALIDARG"); return E_INVALIDARG; }

                byte[] jpgBytes = null;
                if (!TryExtract(src, cx, out jpgBytes)) { Log("  -> E_FAIL"); return E_FAIL; }
                if (jpgBytes == null || jpgBytes.Length == 0) { Log("  -> sin imagen"); return E_FAIL; }

                using (MemoryStream ms = new MemoryStream(jpgBytes))
                using (Image img = Image.FromStream(ms))
                using (Bitmap bmp = new Bitmap(img))
                {
                    phbmp = bmp.GetHbitmap();
                    Log("  -> S_OK " + bmp.Width + "x" + bmp.Height);
                }
                return S_OK;
            }
            catch (Exception ex)
            {
                Log("  -> FALLO: " + ex.GetType().Name + ": " + ex.Message);
                return E_FAIL;
            }
            finally
            {
                if (_tempVideo != null) { try { File.Delete(_tempVideo); } catch { } _tempVideo = null; }
            }
        }

        private static bool TryExtract(string src, uint cx, out byte[] jpgBytes)
        {
            jpgBytes = null;
            string ffmpeg = FindFfmpeg();
            if (ffmpeg == null) { Log("  -> sin ffmpeg.exe"); return false; }

            int width = cx == 0 ? 256 : (int)Math.Min(cx, 512u);
            if (width < 16) width = 16;

            string args = "-y -v error -i \"" + src + "\" -vf scale=" +
                          width.ToString() + ":-1 -frames:v 1 -f image2pipe -vcodec mjpeg pipe:1";

            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = ffmpeg;
            psi.Arguments = args;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;

            using (Process p = Process.Start(psi))
            {
                Log("  ffmpeg arrancado pid=" + p.Id);
                using (MemoryStream ms = new MemoryStream())
                {
                    p.StandardOutput.BaseStream.CopyTo(ms);
                    jpgBytes = ms.ToArray();
                }
                Log("  stdout leido: " + (jpgBytes == null ? -1 : jpgBytes.Length) + " bytes");
                if (!p.WaitForExit(15000)) { try { p.Kill(); } catch { } Log("  -> timeout ffmpeg"); return false; }
                Log("  ffmpeg exit=" + p.ExitCode);
                if (p.ExitCode != 0) return false;
            }
            return jpgBytes != null && jpgBytes.Length > 0;
        }

        // ---------- auxiliares ----------
        private static string FindFfmpeg()
        {
            string env = Environment.GetEnvironmentVariable("FFMPEG_THUMBNAILER_FFMPEG");
            if (!string.IsNullOrEmpty(env) && File.Exists(env)) return env;
            string sys = Path.Combine(Environment.SystemDirectory, "ffmpeg.exe");
            if (File.Exists(sys)) return sys;
            string path = Environment.GetEnvironmentVariable("PATH");
            if (path != null)
            {
                foreach (string d in path.Split(Path.PathSeparator))
                {
                    if (string.IsNullOrWhiteSpace(d)) continue;
                    string cand = Path.Combine(d.Trim('"'), "ffmpeg.exe");
                    if (File.Exists(cand)) return cand;
                }
            }
            return null;
        }
    }
}
