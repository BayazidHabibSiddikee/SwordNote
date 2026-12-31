"""Private Kaggle benchmark of MathNote OCR on held-out InkML stroke input."""

from __future__ import annotations

import csv
import json
import random
import signal
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path, PureWindowsPath

SEED = 20261231
TEST_LIMIT = 100
INFERENCE_TIMEOUT_SECONDS = 20
INK_NS = "{http://www.w3.org/2003/InkML}"


def locate_dataset() -> tuple[Path, Path]:
    root = Path("/kaggle/input/datasets")
    print("Dataset mounts:", [str(p) for p in root.iterdir()], flush=True)
    for csv_path in root.rglob("synthetic.csv"):
        ink_root = csv_path.parent / "synthetic" / "synthetic"
        if ink_root.is_dir():
            return csv_path, ink_root
    raise FileNotFoundError("Expected synthetic.csv and synthetic/synthetic/*.inkml")


def parse_inkml(path: Path) -> tuple[list[list[tuple[float, float]]], str]:
    root = ET.parse(path).getroot()
    label = ""
    for annotation in root.findall(f"{INK_NS}annotation"):
        if annotation.attrib.get("type") == "normalizedLabel":
            label = (annotation.text or "").strip()
            break
    strokes = []
    for trace in root.findall(f"{INK_NS}trace"):
        points = []
        for sample in (trace.text or "").split(","):
            fields = sample.strip().split()
            if len(fields) >= 2:
                try:
                    points.append((float(fields[0]), float(fields[1])))
                except ValueError:
                    continue
        if len(points) >= 2:
            strokes.append(points)
    if not label or not strokes:
        raise ValueError(f"Missing normalized label or strokes in {path.name}")
    return strokes, label


def edit_distance(reference: str, candidate: str) -> int:
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (left != right)))
        previous = current
    return previous[-1]


def _raise_timeout(_signum, _frame):
    raise TimeoutError("MathNote inference exceeded the per-expression time limit")


def main():
    # The run only evaluates published weights. Install happens in Kaggle, never here.
    subprocess.check_call([sys.executable, "-m", "pip", "install", "--quiet", "mathnote-ocr==0.2.1"])
    from mathnote_ocr import MathOCR

    csv_path, ink_root = locate_dataset()
    ids = []
    with csv_path.open(newline="", encoding="utf-8") as stream:
        for row in csv.DictReader(stream):
            windows_path = PureWindowsPath(row["png"])
            ids.append(windows_path.stem)
    rng = random.Random(SEED)
    rng.shuffle(ids)
    if len(ids) < TEST_LIMIT:
        raise ValueError(f"Only {len(ids)} records available")
    selected = ids[:TEST_LIMIT]

    model = MathOCR()
    exact = 0
    distance = 0
    reference_chars = 0
    inference_seconds = 0.0
    failures = []
    invalid = 0
    for index, sample_id in enumerate(selected, 1):
        try:
            strokes, reference = parse_inkml(ink_root / f"{sample_id}.inkml")
            print(f"starting {index}/{len(selected)} id={sample_id} strokes={len(strokes)} points={sum(map(len, strokes))}", flush=True)
            started = time.perf_counter()
            signal.signal(signal.SIGALRM, _raise_timeout)
            signal.alarm(INFERENCE_TIMEOUT_SECONDS)
            try:
                prediction = model.detect(strokes).latex
            finally:
                signal.alarm(0)
            inference_seconds += time.perf_counter() - started
            normalized_prediction = "".join(prediction.split())
            normalized_reference = "".join(reference.split())
            exact += normalized_prediction == normalized_reference
            distance += edit_distance(normalized_reference, normalized_prediction)
            reference_chars += len(normalized_reference)
            if normalized_prediction != normalized_reference and len(failures) < 20:
                failures.append({"reference": reference, "prediction": prediction})
        except Exception as error:
            invalid += 1
            if len(failures) < 20:
                failures.append({"sample_id": sample_id, "error": type(error).__name__})
        if index % 50 == 0:
            print(f"evaluated {index}/{len(selected)}", flush=True)

    evaluated = TEST_LIMIT - invalid
    metrics = {
        "stage": 202,
        "candidate": "mathnote-ocr 0.2.1 bundled CPU stroke recognizer",
        "dataset": "MathWriting synthetic InkML mirror (lowelltan/mathwriting-synthetic-and-train-data)",
        "dataset_license": "Kaggle metadata: unknown; private evaluation only",
        "source_split": "synthetic; random sample, no writer identities",
        "seed": SEED,
        "available_records": len(ids),
        "requested_test_records": TEST_LIMIT,
        "per_expression_timeout_seconds": INFERENCE_TIMEOUT_SECONDS,
        "evaluated_records": evaluated,
        "invalid_records": invalid,
        "exact_match": exact / max(1, evaluated),
        "character_error_rate": distance / max(1, reference_chars),
        "mean_inference_seconds": inference_seconds / max(1, evaluated),
        "device": "Kaggle CPU",
        "failures_sample": failures,
        "limitations": [
            "synthetic trace data only; this does not measure real student handwriting",
            "random holdout from a generated corpus; repeated templates may cross the split",
            "candidate package is Apache-2.0, but bundled-weight training-data provenance needs review",
            "Kaggle dataset metadata reports an unknown license; results and inputs remain private",
            "Python reference runtime; no Flutter or target-platform integration was attempted",
        ],
    }
    out = Path("/kaggle/working")
    out.mkdir(parents=True, exist_ok=True)
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps(metrics, indent=2), flush=True)


if __name__ == "__main__":
    main()
