"""Evaluate the published screen2tex student on Google's held-out MathWriting test split.

Run this CPU benchmark on Kaggle. It downloads the official MathWriting archive and the
revision-pinned CC BY-NC-SA 4.0 ONNX model, then reports exact match and LaTeX-token error.
No training occurs in this kernel.
"""

from __future__ import annotations

import json
import hashlib
import math
import re
import shutil
import tarfile
import time
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageOps

SEED = 2052026
ARCHIVE_URL = "https://storage.googleapis.com/mathwriting_data/mathwriting-2024.tgz"
MODEL_REVISION = "669316ba1d567edcafa84034f6b491aeef4b9f22"
MODEL_ROOT = "https://huggingface.co/wei2hu0/screen2tex-student-104m/resolve/" + MODEL_REVISION
MODEL_FILES = (
    "decoder_mtp.int8.onnx",
    "encoder.int8.onnx",
    "LICENSE",
    "student_onnx.json",
    "vocab.json",
)
MODEL_SHA256 = {
    "decoder_mtp.int8.onnx": "fc5e230ece387f1dda77318e16976d162addfdedb7c985b67a4dbe07b23e501b",
    "encoder.int8.onnx": "171d2c05206d54c70c47294932f1c15b8adfaa053d176f4f2701a43e1805dfe2",
    "LICENSE": "a3b63cd6e7f9e03ed6775719fe1251558f4425a8b99f5515f5e8a9db55e70675",
    "student_onnx.json": "138d67e557027c51d80541426202a3dae586f767a05ccbbff09186286c8c78dc",
    "vocab.json": "73dc7da16695f2f4d959ef5cb7e684946af61af6f3c65613e191144775d77cbe",
}
INK_NS = "{http://www.w3.org/2003/InkML}"
TOKEN_RE = re.compile(r"\\[A-Za-z]+|\\.|[A-Za-z0-9]|[^\s]")


def download(url: str, path: Path) -> None:
    expected_hash = MODEL_SHA256.get(path.name)
    if path.is_file() and path.stat().st_size and (
        expected_hash is None or hashlib.sha256(path.read_bytes()).hexdigest() == expected_hash
    ):
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".download")
    print(json.dumps({"phase": "download", "name": path.name}), flush=True)
    urllib.request.urlretrieve(url, temporary)
    if expected_hash and hashlib.sha256(temporary.read_bytes()).hexdigest() != expected_hash:
        temporary.unlink(missing_ok=True)
        raise ValueError(f"SHA-256 mismatch for pinned model file {path.name}")
    temporary.replace(path)


def extract_official_test(root: Path) -> list[Path]:
    test_dir = root / "mathwriting-test"
    existing = sorted(test_dir.rglob("*.inkml"))
    if existing:
        return existing
    archive = root / "mathwriting-2024.tgz"
    download(ARCHIVE_URL, archive)
    test_dir.mkdir(parents=True, exist_ok=True)
    test_real = test_dir.resolve()
    extracted = []
    print(json.dumps({"phase": "extract_test_split"}), flush=True)
    with tarfile.open(archive, "r:gz") as bundle:
        for member in bundle:
            if not member.isfile() or Path(member.name).suffix != ".inkml":
                continue
            parts = Path(member.name).parts
            split_index = next((i for i, part in enumerate(parts) if part == "test"), None)
            if split_index is None:
                continue
            relative = Path(*parts[split_index + 1 :])
            if not relative.name:
                continue
            destination = (test_dir / relative).resolve()
            if test_real not in destination.parents:
                raise ValueError("Unsafe archive path")
            destination.parent.mkdir(parents=True, exist_ok=True)
            source = bundle.extractfile(member)
            if source is not None:
                destination.write_bytes(source.read())
                extracted.append(destination)
            if len(extracted) % 1000 == 0:
                print(json.dumps({"phase": "extract_test_split", "items": len(extracted)}), flush=True)
    archive.unlink(missing_ok=True)
    if len(extracted) < 7000:
        raise ValueError(f"Official MathWriting test split incomplete: {len(extracted)}")
    return sorted(extracted)


def parse_inkml(path: Path):
    import xml.etree.ElementTree as ET

    root = ET.parse(path).getroot()
    label = ""
    for node in root.findall(f"{INK_NS}annotation"):
        if node.attrib.get("type") == "normalizedLabel":
            label = (node.text or "").strip()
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
                    pass
        if len(points) > 1:
            strokes.append(points)
    if not strokes or not label:
        raise ValueError(f"Missing ink or normalized label: {path.name}")
    return strokes, label


