"""Benchmark a public formula OCR model against SwordNote's fixed RealMath test.

This is a private Kaggle evaluation only. It trains no weights and does not
promote the model into the app.
"""

from __future__ import annotations

import json
import random
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

try:
    import onnxruntime as ort
except ImportError:
    subprocess.check_call([sys.executable, "-m", "pip", "install", "--quiet", "onnxruntime"])
    import onnxruntime as ort

SEED = 1702026
MODEL_BASE = "https://huggingface.co/aloudreader/texlet/resolve/main/onnx/int8"


class TexletONNX:
    """Small direct ONNX runner; mirrors the published encoder/decoder graph."""

    def __init__(self, directory: Path):
        directory.mkdir(parents=True, exist_ok=True)
        for name in ("encoder.onnx", "decoder.onnx", "onnx_meta.json", "preprocess.json", "tokenizer_meta.json"):
            path = directory / name
            if not path.exists():
                urllib.request.urlretrieve(f"{MODEL_BASE}/{name}", path)
        meta = json.loads((directory / "onnx_meta.json").read_text(encoding="utf-8"))
        prep = json.loads((directory / "preprocess.json").read_text(encoding="utf-8"))
        self.tokens = json.loads((directory / "tokenizer_meta.json").read_text(encoding="utf-8"))["vocab"]
        options = ort.SessionOptions()
        options.intra_op_num_threads = 4
        options.inter_op_num_threads = 1
        self.encoder = ort.InferenceSession(str(directory / "encoder.onnx"), options,
                                            providers=["CPUExecutionProvider"])
        self.decoder = ort.InferenceSession(str(directory / "decoder.onnx"), options,
                                            providers=["CPUExecutionProvider"])
        self.bos = int(meta["bos"])
        self.eos = int(meta["eos"])
        self.max_steps = min(int(meta["max_new_tokens"]), 256)
        self.mean = float(prep["image_mean"])
        self.std = float(prep["image_std"])

    def preprocess(self, path: Path) -> np.ndarray:
        image = Image.open(path).convert("RGB")
        gray = np.asarray(image.convert("L"), dtype=np.uint8)
        # Match the published UniMERNet margin crop (threshold after contrast stretch).
        low, high = int(gray.min()), int(gray.max())
        if high > low:
            stretched = ((gray.astype(np.float32) - low) / (high - low) * 255.0)
            ys, xs = np.where(stretched < 200)
            if len(xs):
                image = image.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1,
                                    int(ys.max()) + 1))
        scale = 384 / max(image.width, image.height)
        resized = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
        image = image.resize(resized, Image.Resampling.BILINEAR)
        dw, dh = 384 - image.width, 384 - image.height
        canvas = ImageOps.expand(image, (dw // 2, dh // 2, dw - dw // 2, dh - dh // 2))
        arr = np.asarray(canvas.convert("L"), dtype=np.float32) / 255.0
        return ((arr - self.mean) / self.std)[None, None, :, :].astype(np.float32)

    def predict_tokens(self, path: Path) -> list[str]:
        pixels = self.preprocess(path)
        cross = self.encoder.run(None, {"pixel_values": pixels})
        feed_cross = {name: value for name, value in zip(
            ("cross_k_0", "cross_v_0", "cross_k_1", "cross_v_1"), cross)}
        cache_len = 0
        cache = {name: np.zeros((1, 16, cache_len, 24), dtype=np.float32)
                 for name in ("past_k_0", "past_v_0", "past_k_1", "past_v_1")}
        current = self.bos
        output = []
        for _ in range(self.max_steps):
            decoder_feed = {"input_ids": np.asarray([[current]], dtype=np.int64), **cache,
                            **feed_cross}
            results = self.decoder.run(None, decoder_feed)
            next_id = int(np.argmax(results[0][0]))
            if next_id == self.eos:
                break
            output.append(self.tokens[next_id])
            cache = {f"past_{kind}_{layer}": results[1 + layer * 2 + offset]
                     for layer in range(2) for offset, kind in enumerate(("k", "v"))}
            current = next_id
        return output


def locate_data() -> tuple[Path, Path]:
    root = Path("/kaggle/input")
    print("Input mounts:", [str(p) for p in root.iterdir()], flush=True)
    for labels in root.rglob("labels.txt"):
        images = labels.parent / "images"
        if images.is_dir():
            return labels, images
    raise FileNotFoundError("RealMath labels.txt and images/ not found under /kaggle/input")


def read_pairs(labels: Path, images_dir: Path):
    rows = []
    with labels.open(encoding="utf-8") as stream:
        for line_no, line in enumerate(stream, 1):
            filename, sep, target = line.rstrip("\r\n").partition("\t")
            if not sep or not target:
                raise ValueError(f"Malformed row {line_no} in {labels}")
            image = images_dir / Path(filename).name
            if not image.is_file():
                raise FileNotFoundError(image)
            rows.append((image, target.split()))
    if len(rows) != 10265:
        raise ValueError(f"Expected the audited 10,265 RealMath pairs; found {len(rows)}")
    return rows


def edit_distance(reference: list[str], candidate: list[str]) -> int:
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (left != right)))
        previous = current
    return previous[-1]


def main():
    labels, images_dir = locate_data()
    pairs = read_pairs(labels, images_dir)
    random.Random(SEED).shuffle(pairs)
    test = pairs[-1026:]

    start = time.perf_counter()
    recognizer = TexletONNX(Path("/kaggle/working/texlet"))
    load_seconds = time.perf_counter() - start
    exact = 0
    distance_sum = 0
    reference_tokens = 0
    total_seconds = 0.0
    failures = []

    for index, (image, reference) in enumerate(test, 1):
        sample_start = time.perf_counter()
        candidate = recognizer.predict_tokens(image)
        total_seconds += time.perf_counter() - sample_start
        exact += candidate == reference
        distance_sum += edit_distance(reference, candidate)
        reference_tokens += len(reference)
        if candidate != reference and len(failures) < 20:
            failures.append({"reference": " ".join(reference), "prediction": " ".join(candidate)})
        if index % 100 == 0:
            print(f"evaluated {index}/{len(test)}", flush=True)

    metrics = {
        "stage": 201,
        "candidate": "aloudreader/texlet (published ONNX int8 CPU graph)",
        "dataset": "RealMath - Transcription Subset",
        "dataset_license": "CC BY 4.0; attribution required",
        "split_seed": SEED,
        "split": "same seeded random expression split as SwordNote Stage 170/197/199",
        "dataset_pairs": len(pairs),
        "test_pairs": len(test),
        "writer_disjoint": False,
        "exact_match": exact / len(test),
        "token_error_rate": distance_sum / max(1, reference_tokens),
        "mean_inference_seconds": total_seconds / len(test),
        "model_load_seconds": load_seconds,
        "device": "cpu",
        "failures_sample": failures,
        "baseline_stage197_exact_match": 0.5087719298245614,
        "baseline_stage197_token_error_rate": 0.31606495772379545,
        "limitations": [
            "random expression split; RealMath has no writer IDs",
            "image-to-formula benchmark, not live canvas stroke accuracy",
            "candidate has AGPL-3.0-only code and weights; this run does not authorize app integration",
            "candidate training includes HME100K whose original data terms remain unresolved for SwordNote",
        ],
    }
    out = Path("/kaggle/working")
    out.mkdir(parents=True, exist_ok=True)
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps(metrics, indent=2), flush=True)


if __name__ == "__main__":
    main()
