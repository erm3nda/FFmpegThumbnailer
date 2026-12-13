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
            return S_OK;
        }

        // ---------- IInitializeWithStream ----------
        public int Initialize(IStream pstream, uint grfMode)
        {
            try
            {
                Log("InitializeWithStream: volcando a temporal...");
                string path = Path.Combine(PublicTempDir(), Guid.NewGuid().ToString("N") + ".mp4");
                try { pstream.Seek(0, 0, IntPtr.Zero); } catch { }
                IntPtr pRead = Marshal.AllocHGlobal(8);
                long total = 0;
                try
                {
                    using (FileStream fs = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        byte[] buf = new byte[81920];
                        while (true)
                        {
                            Marshal.WriteInt32(pRead, 0, 0);
                            pstream.Read(buf, buf.Length, pRead);
                            int n = Marshal.ReadInt32(pRead);
                            if (n <= 0) break;
                            fs.Write(buf, 0, Math.Min(n, buf.Length));
                            total += n;
                            if (n < buf.Length) break;
                        }
                    }
                }
                finally { Marshal.FreeHGlobal(pRead); }
                _tempVideo = path; _filePath = null;
                Log("InitializeWithStream OK: " + total + " bytes -> " + path);
                return S_OK;
            }
            catch (Exception ex)
            {
                Log("InitializeWithStream FALLO: " + ex.GetType().Name + ": " + ex.Message);
                return E_FAIL;
            }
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
                string ffmpeg = FindFfmpeg();
                if (ffmpeg == null) { Log("  -> E_FAIL sin ffmpeg.exe"); return E_FAIL; }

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

                byte[] jpgBytes;
                using (Process p = Process.Start(psi))
                {
                    Log("  ffmpeg arrancado pid=" + p.Id);
                    using (MemoryStream ms = new MemoryStream())
                    {
                        p.StandardOutput.BaseStream.CopyTo(ms);
                        jpgBytes = ms.ToArray();
                    }
                    Log("  stdout leido: " + (jpgBytes == null ? -1 : jpgBytes.Length) + " bytes");
                    if (!p.WaitForExit(15000)) { try { p.Kill(); } catch { } Log("  -> timeout ffmpeg"); return E_FAIL; }
                    Log("  ffmpeg exit=" + p.ExitCode);
                    if (p.ExitCode != 0) return E_FAIL;
                }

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
