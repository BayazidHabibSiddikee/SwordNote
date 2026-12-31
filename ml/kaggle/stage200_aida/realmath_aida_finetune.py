"""Fine-tune SwordNote's offline formula recognizer on Kaggle.

This starts from Stage 197's trained checkpoint, uses a small learning rate
with handwriting-preserving augmentation, and preserves the seeded RealMath
split. Validation selects whether the fine-tuned weights replace the baseline.
It must run on Kaggle; only aggregate metrics and the checkpoint are saved.
"""

from __future__ import annotations

import json
import math
import os
import random
import time
from contextlib import nullcontext
from pathlib import Path

import numpy as np
import torch
from PIL import Image, ImageEnhance, ImageFilter
from torch import nn
from torch.utils.data import DataLoader, Dataset


SEED = 1702026
HEIGHT = 96
MAX_WIDTH = 768
MODEL_DIM = 256
BATCH_SIZE = 24
EPOCHS = int(os.environ.get("SWORDNOTE_EPOCHS", "12"))
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
XLA = None
if os.environ.get("SWORDNOTE_USE_TPU", "0") == "1":
    import torch_xla.core.xla_model as XLA

    DEVICE = XLA.xla_device()
PAD, BOS, EOS, UNK = "<pad>", "<bos>", "<eos>", "<unk>"


def seed_everything(seed: int) -> None:
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    torch.cuda.manual_seed_all(seed)


def locate_data() -> tuple[Path, Path]:
    input_root = Path("/kaggle/input")
    print(f"Kaggle input mounts: {[str(path) for path in input_root.iterdir()]}", flush=True)
    for labels in input_root.rglob("labels.txt"):
        images = labels.parent / "images"
        if images.is_dir():
            return labels, images
    raise FileNotFoundError(
        "Expected a mounted labels.txt beside an images/ directory under /kaggle/input"
    )


def locate_checkpoint() -> Path:
    candidates = sorted(Path("/kaggle/input").rglob("model.pt"))
    if not candidates:
        raise FileNotFoundError("Stage 197 model.pt was not found in Kaggle kernel inputs")
    return candidates[0]


def read_pairs(labels_path: Path, images_dir: Path) -> list[tuple[Path, list[str]]]:
    pairs = []
    with labels_path.open(encoding="utf-8") as stream:
        for line_no, row in enumerate(stream, 1):
            filename, sep, target = row.rstrip("\n\r").partition("\t")
            if not sep or not filename or not target:
                raise ValueError(f"Malformed label at {labels_path}:{line_no}")
            image = images_dir / Path(filename).name
            if not image.is_file():
                raise FileNotFoundError(image)
            tokens = target.split()
            if tokens:
                pairs.append((image, tokens))
    if len(pairs) < 100:
        raise ValueError(f"Dataset unexpectedly small: {len(pairs)} pairs")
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
                canvas = canvas.rotate(
                    random.uniform(-1.5, 1.5),
                    resample=Image.Resampling.BICUBIC,
                    fillcolor=255,
                )
            if random.random() < 0.55:
                dx, dy = random.uniform(-3, 3), random.uniform(-2, 2)
                canvas = canvas.transform(
                    canvas.size,
                    Image.Transform.AFFINE,
                    (1, 0, -dx, 0, 1, -dy),
                    resample=Image.Resampling.BICUBIC,
                    fillcolor=255,
                )
            if random.random() < 0.7:
                canvas = ImageEnhance.Contrast(canvas).enhance(
                    random.uniform(0.82, 1.22)
                )
            if random.random() < 0.4:
                canvas = ImageEnhance.Brightness(canvas).enhance(
                    random.uniform(0.94, 1.06)
                )
            if random.random() < 0.22:
                canvas = canvas.filter(ImageFilter.MinFilter(3))
            elif random.random() < 0.22:
                canvas = canvas.filter(ImageFilter.MaxFilter(3))
            if random.random() < 0.18:
                canvas = canvas.filter(ImageFilter.GaussianBlur(random.uniform(0.15, 0.45)))
        pixels = np.asarray(canvas, dtype=np.float32) / 255.0
        pixels = (1.0 - pixels)[None, :, :]  # ink=1, background=0
        encoded = [self.vocabulary.get(token, self.vocabulary[UNK]) for token in tokens]
        target = [self.vocabulary[BOS], *encoded, self.vocabulary[EOS]]
        return torch.from_numpy(pixels), torch.tensor(target, dtype=torch.long), len(tokens)


