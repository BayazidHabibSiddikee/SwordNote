import pathlib
import struct
import sys
import tempfile
import unittest
import zipfile
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tools"))
from verify_android_apk import audit, arm64_shared_object, dex_classes

def elf(machine):
    data=bytearray(64)
    data[:6]=b"\x7fELF\x02\x01"
    struct.pack_into("<HH", data, 16, 3, machine)
    return data

def dex_one_class(descriptor):
    data=bytearray(260)
    data[:8]=b"dex\n035\0"
    struct.pack_into("<II", data, 56, 1, 112)
    struct.pack_into("<II", data, 64, 1, 116)
    struct.pack_into("<II", data, 96, 1, 120)
    struct.pack_into("<I", data, 112, 152)
    raw=descriptor.encode("ascii")
    data[152:154+len(raw)]=bytes([len(raw)])+raw+b"\0"
    return data

class AndroidApkGateTest(unittest.TestCase):
    def test_reject_missing_jni_and_plugin_classes_like_failed_build(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=pathlib.Path(tmp)/"broken.apk"
            with zipfile.ZipFile(path,"w") as z:
                for name in ("libflutter.so","libpdfium.so","libpdfrx_pdfium_gate.so"):
                    z.writestr("lib/arm64-v8a/"+name,elf(183))
                z.writestr("assets/flutter_assets/.env","")
            errors=audit(path)
            self.assertIn("missing required native library: libdartjni.so",errors)
            self.assertIn("unexpected bundled .env asset",errors)
            self.assertTrue(any("SharedPreferencesPlugin" in e for e in errors))

    def test_arm64_header_requires_machine_and_shared_object(self):
        self.assertTrue(arm64_shared_object(elf(183)))
        self.assertFalse(arm64_shared_object(elf(62)))
        self.assertFalse(arm64_shared_object(b"not ELF"))

    def test_dex_checks_definition_table_not_arbitrary_string(self):
        descriptor="Lcom/github/dart_lang/jni/JniPlugin;"
        data=dex_one_class(descriptor)
        self.assertEqual(dex_classes(data),{descriptor})
        struct.pack_into("<I",data,96,0)
        self.assertEqual(dex_classes(data),set())
        with self.assertRaises(ValueError):
            dex_classes(b"bad")
