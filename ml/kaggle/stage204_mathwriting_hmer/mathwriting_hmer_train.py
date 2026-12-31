"""Train and test SwordNote's compact 2-D formula recognizer on MathWriting.

Training runs only in Kaggle. Training images come from MathWriting's human
train split; validation and final metrics use the official valid/test InkML
splits from Google's original archive. The archive's CC BY-NC-SA terms apply
to data-derived model weights.
"""

from __future__ import annotations

import json
import math
import os
import random
import re
import tarfile
import time
import urllib.request
from pathlib import Path

import cv2
import numpy as np
import torch
from PIL import Image, ImageEnhance, ImageFilter
from torch import nn
from torch.utils.data import DataLoader, Dataset
import xml.etree.ElementTree as ET

SEED = 2042026
HEIGHT = 96
MAX_WIDTH = 768
MODEL_DIM = 256
BATCH_SIZE = 32
EPOCHS = int(os.environ.get("SWORDNOTE_EPOCHS", "12"))
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
INK_NS = "{http://www.w3.org/2003/InkML}"
ARCHIVE_URL = "https://storage.googleapis.com/mathwriting_data/mathwriting-2024.tgz"
TOKEN_RE = re.compile(r"\\[A-Za-z]+|\\.|[A-Za-z0-9]|[^\s]")
PAD, BOS, EOS, UNK = "<pad>", "<bos>", "<eos>", "<unk>"


def seed_everything(seed: int) -> None:
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)


def tokenize(label: str) -> list[str]:
    return TOKEN_RE.findall(label)


def locate_train_pairs() -> list[tuple[Path, list[str]]]:
    root = Path("/kaggle/input/datasets")
    print(json.dumps({"phase": "index_train_started", "root": str(root)}), flush=True)
    images = sorted(root.rglob("shards/train/**/*.png"))
    print(json.dumps({"phase": "index_train_images_found", "images": len(images)}), flush=True)
    if len(images) < 1000:
        raise FileNotFoundError("Expected the MathWriting shards/train PNG corpus")
    pairs = []
    for index, image in enumerate(images, 1):
        label_path = image.with_suffix(".txt")
        if not label_path.is_file():
            continue
        label = label_path.read_text(encoding="utf-8").strip()
        tokens = tokenize(label)
        if tokens and len(tokens) < 190:
            pairs.append((image, tokens))
        if index % 10000 == 0:
            print(json.dumps({"phase": "index_train", "images_scanned": index,
                              "pairs_kept": len(pairs), "images_total": len(images)}), flush=True)
    if len(pairs) < 1000:
        raise ValueError(f"Insufficient labeled training pairs: {len(pairs)}")
    print(json.dumps({"phase": "index_train", "pairs": len(pairs)}), flush=True)
    return pairs


def ensure_official_splits(root: Path) -> tuple[Path, Path]:
    valid_dir, test_dir = root / "valid", root / "test"
    if list(valid_dir.glob("*.inkml")) and list(test_dir.glob("*.inkml")):
        return valid_dir, test_dir
    archive = root / "mathwriting-2024.tgz"
    root.mkdir(parents=True, exist_ok=True)
    if not archive.is_file():
        print(json.dumps({"phase": "download_official_archive", "url": ARCHIVE_URL}), flush=True)
        urllib.request.urlretrieve(ARCHIVE_URL, archive)
    print(json.dumps({"phase": "extract_official_valid_test"}), flush=True)
    root_real = root.resolve()
    with tarfile.open(archive, "r:gz") as bundle:
        for member in bundle:
            if not member.isfile():
                continue
            parts = Path(member.name).parts
            split_index = next((i for i, part in enumerate(parts) if part in {"valid", "test"}), None)
            if split_index is None:
                continue
            split_name = parts[split_index]
            relative = Path(*parts[split_index + 1 :])
            if relative.suffix != ".inkml" or not relative.name:
                continue
            destination = (root / split_name / relative).resolve()
            if root_real not in destination.parents:
                raise ValueError("Unsafe archive path")
            destination.parent.mkdir(parents=True, exist_ok=True)
            source = bundle.extractfile(member)
            if source is not None:
                destination.write_bytes(source.read())
    archive.unlink(missing_ok=True)
    if not list(valid_dir.glob("*.inkml")) or not list(test_dir.glob("*.inkml")):
        raise FileNotFoundError("Official MathWriting valid/test InkML splits were not extracted")
    return valid_dir, test_dir