def collate(rows):
    images, targets, lengths = zip(*rows)
    max_width = max(item.shape[-1] for item in images)
    width = math.ceil(max_width / 8) * 8
    image_batch = torch.zeros((len(rows), 1, HEIGHT, width), dtype=torch.float32)
    for index, image in enumerate(images):
        image_batch[index, :, :, : image.shape[-1]] = image
    max_target = max(len(target) for target in targets)
    target_batch = torch.full((len(rows), max_target), fill_value=0, dtype=torch.long)
    for index, target in enumerate(targets):
        target_batch[index, : len(target)] = target
    return image_batch, target_batch, torch.tensor(lengths)


class ConvEncoder(nn.Module):
    """Compact 2-D encoder retaining vertical math layout and horizontal order."""

    def __init__(self, width=MODEL_DIM, max_h=6, max_w=96):
        super().__init__()
        blocks = []
        incoming = 1
        for outgoing, stride in [(32, 2), (64, 2), (128, 2), (width, (2, 1))]:
            blocks += [
                nn.Conv2d(incoming, outgoing, 3, stride=stride, padding=1, bias=False),
                nn.BatchNorm2d(outgoing),
                nn.GELU(),
            ]
            incoming = outgoing
        self.conv = nn.Sequential(*blocks)
        self.row_pos = nn.Parameter(torch.randn(1, max_h, 1, width) * 0.02)
        self.col_pos = nn.Parameter(torch.randn(1, 1, max_w, width) * 0.02)
        layer = nn.TransformerEncoderLayer(
            d_model=width, nhead=4, dim_feedforward=width * 3,
            dropout=0.1, batch_first=True, norm_first=True,
        )
        self.transformer = nn.TransformerEncoder(layer, num_layers=3, enable_nested_tensor=False)
        self.max_h = max_h
        self.max_w = max_w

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
        layer = nn.TransformerDecoderLayer(
            d_model=MODEL_DIM, nhead=4, dim_feedforward=MODEL_DIM * 3,
            dropout=0.1, batch_first=True, norm_first=True,
        )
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
        decoded = self.decoder(
            x, memory, tgt_mask=causal,
            tgt_key_padding_mask=tokens.eq(self.pad_id),
        )
        return self.output(decoded)


def decode(model, images, bos_id, eos_id, max_steps=190):
    model.eval()
    generated = torch.full((images.shape[0], 1), bos_id, dtype=torch.long, device=images.device)
    with torch.no_grad():
        # Encode each image once; the reference implementation repeated this costly
        # vision pass for every autoregressive token during long Kaggle evaluations.
        memory = model.encoder(images)
        for _ in range(max_steps):
            positions = torch.arange(generated.shape[1], device=images.device).clamp_max(255)
            x = model.embedding(generated) + model.position(positions)[None, :, :]
            length = generated.shape[1]
            causal = torch.triu(torch.ones(length, length, device=images.device, dtype=torch.bool), diagonal=1)
            decoded = model.decoder(x, memory, tgt_mask=causal, tgt_key_padding_mask=generated.eq(model.pad_id))
            next_token = model.output(decoded[:, -1]).argmax(-1, keepdim=True)
            generated = torch.cat((generated, next_token), dim=1)
            if torch.all(next_token.eq(eos_id)):
                break
    return generated[:, 1:]


def normalized_levenshtein(reference: list[str], candidate: list[str]) -> float:
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1, previous[j - 1] + (left != right)))
        previous = current
    return previous[-1] / max(1, len(reference))


def evaluate_model(model, loader, vocabulary, reverse_vocabulary):
    model.eval()
    exact, distance_sum, token_count = 0, 0.0, 0
    with torch.no_grad():
        for images, targets, _ in loader:
            images = images.to(DEVICE, non_blocking=True)
            outputs = decode(model, images, vocabulary[BOS], vocabulary[EOS])
            for row, target in zip(outputs.cpu().tolist(), targets.tolist()):
                reference_ids = target[1:]
                if vocabulary[EOS] in reference_ids:
                    reference_ids = reference_ids[: reference_ids.index(vocabulary[EOS])]
                candidate_ids = []
                for item in row:
                    if item == vocabulary[EOS]:
                        break
                    candidate_ids.append(item)
                reference = [reverse_vocabulary[item] for item in reference_ids]
                candidate = [
                    reverse_vocabulary[item] if item < len(reverse_vocabulary) else UNK
                    for item in candidate_ids
                ]
                exact += reference == candidate
                distance_sum += normalized_levenshtein(reference, candidate) * len(reference)
                token_count += len(reference)
    return {
        "exact_match": exact / max(1, len(loader.dataset)),
        "token_error_rate": distance_sum / max(1, token_count),
    }