def render_ink(strokes) -> Image.Image:
    points = [point for stroke in strokes for point in stroke]
    low_x, high_x = min(p[0] for p in points), max(p[0] for p in points)
    low_y, high_y = min(p[1] for p in points), max(p[1] for p in points)
    span_x, span_y = max(1.0, high_x - low_x), max(1.0, high_y - low_y)
    scale = min(1000.0 / span_x, 220.0 / span_y)
    width = max(32, math.ceil(span_x * scale) + 20)
    height = max(48, math.ceil(span_y * scale) + 20)
    image = Image.new("L", (width, height), 255)
    draw = ImageDraw.Draw(image)
    for stroke in strokes:
        coords = [(round((x - low_x) * scale) + 10, round((y - low_y) * scale) + 10) for x, y in stroke]
        draw.line(coords, fill=0, width=max(1, round(2.5 * scale)), joint="curve")
        radius = max(1, round(1.25 * scale))
        for x, y in (coords[0], coords[-1]):
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=0)
    return image


def border_median(image: np.ndarray) -> int:
    border = np.concatenate((image[0, :], image[-1, :], image[:, 0], image[:, -1]))
    return int(np.median(border))


def preprocess(image: Image.Image) -> np.ndarray:
    gray = np.asarray(image.convert("L"), dtype=np.uint8)
    height, width = gray.shape
    background = border_median(gray)
    ys, xs = np.nonzero(np.abs(gray.astype(np.int16) - background) > 48)
    # Also recognize broad, faint ink by the model's 4 x 4 block mean rule.
    block_mask = np.zeros(gray.shape, dtype=bool)
    for top in range(0, height, 4):
        for left in range(0, width, 4):
            block = gray[top : top + 4, left : left + 4]
            if np.abs(block.astype(np.int16) - background).sum() > 16 * 16:
                block_mask[top : top + 4, left : left + 4] = True
    by, bx = np.nonzero(block_mask)
    if len(bx):
        xs, ys = np.concatenate((xs, bx)), np.concatenate((ys, by))
    if len(xs):
        left, right = int(xs.min()), int(xs.max()) + 1
        top, bottom = int(ys.min()), int(ys.max()) + 1
        pad = round(0.1 * min(right - left, bottom - top)) + 2
        image = Image.fromarray(gray).crop((max(0, left - pad), max(0, top - pad),
                                             min(width, right + pad), min(height, bottom + pad)))
    else:
        image = Image.fromarray(gray)
    width, height = image.size
    scale = min(math.sqrt(80000 / (width * height)), 3.0)
    if height * scale < 32:
        scale = 32 / height
    if width * scale > 1600:
        scale = 1600 / width
    target_width, target_height = max(1, round(width * scale)), max(1, round(height * scale))
    image = image.resize((target_width, target_height), Image.Resampling.BILINEAR)
    pixels = np.asarray(image, dtype=np.uint8)
    background = border_median(pixels)
    padded_height = math.ceil(target_height / 16) * 16
    padded_width = math.ceil(target_width / 16) * 16
    padded = np.full((padded_height, padded_width), background, dtype=np.uint8)
    padded[:target_height, :target_width] = pixels
    return padded.astype(np.float32)[None, None, :, :] / 127.5 - 1.0


def detokenize(token_ids, vocab):
    byte_buffer = bytearray()
    pieces = []
    after_control = False
    for token_id in token_ids:
        if token_id == 2:
            break
        token = vocab[token_id]
        match = re.fullmatch(r"<0x([0-9A-F]{2})>", token)
        if match:
            byte_buffer.append(int(match.group(1), 16))
            continue
        if byte_buffer:
            pieces.append(byte_buffer.decode("utf-8", errors="replace"))
            byte_buffer.clear()
            after_control = False
        if token_id in (0, 1):
            continue
        if token_id == 4:
            pieces.append(" ")
            after_control = False
            continue
        if after_control and re.match(r"^[A-Za-z]", token):
            pieces.append(" ")
        pieces.append(token)
        after_control = bool(re.fullmatch(r"\\[A-Za-z]+", token))
    if byte_buffer:
        pieces.append(byte_buffer.decode("utf-8", errors="replace"))
    return "".join(pieces)


def edit_distance(reference, candidate):
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (left != right)))
        previous = current
    return previous[-1]


