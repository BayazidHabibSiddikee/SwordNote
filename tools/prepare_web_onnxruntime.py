#!/usr/bin/env python3
"""Prepare the pinned ONNX Runtime Web files used by SwordNote's PWA."""

from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
from pathlib import Path
import sys
import tarfile
from urllib.request import Request, urlopen


VERSION = "1.30.0"
TARBALL_URL = (
    "https://registry.npmjs.org/onnxruntime-web/-/"
    "onnxruntime-web-1.30.0.tgz"
)
EXPECTED_SHA512_SRI = (
    "q0y+JrrtukXSzsBWEMccVfqX25LRmosXHF+CaRJmg8pZClzcV7svNc4rKY3jL02Vb7QmRMDs1SigqR4CXAfKYQ=="
)
PACKAGE_FILES = {
    "ort.min.js": "package/dist/ort.min.js",
    "ort-wasm-simd-threaded.mjs": "package/dist/ort-wasm-simd-threaded.mjs",
    "ort-wasm-simd-threaded.wasm": "package/dist/ort-wasm-simd-threaded.wasm",
    "ort-wasm-simd-threaded.jsep.mjs": "package/dist/ort-wasm-simd-threaded.jsep.mjs",
    "ort-wasm-simd-threaded.jsep.wasm": "package/dist/ort-wasm-simd-threaded.jsep.wasm",
}


def download_package() -> bytes:
    request = Request(
        TARBALL_URL,
        headers={"User-Agent": "SwordNote-PWA-vendor/1"},
    )
    with urlopen(request, timeout=120) as response:
        archive = response.read()
    actual_sri = base64.b64encode(hashlib.sha512(archive).digest()).decode()
    if actual_sri != EXPECTED_SHA512_SRI:
        raise ValueError("ONNX Runtime Web package integrity check failed")
    return archive


def read_package_files(archive: bytes) -> dict[str, bytes]:
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as bundle:
        version_member = bundle.extractfile("package/package.json")
        if version_member is None:
            raise ValueError("Package is missing package/package.json")
        package = json.load(version_member)
        if package.get("name") != "onnxruntime-web" or package.get("version") != VERSION:
            raise ValueError("Unexpected ONNX Runtime Web package identity")
        files: dict[str, bytes] = {}
        for output_name, member_name in PACKAGE_FILES.items():
            member = bundle.extractfile(member_name)
            if member is None:
                raise ValueError(f"Package is missing {member_name}")
            files[output_name] = member.read()
            if not files[output_name]:
                raise ValueError(f"Package file is empty: {member_name}")
        return files


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="verify the existing ignored vendor files without changing them",
    )
    args = parser.parse_args()

    root = Path(__file__).resolve().parents[1]
    destination = root / "web" / "vendor" / "onnxruntime-web"
    files = read_package_files(download_package())

    if args.check:
        mismatched = [
            name
            for name, content in files.items()
            if not (destination / name).is_file()
            or (destination / name).read_bytes() != content
        ]
        if mismatched:
            print("Missing or mismatched vendor files: " + ", ".join(mismatched))
            return 1
        print(f"Verified ONNX Runtime Web {VERSION} vendor files and package integrity.")
        return 0

    destination.mkdir(parents=True, exist_ok=True)
    for name, content in files.items():
        temporary = destination / f".{name}.tmp"
        temporary.write_bytes(content)
        temporary.replace(destination / name)
    print(f"Prepared ONNX Runtime Web {VERSION} in {destination.relative_to(root)}.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"Could not prepare ONNX Runtime Web: {error}", file=sys.stderr)
        raise SystemExit(1) from error