def amp_context():
    if DEVICE.type == "cuda":
        return torch.autocast(device_type="cuda", dtype=torch.float16)
    return nullcontext()


def latex_tokens(value):
    import re
    return re.findall(r"\\[A-Za-z]+|\\.|[A-Za-z]+|[0-9]+|[^\s]", value)


def aida_records(root):
    image_by_name = {}
    for path in root.rglob("*"):
        if path.is_file() and path.suffix.lower() in {".png", ".jpg", ".jpeg"}:
            image_by_name.setdefault(path.name, path)
    if not image_by_name:
        raise FileNotFoundError("Aida image files were not found under /kaggle/input")

    def objects(value):
        if isinstance(value, list):
            for item in value:
                yield from objects(item)
        elif isinstance(value, dict):
            if "filename" in value and ("latex" in value or "image_data" in value):
                yield value
            else:
                for item in value.values():
                    if isinstance(item, (dict, list)):
                        yield from objects(item)

    result = []
    seen = set()
    json_files = list(root.rglob("*.json"))
    print(json.dumps({"aida_json_files": len(json_files), "aida_images": len(image_by_name)}), flush=True)
    for json_path in json_files:
        try:
            with json_path.open(encoding="utf-8") as stream:
                payload = json.load(stream)
        except (UnicodeDecodeError, json.JSONDecodeError):
            continue
        for record in objects(payload):
            filename = Path(str(record.get("filename", ""))).name
            image = image_by_name.get(filename)
            if image is None or image in seen:
                continue
            image_data = record.get("image_data") or {}
            tokens = image_data.get("full_latex_chars") if isinstance(image_data, dict) else None
            if not isinstance(tokens, list) or not tokens or not all(isinstance(t, str) for t in tokens):
                latex = record.get("latex")
                if not isinstance(latex, str) or not latex.strip():
                    continue
                tokens = latex_tokens(latex)
            tokens = [str(token) for token in tokens if str(token)]
            if tokens:
                result.append((image, tokens))
                seen.add(image)
    if len(result) < 1000:
        raise ValueError(f"Aida annotations resolved only {len(result)} image/label pairs")
    return result


def transplant_vocabulary(model, checkpoint, old_vocab, new_vocab):
    old = {token: index for index, token in enumerate(old_vocab)}
    with torch.no_grad():
        for token, new_index in new_vocab.items():
            old_index = old.get(token)
            if old_index is None:
                continue
            model.embedding.weight[new_index].copy_(checkpoint["state_dict"]["embedding.weight"][old_index])
            model.output.weight[new_index].copy_(checkpoint["state_dict"]["output.weight"][old_index])
            model.output.bias[new_index].copy_(checkpoint["state_dict"]["output.bias"][old_index])
        for key, value in checkpoint["state_dict"].items():
            if key.startswith("embedding.") or key.startswith("output."):
                continue
            model.state_dict()[key].copy_(value)


