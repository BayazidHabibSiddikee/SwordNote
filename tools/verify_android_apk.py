"""Audit an ARM64 SwordNote APK's startup-critical native and Java packaging.

This gate checks the actual ZIP entries, ARM64 ELF headers and JNI dynamic
dependencies, and plugin class definitions in DEX files. It does not certify
physical startup, Android signing, or absence of every possible secret.
"""
import argparse
import hashlib
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import zipfile

from check_client_config import validate

ABI = "arm64-v8a"
REQUIRED_LIBS = {"libflutter.so", "libdartjni.so", "libpdfium.so", "libpdfrx_pdfium_gate.so"}
REQUIRED_CLASSES = {
    "Lcom/github/dart_lang/jni/JniPlugin;",
    "Lio/flutter/plugins/sharedpreferences/SharedPreferencesPlugin;",
    "Lcom/tekartik/sqflite/SqflitePlugin;",
}
# Supported public Android system libraries needed by these startup-critical
# libraries. libc++_shared.so is intentionally not allowed as a system library.
SYSTEM_LIBS = {"libc.so", "libdl.so", "libm.so", "liblog.so", "libandroid.so",
               "libz.so", "libjnigraphics.so", "libEGL.so", "libGLESv2.so",
               "libGLESv3.so", "libvulkan.so", "libOpenSLES.so", "libmediandk.so",
               "libstdc++.so", "libnativewindow.so"}


def arm64_shared_object(header):
    return (len(header) >= 64 and header[:6] == b"\x7fELF\x02\x01"
            and struct.unpack_from("<HH", header, 16) == (3, 183))


def dex_classes(data):
    if len(data) < 112 or not data.startswith(b"dex\n"):
        raise ValueError("malformed DEX header")
    def u32(offset):
        return struct.unpack_from("<I", data, offset)[0]
    string_count, string_off = u32(56), u32(60)
    type_count, type_off = u32(64), u32(68)
    class_count, class_off = u32(96), u32(100)
    for count, off, stride in ((string_count, string_off, 4),
                               (type_count, type_off, 4),
                               (class_count, class_off, 32)):
        if off + count * stride > len(data):
            raise ValueError("malformed DEX table")
    descriptors = set()
    for index in range(class_count):
        type_id = u32(class_off + index * 32)
        if type_id >= type_count:
            raise ValueError("malformed DEX type")
        string_id = u32(type_off + type_id * 4)
        if string_id >= string_count:
            raise ValueError("malformed DEX string")
        pos = u32(string_off + string_id * 4)
        for _ in range(5):
            if pos >= len(data):
                raise ValueError("malformed DEX string offset")
            b = data[pos]
            pos += 1
            if b < 128:
                break
        else:
            raise ValueError("malformed DEX string length")
        end = data.find(b"\0", pos)
        if end < 0:
            raise ValueError("unterminated DEX descriptor")
        # Only the required ASCII class descriptors are relevant.
        descriptors.add(data[pos:end].decode("ascii", errors="replace"))
    return descriptors


def audit(path, *, readelf="readelf"):
    errors = []
    try:
        with zipfile.ZipFile(path) as archive:
            names = archive.namelist()
            if len(names) != len(set(names)):
                errors.append("duplicate APK archive entry")
            libs = {name.split("/")[-1]: name for name in names
                    if name.startswith(f"lib/{ABI}/") and name.endswith(".so")}
            missing = REQUIRED_LIBS - libs.keys()
            for lib in sorted(missing):
                errors.append(f"missing required native library: {lib}")
            if any(name.startswith("lib/") and name.endswith(".so")
                   and not name.startswith(f"lib/{ABI}/") for name in names):
                errors.append("unexpected non-ARM64 native library")
            for lib, name in libs.items():
                with archive.open(name) as binary:
                    if not arm64_shared_object(binary.read(64)):
                        errors.append(f"invalid ARM64 ELF shared object: {lib}")
            classes = set()
            for name in names:
                if re.fullmatch(r"classes(?:\d+)?\.dex", name):
                    classes.update(dex_classes(archive.read(name)))
            for descriptor in sorted(REQUIRED_CLASSES - classes):
                errors.append(f"missing plugin class definition: {descriptor}")
            try:
                config = archive.read("assets/flutter_assets/.env")
                if validate(config):
                    errors.append("embedded client configuration invalid")
                elif any(line.partition("=")[2] for line in config.decode("ascii").splitlines()
                         if line.strip() and not line.strip().startswith("#")):
                    errors.append("embedded client configuration must be blank for test APK")
            except (KeyError, UnicodeError):
                errors.append("embedded client configuration missing/malformed")
            if not missing:
                with tempfile.TemporaryDirectory() as tmp:
                    # Traverse JNI's packaged native dependency closure.
                    pending, checked = ["libdartjni.so"], set()
                    while pending:
                        name = pending.pop()
                        if name in checked:
                            continue
                        checked.add(name)
                        p = Path(tmp) / name
                        p.write_bytes(archive.read(libs[name]))
                        out = subprocess.run([readelf, "-d", str(p)], check=True,
                                             capture_output=True, text=True).stdout
                        for dependency in re.findall(r"\(NEEDED\).*?\[([^\]]+)\]", out):
                            if dependency in libs:
                                pending.append(dependency)
                            elif dependency not in SYSTEM_LIBS:
                                errors.append(f"{name} requires missing {dependency}")
            if archive.testzip() is not None:
                errors.append("APK archive CRC check failed")
    except (OSError, ValueError, struct.error, zipfile.BadZipFile, subprocess.SubprocessError):
        errors.append("APK or required ELF/DEX inspection failed")
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--readelf", default="readelf")
    args = parser.parse_args()
    errors = audit(args.apk, readelf=args.readelf)
    if errors:
        for error in errors:
            print("FAIL:", error)
        return 1
    with args.apk.open("rb") as handle:
        print("SHA256:", hashlib.file_digest(handle, "sha256").hexdigest())
    print("PASS: required Android JNI, plugin classes, ARM64 ELF, config and ZIP gates.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