def parse_inkml(path: Path) -> tuple[list[list[tuple[float, float]]], list[str]]:
    root = ET.parse(path).getroot()
    label = ""
    for item in root.findall(f"{INK_NS}annotation"):
        if item.attrib.get("type") == "normalizedLabel":
            label = (item.text or "").strip()
            break
    strokes = []
    for trace in root.findall(f"{INK_NS}trace"):
        points = []
        for sample in (trace.text or "").split(","):
            fields = sample.strip().split()
            if len(fields) < 2:
                continue
            try:
                points.append((float(fields[0]), float(fields[1])))
            except ValueError:
                continue
        if len(points) > 1:
            strokes.append(points)
    tokens = tokenize(label)
    if not strokes or not tokens:
        raise ValueError(f"Missing strokes or normalized label in {path.name}")
    return strokes, tokens


def render_ink(strokes: list[list[tuple[float, float]]]) -> np.ndarray:
    all_points = np.asarray([point for stroke in strokes for point in stroke], dtype=np.float32)
    low = all_points.min(axis=0)
    high = all_points.max(axis=0)
    span = np.maximum(high - low, 1.0)
    margin = 5
    scale = min((HEIGHT - margin * 2) / float(span[1]), (MAX_WIDTH - margin * 2) / float(span[0]))
    width = max(24, min(MAX_WIDTH, int(math.ceil(float(span[0]) * scale)) + margin * 2))
    canvas = np.full((HEIGHT, width), 255, dtype=np.uint8)
    thickness = max(1, int(round(3.0 * scale)))
    for stroke in strokes:
        points = np.asarray([
            (int(round((x - low[0]) * scale)) + margin,
             int(round((y - low[1]) * scale)) + margin)
            for x, y in stroke
        ], dtype=np.int32)
        cv2.polylines(canvas, [points], False, 0, thickness=thickness, lineType=cv2.LINE_AA)
        radius = max(1, thickness // 2)
        for x, y in (points[0], points[-1]):
            cv2.circle(canvas, (int(x), int(y)), radius, 0, -1, lineType=cv2.LINE_AA)
    return canvas


def materialize_official_split(source: Path, destination: Path) -> list[tuple[Path, list[str]]]:
    destination.mkdir(parents=True, exist_ok=True)
    pairs = []
    files = sorted(source.glob("*.inkml"))
    for index, ink_path in enumerate(files, 1):
        target = destination / f"{ink_path.stem}.png"
        label_path = destination / f"{ink_path.stem}.json"
        try:
            if not target.is_file() or not label_path.is_file():
                strokes, tokens = parse_inkml(ink_path)
                cv2.imwrite(str(target), render_ink(strokes))
                label_path.write_text(json.dumps(tokens), encoding="utf-8")
            else:
                tokens = json.loads(label_path.read_text(encoding="utf-8"))
            if len(tokens) < 190:
                pairs.append((target, tokens))
        except (ValueError, ET.ParseError, OSError):
            continue
        if index % 1000 == 0:
            print(json.dumps({"phase": "render_split", "split": source.name,
                              "processed": index, "total": len(files)}), flush=True)
    return pairs


class FormulaDataset(Dataset):
    def __init__(self, pairs, vocabulary, augment=False):
        self.pairs = pairs
        self.vocabulary = vocabulary
        self.augment = augment

    def __len__(self):
        return len(self.pairs)

    def __getitem__(self, index):
        path, tokens = self.pairs[index]
        image = Image.open(path).convert("L")
        image.thumbnail((MAX_WIDTH, HEIGHT), Image.Resampling.LANCZOS)
        canvas = Image.new("L", (max(32, image.width), HEIGHT), color=255)
        canvas.paste(image, (0, (HEIGHT - image.height) // 2))
        if self.augment:
            if random.random() < 0.45:
                canvas = canvas.rotate(random.uniform(-1.2, 1.2), resample=Image.Resampling.BICUBIC, fillcolor=255)
            if random.random() < 0.55:
                dx, dy = random.uniform(-2.5, 2.5), random.uniform(-1.5, 1.5)
                canvas = canvas.transform(canvas.size, Image.Transform.AFFINE,
                    (1, 0, -dx, 0, 1, -dy), resample=Image.Resampling.BICUBIC, fillcolor=255)
            if random.random() < 0.55:
                canvas = ImageEnhance.Contrast(canvas).enhance(random.uniform(0.85, 1.18))
            if random.random() < 0.2:
                canvas = canvas.filter(ImageFilter.GaussianBlur(random.uniform(0.1, 0.35)))
        pixels = np.asarray(canvas, dtype=np.float32) / 255.0
        pixels = (1.0 - pixels)[None, :, :]
        encoded = [self.vocabulary.get(token, self.vocabulary[UNK]) for token in tokens]
        target = [self.vocabulary[BOS], *encoded, self.vocabulary[EOS]]
        return torch.from_numpy(pixels), torch.tensor(target, dtype=torch.long)


def collate(rows):
    images, targets = zip(*rows)
    max_width = math.ceil(max(image.shape[-1] for image in images) / 8) * 8
    image_batch = torch.zeros((len(rows), 1, HEIGHT, max_width), dtype=torch.float32)
    for index, image in enumerate(images):
        image_batch[index, :, :, :image.shape[-1]] = image
    max_target = max(len(target) for target in targets)
    target_batch = torch.full((len(rows), max_target), fill_value=0, dtype=torch.long)
    for index, target in enumerate(targets):
        target_batch[index, :len(target)] = target
    return image_batch, target_batch


class ConvEncoder(nn.Module):
    def __init__(self, width=MODEL_DIM, max_h=6, max_w=96):
        super().__init__()
        layers, incoming = [], 1
        for outgoing, stride in [(32, 2), (64, 2), (128, 2), (width, (2, 1))]:
            layers += [nn.Conv2d(incoming, outgoing, 3, stride=stride, padding=1, bias=False),
                       nn.BatchNorm2d(outgoing), nn.GELU()]
            incoming = outgoing
        self.conv = nn.Sequential(*layers)
        self.row_pos = nn.Parameter(torch.randn(1, max_h, 1, width) * 0.02)
        self.col_pos = nn.Parameter(torch.randn(1, 1, max_w, width) * 0.02)
        layer = nn.TransformerEncoderLayer(d_model=width, nhead=4, dim_feedforward=width * 3,
            dropout=0.1, batch_first=True, norm_first=True)
        self.transformer = nn.TransformerEncoder(layer, num_layers=3, enable_nested_tensor=False)
        self.max_h, self.max_w = max_h, max_w

    def forward(self, image):
        features = self.conv(image).permute(0, 2, 3, 1)
        h, w = features.shape[1:3]
        if h > self.max_h or w > self.max_w:
            raise ValueError(f"Feature map too large: {h}x{w}")
        features = features + self.row_pos[:, :h] + self.col_pos[:, :, :w]
        return self.transformer(features.reshape(features.shape[0], h * w, -1))


class MathOCR(nn.Module):
    def __init__(self, vocab_size, pad_id):
        super().__init__()
        self.encoder = ConvEncoder()
        self.embedding = nn.Embedding(vocab_size, MODEL_DIM, padding_idx=pad_id)
        layer = nn.TransformerDecoderLayer(d_model=MODEL_DIM, nhead=4,
            dim_feedforward=MODEL_DIM * 3, dropout=0.1, batch_first=True, norm_first=True)
        self.decoder = nn.TransformerDecoder(layer, num_layers=3)
        self.output = nn.Linear(MODEL_DIM, vocab_size)
        self.position = nn.Embedding(256, MODEL_DIM)
        self.pad_id = pad_id

    def forward(self, image, tokens):
        memory = self.encoder(image)
        positions = torch.arange(tokens.shape[1], device=tokens.device).clamp_max(255)
        x = self.embedding(tokens) + self.position(positions)[None, :, :]
        length = tokens.shape[1]
        causal = torch.triu(torch.ones(length, length, device=tokens.device, dtype=torch.bool), diagonal=1)
        decoded = self.decoder(x, memory, tgt_mask=causal, tgt_key_padding_mask=tokens.eq(self.pad_id))
        return self.output(decoded)


def decode(model, images, bos_id, eos_id, max_steps=190):
    generated = torch.full((images.shape[0], 1), bos_id, dtype=torch.long, device=images.device)
    with torch.no_grad():
        for _ in range(max_steps):
            next_token = model(images, generated)[:, -1].argmax(-1, keepdim=True)
            generated = torch.cat((generated, next_token), dim=1)
            if torch.all(next_token.eq(eos_id)):
                break
    return generated[:, 1:]


def edit_distance(reference, candidate):
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (left != right)))
        previous = current
    return previous[-1]


def main():
    seed_everything(SEED)
    if DEVICE.type != "cuda":
        raise RuntimeError("Stage 204 requires Kaggle GPU; local or CPU training is disabled")
    torch.set_num_threads(min(4, os.cpu_count() or 1))
    train_pairs = locate_train_pairs()
    official_root = Path("/kaggle/working/mathwriting-official")
    valid_dir, test_dir = ensure_official_splits(official_root)
    valid_pairs = materialize_official_split(valid_dir, official_root / "rendered-valid")
    test_pairs = materialize_official_split(test_dir, official_root / "rendered-test")
    if len(test_pairs) < 7000 or len(valid_pairs) < 14000:
        raise ValueError(f"Official split too small: valid={len(valid_pairs)} test={len(test_pairs)}")
    rng = random.Random(SEED)
    rng.shuffle(train_pairs)
    counts = {}
    for _, tokens in train_pairs:
        for token in tokens:
            counts[token] = counts.get(token, 0) + 1
    vocab_tokens = [PAD, BOS, EOS, UNK, *sorted(counts)]
    vocabulary = {token: index for index, token in enumerate(vocab_tokens)}
    reverse = vocab_tokens
    train_data = FormulaDataset(train_pairs, vocabulary, augment=True)
    valid_data = FormulaDataset(valid_pairs, vocabulary)
    test_data = FormulaDataset(test_pairs, vocabulary)
    args = dict(batch_size=BATCH_SIZE, num_workers=4, collate_fn=collate, pin_memory=True)
    train_loader = DataLoader(train_data, shuffle=True, **args)
    valid_loader = DataLoader(valid_data, shuffle=False, **args)
    test_loader = DataLoader(test_data, shuffle=False, **args)
    model = MathOCR(len(vocabulary), vocabulary[PAD]).to(DEVICE)
    optimizer = torch.optim.AdamW(model.parameters(), lr=3e-4, weight_decay=1e-4)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=EPOCHS, eta_min=2e-5)
    criterion = nn.CrossEntropyLoss(ignore_index=vocabulary[PAD], label_smoothing=0.03)
    scaler = torch.amp.GradScaler("cuda")
    out = Path("/kaggle/working/swordnote-mathwriting-stage204")
    out.mkdir(parents=True, exist_ok=True)
    best_val, patience, history = float("inf"), 0, []
    started = time.time()
    print(json.dumps({"phase": "training_started", "train": len(train_pairs),
        "validation": len(valid_pairs), "test": len(test_pairs),
        "vocabulary": len(vocabulary), "device": str(DEVICE), "epochs": EPOCHS,
        "mathwriting_license": "CC BY-NC-SA 4.0"}), flush=True)

    for epoch in range(1, EPOCHS + 1):
        model.train()
        loss_sum = 0.0
        for batch, (images, tokens) in enumerate(train_loader, 1):
            images, tokens = images.to(DEVICE, non_blocking=True), tokens.to(DEVICE, non_blocking=True)
            optimizer.zero_grad(set_to_none=True)
            with torch.autocast("cuda", dtype=torch.float16):
                logits = model(images, tokens[:, :-1])
                loss = criterion(logits.reshape(-1, logits.shape[-1]), tokens[:, 1:].reshape(-1))
            scaler.scale(loss).backward()
            scaler.unscale_(optimizer)
            nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            scaler.step(optimizer)
            scaler.update()
            loss_sum += float(loss.item())
            if batch % 100 == 0:
                print(json.dumps({"phase": "train", "epoch": epoch, "batch": batch,
                    "batches": len(train_loader), "loss": loss_sum / batch,
                    "elapsed_seconds": time.time() - started}), flush=True)
        model.eval()
        val_loss = 0.0
        with torch.no_grad():
            for images, tokens in valid_loader:
                images, tokens = images.to(DEVICE, non_blocking=True), tokens.to(DEVICE, non_blocking=True)
                logits = model(images, tokens[:, :-1])
                val_loss += float(criterion(logits.reshape(-1, logits.shape[-1]), tokens[:, 1:].reshape(-1)).item())
        val_loss /= max(1, len(valid_loader))
        scheduler.step()
        record = {"epoch": epoch, "training_loss": loss_sum / max(1, len(train_loader)),
            "validation_loss": val_loss, "learning_rate": optimizer.param_groups[0]["lr"]}
        history.append(record)
        print(json.dumps(record), flush=True)
        if val_loss < best_val:
            best_val, patience = val_loss, 0
            torch.save({"state_dict": model.state_dict(), "vocabulary": vocab_tokens,
                "height": HEIGHT, "max_width": MAX_WIDTH, "epoch": epoch}, out / "model.pt")
        else:
            patience += 1
            if patience >= 4:
                break

    checkpoint = torch.load(out / "model.pt", map_location=DEVICE, weights_only=True)
    model.load_state_dict(checkpoint["state_dict"])
    model.eval()
    exact = distance_total = token_total = oov_token_total = 0
    test_offset = 0
    with torch.no_grad():
        for batch, (images, targets) in enumerate(test_loader, 1):
            images = images.to(DEVICE, non_blocking=True)
            outputs = decode(model, images, vocabulary[BOS], vocabulary[EOS])
            for output in outputs.cpu().tolist():
                pred = []
                for token_id in output:
                    if token_id == vocabulary[EOS]:
                        break
                    pred.append(reverse[token_id] if token_id < len(reverse) else UNK)
                ref = test_pairs[test_offset][1]
                test_offset += 1
                exact += ref == pred
                distance_total += edit_distance(ref, pred)
                token_total += len(ref)
                oov_token_total += sum(token not in vocabulary for token in ref)
            if batch % 100 == 0:
                print(json.dumps({"phase": "test", "batch": batch,
                    "batches": len(test_loader)}), flush=True)
    metrics = {
        "stage": 204,
        "candidate": "SwordNote compact 2-D encoder/transformer decoder trained on MathWriting human train split",
        "dataset": "Google MathWriting 2024",
        "dataset_license": "CC BY-NC-SA 4.0; model weights are intended to retain attribution and share-alike terms",
        "train_pairs": len(train_pairs), "validation_pairs": len(valid_pairs), "test_pairs": len(test_pairs),
        "official_test_split": True,
        "writer_ids_available": False,
        "writer_disjoint_guaranteed": False,
        "best_epoch": checkpoint["epoch"], "best_validation_loss": best_val,
        "exact_match": exact / max(1, len(test_pairs)),
        "token_error_rate": distance_total / max(1, token_total),
        "test_oov_tokens": oov_token_total,
        "test_oov_rate": oov_token_total / max(1, token_total),
        "vocabulary_size": len(vocabulary), "device": str(DEVICE),
        "elapsed_seconds": time.time() - started, "history": history,
        "caveat": "Official held-out test split is used; the publisher notes that writer IDs are withheld and some contributors may appear across splits. This is image OCR, not live SwordNote canvas evidence.",
    }
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps({key: value for key, value in metrics.items() if key != "history"}, indent=2), flush=True)


if __name__ == "__main__":
    main()