def main():
    seed_everything(SEED)
    if os.environ.get("KAGGLE_KERNEL_RUN_TYPE") is None:
        raise RuntimeError("Training is restricted to a Kaggle kernel")
    torch.set_num_threads(min(4, os.cpu_count() or 1))
    labels_path, images_dir = locate_data()
    real_pairs = read_pairs(labels_path, images_dir)
    rng = random.Random(SEED)
    rng.shuffle(real_pairs)
    real_test_count = max(1, round(len(real_pairs) * 0.1))
    real_valid_count = max(1, round(len(real_pairs) * 0.1))
    real_train = real_pairs[: len(real_pairs) - real_test_count - real_valid_count]
    real_valid = real_pairs[len(real_train) : len(real_train) + real_valid_count]
    real_test = real_pairs[-real_test_count:]

    input_root = Path("/kaggle/input")
    # Kaggle mounts sources under /kaggle/input/datasets and attached
    # notebooks under /kaggle/input/notebooks. Do not mistake notebook
    # metadata JSON for the Aida dataset.
    datasets_root = input_root / "datasets"
    if not datasets_root.is_dir():
        raise FileNotFoundError("Kaggle dataset mount /kaggle/input/datasets was not found")
    aida = aida_records(datasets_root)
    rng.shuffle(aida)
    aida_test_count = max(1, round(len(aida) * 0.1))
    aida_valid_count = max(1, round(len(aida) * 0.1))
    aida_train_all = aida[: len(aida) - aida_test_count - aida_valid_count]
    aida_valid = aida[len(aida_train_all) : len(aida_train_all) + min(aida_valid_count, 1000)]
    aida_test = aida[-min(aida_test_count, 1000):]
    # Bound CPU runtime and keep a 1:1 RealMath/Aida training mixture.
    aida_train = aida_train_all[: min(len(real_train), 6000)]

    token_counts = {}
    for _, tokens in [*real_train, *aida_train]:
        for token in tokens:
            token_counts[token] = token_counts.get(token, 0) + 1
    vocab_tokens = [PAD, BOS, EOS, UNK, *sorted(token_counts)]
    vocabulary = {token: index for index, token in enumerate(vocab_tokens)}
    reverse_vocabulary = vocab_tokens
    train_pairs = real_train + aida_train
    valid_pairs = real_valid + aida_valid
    train_loader = DataLoader(FormulaDataset(train_pairs, vocabulary, augment=True), batch_size=BATCH_SIZE, shuffle=True, num_workers=2, collate_fn=collate)
    real_valid_loader = DataLoader(FormulaDataset(real_valid, vocabulary), batch_size=BATCH_SIZE, shuffle=False, num_workers=2, collate_fn=collate)
    aida_valid_loader = DataLoader(FormulaDataset(aida_valid, vocabulary), batch_size=BATCH_SIZE, shuffle=False, num_workers=2, collate_fn=collate)
    real_test_loader = DataLoader(FormulaDataset(real_test, vocabulary), batch_size=BATCH_SIZE, shuffle=False, num_workers=2, collate_fn=collate)
    aida_test_loader = DataLoader(FormulaDataset(aida_test, vocabulary), batch_size=BATCH_SIZE, shuffle=False, num_workers=2, collate_fn=collate)

    base_path = locate_checkpoint()
    base_checkpoint = torch.load(base_path, map_location=DEVICE, weights_only=True)
    old_vocab = base_checkpoint["vocabulary"]
    if base_checkpoint.get("height") != HEIGHT or base_checkpoint.get("max_width") != MAX_WIDTH:
        raise ValueError("Stage 197 checkpoint dimensions do not match this model")
    model = MathOCR(len(vocabulary), vocabulary[PAD]).to(DEVICE)
    transplant_vocabulary(model, base_checkpoint, old_vocab, vocabulary)
    baseline_real = evaluate_model(model, real_test_loader, vocabulary, reverse_vocabulary)
    baseline_aida = evaluate_model(model, aida_test_loader, vocabulary, reverse_vocabulary)
    criterion = nn.CrossEntropyLoss(ignore_index=vocabulary[PAD], label_smoothing=0.03)
    model.eval()
    baseline_real_val_loss, baseline_real_val_batches = 0.0, 0
    with torch.no_grad():
        for images, tokens, _ in real_valid_loader:
            images, tokens = images.to(DEVICE), tokens.to(DEVICE)
            logits = model(images, tokens[:, :-1])
            baseline_real_val_loss += criterion(
                logits.reshape(-1, logits.shape[-1]), tokens[:, 1:].reshape(-1)
            ).item()
            baseline_real_val_batches += 1
    baseline_real_val_loss /= max(1, baseline_real_val_batches)

    optimizer = torch.optim.AdamW(model.parameters(), lr=1.5e-5, weight_decay=1e-5)
    epochs = int(os.environ.get("SWORDNOTE_EPOCHS", "5"))
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=epochs, eta_min=1e-6)
    criterion = nn.CrossEntropyLoss(ignore_index=vocabulary[PAD], label_smoothing=0.03)
    scaler = torch.amp.GradScaler("cuda", enabled=DEVICE.type == "cuda")
    output_dir = Path("/kaggle/working/swordnote-aida-stage200")
    output_dir.mkdir(parents=True, exist_ok=True)
    best_real_loss = baseline_real_val_loss
    best_epoch = 0
    history = []
    torch.save({"state_dict": model.state_dict(), "vocabulary": vocab_tokens, "height": HEIGHT,
                "max_width": MAX_WIDTH, "seed": SEED,
                "epoch": int(base_checkpoint.get("epoch", 0))}, output_dir / "model.pt")
    started = time.time()
    print(json.dumps({
        "device": str(DEVICE), "realmath": {"train": len(real_train), "validation": len(real_valid), "test": len(real_test)},
        "aida": {"available": len(aida), "train_used": len(aida_train), "validation": len(aida_valid), "test": len(aida_test)},
        "vocabulary": len(vocabulary), "split": "seeded random expression split, no writer IDs",
        "base_checkpoint": str(base_path), "baseline_realmath_test": baseline_real,
        "baseline_aida_test": baseline_aida, "baseline_realmath_validation_loss": baseline_real_val_loss,
    }), flush=True)

    for epoch in range(1, epochs + 1):
        model.train()
        train_loss, batches = 0.0, 0
        for images, tokens, _ in train_loader:
            images, tokens = images.to(DEVICE), tokens.to(DEVICE)
            optimizer.zero_grad(set_to_none=True)
            with amp_context():
                logits = model(images, tokens[:, :-1])
                loss = criterion(logits.reshape(-1, logits.shape[-1]), tokens[:, 1:].reshape(-1))
            scaler.scale(loss).backward()
            scaler.unscale_(optimizer)
            nn.utils.clip_grad_norm_(model.parameters(), 1.0)
            scaler.step(optimizer)
            scaler.update()
            train_loss += loss.item()
            batches += 1
        model.eval()
        real_loss, real_batches = 0.0, 0
        aida_loss, aida_batches = 0.0, 0
        with torch.no_grad():
            for loader, accumulator in ((real_valid_loader, "real"), (aida_valid_loader, "aida")):
                for images, tokens, _ in loader:
                    images, tokens = images.to(DEVICE), tokens.to(DEVICE)
                    logits = model(images, tokens[:, :-1])
                    loss = criterion(logits.reshape(-1, logits.shape[-1]), tokens[:, 1:].reshape(-1)).item()
                    if accumulator == "real":
                        real_loss += loss; real_batches += 1
                    else:
                        aida_loss += loss; aida_batches += 1
        real_loss /= max(1, real_batches)
        aida_loss /= max(1, aida_batches)
        scheduler.step()
        row = {"epoch": epoch, "train_loss": train_loss / max(1, batches), "realmath_validation_loss": real_loss, "aida_validation_loss": aida_loss}
        history.append(row)
        print(json.dumps(row), flush=True)
        # Keep the baseline unless held-out RealMath validation improves.
        if real_loss < best_real_loss:
            best_real_loss = real_loss
            best_epoch = epoch
            torch.save({"state_dict": model.state_dict(), "vocabulary": vocab_tokens, "height": HEIGHT,
                        "max_width": MAX_WIDTH, "seed": SEED, "epoch": epoch}, output_dir / "model.pt")

    if best_epoch:
        checkpoint = torch.load(output_dir / "model.pt", map_location=DEVICE, weights_only=True)
        model.load_state_dict(checkpoint["state_dict"])
    else:
        checkpoint = {"epoch": int(base_checkpoint.get("epoch", 0))}
        # If no epoch improves RealMath, score the untouched Stage 197 weights.
        model = MathOCR(len(vocabulary), vocabulary[PAD]).to(DEVICE)
        transplant_vocabulary(model, base_checkpoint, old_vocab, vocabulary)
    final_real = evaluate_model(model, real_test_loader, vocabulary, reverse_vocabulary)
    final_aida = evaluate_model(model, aida_test_loader, vocabulary, reverse_vocabulary)
    metrics = {
        "stage": 200, "dataset": "Aida synthetic calculus + RealMath transcription subset",
        "aida_dataset_license": "CDLA-Sharing-1.0 (Kaggle metadata)",
        "aida_scope": "synthetic handwritten calculus-limit expressions; not real student writing",
        "realmath_writer_disjoint": False, "aida_writer_disjoint": False,
        "realmath_counts": {"train": len(real_train), "validation": len(real_valid), "test": len(real_test)},
        "aida_counts": {"available": len(aida), "train_used": len(aida_train), "validation": len(aida_valid), "test": len(aida_test)},
        "base_checkpoint": "Stage 197 RealMath checkpoint", "selected_epoch": best_epoch,
        "baseline_realmath_test": baseline_real, "candidate_realmath_test": final_real,
        "baseline_realmath_validation_loss": baseline_real_val_loss,
        "baseline_aida_test": baseline_aida, "candidate_aida_test": final_aida,
        "vocabulary_size": len(vocabulary), "device": str(DEVICE), "elapsed_seconds": time.time() - started,
        "history": history,
        "caveat": "Random expression splits do not prove unseen-writer or live-canvas handwriting accuracy; Aida is synthetic and calculus-focused.",
    }
    (output_dir / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps({k: v for k, v in metrics.items() if k != "history"}, indent=2), flush=True)


if __name__ == "__main__":
    main()
