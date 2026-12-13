import ctypes, uuid
ole32 = ctypes.windll.ole32
class GUID(ctypes.Structure):
    _fields_ = [("d1", ctypes.c_uint32), ("d2", ctypes.c_uint16), ("d3", ctypes.c_uint16),
                ("d4", ctypes.c_ubyte * 8)]
def g(s):
    return GUID.from_buffer_copy(uuid.UUID(s).bytes_le)
ole32.CoInitializeEx(None, 2)
for name, clsid in [
    ("LocalThumbnailCache", "50EF4544-AC9F-4A8E-B21B-8A26180DB13F"),
    ("PhotoThumbnailProvider", "C7657C4A-9F68-40FA-A4DF-96BC08EB3551"),
    ("FFmpegThumbnailer (nuestro)", "ba7d6d24-8022-406d-847c-141fc47427bd"),
]:
    c = g(clsid); i = g("00000000-0000-0000-C000-000000000046"); pv = ctypes.c_void_p()
    hr = ole32.CoCreateInstance(ctypes.byref(c), None, 4, ctypes.byref(i), ctypes.byref(pv))
    print(f"{name}: hr=0x{hr & 0xFFFFFFFF:08X} pv={pv.value}")
    if pv.value:
        ole32.CoReleaseServerProcess()