def decode(encoder, decoder_mtp, image, shape, vocab):
    encoded = encoder.run(None, {"img": image})
    cross = {output.name: value for output, value in zip(encoder.get_outputs(), encoded)}
    layers, heads, head_size = shape["layers"], shape["heads"], shape["d_head"]
    vocab_size, max_len = 1003, shape["max_len"]
    past = {f"past_{key}{i}": np.empty((1, heads, 0, head_size), dtype=np.float32)
            for i in range(layers) for key in ("k", "v")}
    block, cached, generated = [1], 0, []
    for _ in range(max_len - 1):
        ids = np.asarray([block], dtype=np.int64)
        inputs = {"ids": ids, **cross, **past}
        outputs = decoder_mtp.run(None, inputs)
        names = [item.name for item in decoder_mtp.get_outputs()]
        values = dict(zip(names, outputs))
        logits = values["logits"]
        proposals = values["proposals"]
        chosen = []
        for position in range(len(block)):
            token = int(np.argmax(logits[0, position]))
            chosen.append(token)
            if position + 1 >= len(block) or block[position + 1] != token:
                break
        eos = next((i for i, token in enumerate(chosen) if token == 2), None)
        if eos is not None:
            generated.extend(chosen[:eos])
            break
        generated.extend(chosen)
        cached += len(chosen)
        past = {}
        for i in range(layers):
            for key in ("k", "v"):
                name = f"{key}{i}"
                past[f"past_{name}"] = values[f"present_{name}"][:, :, :cached, :].copy()
        proposal = proposals[0, len(chosen) - 1]
        block = [chosen[-1], *[int(x) for x in proposal]][:max_len - cached]
    return detokenize(generated, vocab)


def main():
    try:
        import onnxruntime as ort
    except ImportError:
        import subprocess
        subprocess.check_call(["python", "-m", "pip", "install", "--quiet", "onnxruntime"])
        import onnxruntime as ort

    root = Path("/kaggle/working/screen2tex")
    for name in MODEL_FILES:
        download(f"{MODEL_ROOT}/{name}?download=true", root / name)
    manifest = json.loads((root / "student_onnx.json").read_text())
    vocab = json.loads((root / "vocab.json").read_text())["tokens"]
    shape = {key: manifest[key] for key in ("layers", "heads", "d_head", "max_len")}
    options = ort.SessionOptions()
    options.intra_op_num_threads = 2
    options.inter_op_num_threads = 1
    options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    encoder = ort.InferenceSession(str(root / "encoder.int8.onnx"), options, providers=["CPUExecutionProvider"])
    decoder_mtp = ort.InferenceSession(str(root / "decoder_mtp.int8.onnx"), options, providers=["CPUExecutionProvider"])
    files = extract_official_test(Path("/kaggle/working"))
    exact = distance_total = token_total = errors = 0
    rows = []
    started = time.time()
    for index, path in enumerate(files, 1):
        try:
            strokes, expected = parse_inkml(path)
            image = preprocess(render_ink(strokes))
            prediction = decode(encoder, decoder_mtp, image, shape, vocab)
            reference_tokens, predicted_tokens = TOKEN_RE.findall(expected), TOKEN_RE.findall(prediction)
            exact += reference_tokens == predicted_tokens
            distance_total += edit_distance(reference_tokens, predicted_tokens)
            token_total += len(reference_tokens)
            rows.append({"id": path.stem, "reference": expected, "prediction": prediction})
        except Exception as error:
            errors += 1
            rows.append({"id": path.stem, "error": type(error).__name__})
        if index % 100 == 0:
            print(json.dumps({"phase": "evaluate", "processed": index, "total": len(files),
                "errors": errors, "elapsed_seconds": time.time() - started}), flush=True)
    metrics = {
        "stage": 206,
        "candidate": "screen2tex-student-104m INT8 ONNX, revision " + MODEL_REVISION,
        "model_license": "CC BY-NC-SA 4.0",
        "dataset": "Google MathWriting 2024 normalized official test split",
        "dataset_license": "CC BY-NC-SA 4.0",
        "test_pairs": len(files),
        "evaluated_pairs": len(files) - errors,
        "errors": errors,
        "exact_match": exact / max(1, len(files) - errors),
        "token_error_rate": distance_total / max(1, token_total),
        "mean_seconds_per_expression": (time.time() - started) / max(1, len(files) - errors),
        "elapsed_seconds": time.time() - started,
        "writer_ids_available": False,
        "writer_disjoint_guaranteed": False,
        "caveat": "This is offline image recognition on rendered MathWriting strokes; it is not a live SwordNote canvas test.",
    }
    shutil.rmtree(root, ignore_errors=True)
    shutil.rmtree(Path("/kaggle/working/mathwriting-test"), ignore_errors=True)
    output = Path("/kaggle/working/swordnote-screen2tex-stage206")
    output.mkdir(parents=True, exist_ok=True)
    (output / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    with (output / "predictions.jsonl").open("w", encoding="utf-8") as stream:
        for row in rows:
            stream.write(json.dumps(row, ensure_ascii=False) + "\n")
    print(json.dumps(metrics, indent=2), flush=True)


if __name__ == "__main__":
    main()
