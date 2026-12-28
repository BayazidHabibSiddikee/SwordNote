"""Offline research-only evaluation of original SwordNote raster fixtures.

Run the host Dart raster test with SWORDNOTE_EXPORT_SCAN_CROPS set to a
temporary folder. Supply verified local copies of Pleias OCR and Tesseract
fast weights; no downloads, user-reading data, or solver access here.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import types
import unicodedata


def normalize(text):
    return re.sub(r"\s+", "", unicodedata.normalize("NFC", text))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--crops", type=Path, required=True)
    parser.add_argument("--pleias", type=Path, required=True,
                        help="Local already-verified pinned Pleias source and ONNX bundle")
    parser.add_argument("--tessdata", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    # Load only the inspected OCR engine from the supplied local path, not
    # optional unrelated model modules. Do not invoke remote code loaders.
    pkg = types.ModuleType("pleias_ocr")
    pkg.__path__ = [str((args.pleias / "pleias_ocr").resolve())]
    sys.modules["pleias_ocr"] = pkg
    from pleias_ocr.engine import PleiasOCR

    engine = PleiasOCR(args.pleias / "onnx", threads=1, device="cpu")
    rows = []
    for name, expected in [("linear", "Solve 2x+3=x+7"),
                           ("second", "Solve x+1=9"), ("blank", "")]:
        path = args.crops / (name + ".png")
        row = {"crop": name, "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
               "expected": expected}
        start = time.monotonic()
        text = engine.predict_file(path, include_furniture=True,
                                   handwriting=False)["markdown"].strip()
        row["pleias"] = {"text": text, "exact": normalize(text) == normalize(expected),
                         "seconds": round(time.monotonic() - start, 3)}
        start = time.monotonic()
        text = subprocess.run(
            ["tesseract", str(path), "stdout", "--tessdata-dir", str(args.tessdata),
             "-l", "eng+ben", "--psm", "6"],
            check=True, capture_output=True, text=True, timeout=30,
            env={**os.environ, "OMP_THREAD_LIMIT": "1"},
        ).stdout.strip()
        row["tesseract"] = {"text": text, "exact": normalize(text) == normalize(expected),
                            "seconds": round(time.monotonic() - start, 3)}
        rows.append(row)
    args.output.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
