import ctypes, uuid, sys
ole32 = ctypes.windll.ole32
class GUID(ctypes.Structure):
    _fields_ = [("d1", ctypes.c_uint32), ("d2", ctypes.c_uint16), ("d3", ctypes.c_uint16),
                ("d4", ctypes.c_ubyte * 8)]
def to_guid(s):
    u = uuid.UUID(s)
    return GUID.from_buffer_copy(u.bytes_le)
clsid = to_guid("ba7d6d24-8022-406d-847c-141fc47427bd")
iid_unknown = to_guid("00000000-0000-0000-C000-000000000046")
ole32.CoInitializeEx(None, 2)  # COINIT_APARTMENTTHREADED
pv = ctypes.c_void_p()
hr = ole32.CoCreateInstance(ctypes.byref(clsid), None, 4, ctypes.byref(iid_unknown), ctypes.byref(pv))
print(f"CoCreateInstance(INPROC) hr=0x{hr & 0xFFFFFFFF:08X} pv={pv.value}")
if pv.value:
    ole32.CoReleaseServerProcess()
    print("ACTIVACION OK")
else:
    print("ACTIVACION FALLO")
sys.exit(0 if pv.value else 1)
