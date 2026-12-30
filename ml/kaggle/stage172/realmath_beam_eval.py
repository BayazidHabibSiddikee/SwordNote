"""Evaluate beam decoding for the Stage 170 model on the same test split.

Run only on Kaggle. The previous Kaggle kernel supplies model.pt through
kernel_sources, and RealMath is mounted through dataset_sources.
"""

from __future__ import annotations

import json
import math
import random
import time
from pathlib import Path

import numpy as np
import torch
from PIL import Image
from torch import nn
from torch.utils.data import DataLoader, Dataset

SEED = 1702026
HEIGHT = 64
MAX_WIDTH = 512
MODEL_DIM = 128
PAD, BOS, EOS, UNK = "<pad>", "<bos>", "<eos>", "<unk>"


def locate_data() -> tuple[Path, Path]:
    for labels in Path("/kaggle/input").rglob("labels.txt"):
        images = labels.parent / "images"
        if images.is_dir():
            return labels, images
    raise FileNotFoundError("RealMath labels.txt/images not found in Kaggle input")


def locate_checkpoint() -> Path:
    for checkpoint in Path("/kaggle/input").rglob("model.pt"):
        return checkpoint
    raise FileNotFoundError(
        "Stage 170 model.pt not found; check kernel_sources in metadata"
    )


def read_pairs(labels_path: Path, images_dir: Path):
    pairs = []
    with labels_path.open(encoding="utf-8") as stream:
        for line_no, row in enumerate(stream, 1):
            filename, sep, target = row.rstrip("\n\r").partition("\t")
            image = images_dir / Path(filename).name
            if not sep or not filename or not target or not image.is_file():
                raise ValueError(f"Malformed or missing RealMath row {line_no}")
            pairs.append((image, target.split()))
    return pairs


class FormulaDataset(Dataset):
    def __init__(self, pairs, vocabulary):
        self.pairs = pairs
        self.vocabulary = vocabulary

    def __len__(self):
        return len(self.pairs)

    def __getitem__(self, index):
        path, tokens = self.pairs[index]
        image = Image.open(path).convert("L")
        image.thumbnail((MAX_WIDTH, HEIGHT), Image.Resampling.LANCZOS)
        canvas = Image.new("L", (max(32, image.width), HEIGHT), color=255)
        canvas.paste(image, (0, (HEIGHT - image.height) // 2))
        pixels = 1.0 - np.asarray(canvas, dtype=np.float32) / 255.0
        target = [self.vocabulary[BOS]]
        target.extend(self.vocabulary.get(token, self.vocabulary[UNK]) for token in tokens)
        target.append(self.vocabulary[EOS])
        return torch.from_numpy(pixels[None]), torch.tensor(target, dtype=torch.long)


def collate(rows):
    images, targets = zip(*rows)
    max_width = math.ceil(max(item.shape[-1] for item in images) / 8) * 8
    image_batch = torch.zeros((len(rows), 1, HEIGHT, max_width), dtype=torch.float32)
    for index, image in enumerate(images):
        image_batch[index, :, :, : image.shape[-1]] = image
    max_target = max(len(target) for target in targets)
    target_batch = torch.full((len(rows), max_target), 0, dtype=torch.long)
    for index, target in enumerate(targets):
        target_batch[index, : len(target)] = target
    return image_batch, target_batch


class ConvEncoder(nn.Module):
    def __init__(self, width=MODEL_DIM, max_h=4, max_w=64):
        super().__init__()
        blocks = []
        incoming = 1
        for outgoing, stride in [(32, 2), (64, 2), (128, 2), (width, (2, 1))]:
            blocks.extend([
                nn.Conv2d(incoming, outgoing, 3, stride=stride, padding=1, bias=False),
                nn.BatchNorm2d(outgoing), nn.GELU(),
            ])
            incoming = outgoing
        self.conv = nn.Sequential(*blocks)
        self.row_pos = nn.Parameter(torch.randn(1, max_h, 1, width) * 0.02)
        self.col_pos = nn.Parameter(torch.randn(1, 1, max_w, width) * 0.02)
        layer = nn.TransformerEncoderLayer(
            d_model=width, nhead=4, dim_feedforward=width * 3,
            dropout=0.1, batch_first=True, norm_first=True,
        )
        self.transformer = nn.TransformerEncoder(
            layer, num_layers=1, enable_nested_tensor=False
        )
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
        layer = nn.TransformerDecoderLayer(
            d_model=MODEL_DIM, nhead=4, dim_feedforward=MODEL_DIM * 3,
            dropout=0.1, batch_first=True, norm_first=True,
        )
        self.decoder = nn.TransformerDecoder(layer, num_layers=2)
        self.output = nn.Linear(MODEL_DIM, vocab_size)
        self.position = nn.Embedding(192, MODEL_DIM)
        self.pad_id = pad_id

    def decode_from_memory(self, memory, tokens):
        positions = torch.arange(tokens.shape[1], device=tokens.device).clamp_max(191)
        x = self.embedding(tokens) + self.position(positions)[None, :, :]
        length = tokens.shape[1]
        causal = torch.triu(
            torch.ones(length, length, device=tokens.device, dtype=torch.bool), diagonal=1
        )
        decoded = self.decoder(
            x, memory, tgt_mask=causal, tgt_key_padding_mask=tokens.eq(self.pad_id)
        )
        return self.output(decoded)


def beam_decode(model, images, bos_id, eos_id, beam_width=5, max_steps=120, alpha=0.6):
    """Batched beam search with one encoder pass and GNMT-style length penalty."""
    batch = images.shape[0]
    device = images.device
    memory = model.encoder(images)
    sequences = torch.full((batch, 1, 1), bos_id, dtype=torch.long, device=device)
    scores = torch.zeros((batch, 1), dtype=torch.float32, device=device)
    lengths = torch.zeros((batch, 1), dtype=torch.float32, device=device)
    finished = torch.zeros((batch, 1), dtype=torch.bool, device=device)
    vocab_size = model.output.out_features

    for _ in range(max_steps):
        beams = sequences.shape[1]
        flat_tokens = sequences.reshape(batch * beams, -1)
        expanded_memory = memory[:, None].expand(-1, beams, -1, -1).reshape(
            batch * beams, memory.shape[1], memory.shape[2]
        )
        logits = model.decode_from_memory(expanded_memory, flat_tokens)[:, -1]
        log_probs = torch.log_softmax(logits.float(), dim=-1).reshape(batch, beams, vocab_size)
        log_probs = log_probs.masked_fill(finished[:, :, None], -torch.inf)
        if finished.any():
            eos_column = log_probs[:, :, eos_id]
            log_probs[:, :, eos_id] = torch.where(finished, torch.zeros_like(eos_column), eos_column)

        candidate_scores = scores[:, :, None] + log_probs
        candidate_lengths = lengths[:, :, None] + (~finished[:, :, None]).float()
        penalty = ((5.0 + candidate_lengths) / 6.0).pow(alpha)
        ranking_scores = candidate_scores / penalty
        keep = min(beam_width, beams * vocab_size)
        top_rank, flat_indices = ranking_scores.reshape(batch, -1).topk(keep, dim=1)
        parent = flat_indices // vocab_size
        token = flat_indices % vocab_size
        batch_index = torch.arange(batch, device=device)[:, None]
        sequences = torch.cat((sequences[batch_index, parent], token[:, :, None]), dim=-1)
        scores = candidate_scores.reshape(batch, -1).gather(1, flat_indices)
        lengths = candidate_lengths.expand(-1, -1, vocab_size).reshape(batch, -1).gather(1, flat_indices)
        finished = finished[batch_index, parent] | token.eq(eos_id)
        if bool(finished.all()):
            break

    final_penalty = ((5.0 + lengths) / 6.0).pow(alpha)
    final_ranking = scores / final_penalty
    order = final_ranking.argsort(dim=1, descending=True)
    return sequences.gather(1, order[:, :, None].expand(-1, -1, sequences.shape[-1]))


def normalized_edit(reference, candidate):
    previous = list(range(len(candidate) + 1))
    for i, left in enumerate(reference, 1):
        current = [i]
        for j, right in enumerate(candidate, 1):
            current.append(min(current[-1] + 1, previous[j] + 1,
                               previous[j - 1] + (left != right)))
        previous = current
    return previous[-1]


def main():
    torch.set_num_threads(min(4, __import__("os").cpu_count() or 1))
    checkpoint_path = locate_checkpoint()
    checkpoint = torch.load(checkpoint_path, map_location="cpu", weights_only=False)
    tokens = checkpoint["vocabulary"]
    vocabulary = {token: index for index, token in enumerate(tokens)}
    model = MathOCR(len(tokens), vocabulary[PAD])
    model.load_state_dict(checkpoint["state_dict"])
    model.eval()

    labels_path, images_dir = locate_data()
    pairs = read_pairs(labels_path, images_dir)
    random.Random(SEED).shuffle(pairs)
    test_count = max(1, round(len(pairs) * 0.1))
    valid_count = max(1, round(len(pairs) * 0.1))
    test_pairs = pairs[-test_count:]
    dataset = FormulaDataset(test_pairs, vocabulary)
    loader = DataLoader(dataset, batch_size=16, shuffle=False, num_workers=2, collate_fn=collate)

    stats = {width: {"exact": 0, "edits": 0, "tokens": 0} for width in (1, 3, 5)}
    beam5 = {"top3_any_exact": 0, "top5_any_exact": 0, "top5_unique": 0}
    started = time.time()
    samples = 0
    with torch.inference_mode():
        for images, targets in loader:
            targets_list = targets.tolist()
            for width in (1, 3, 5):
                hypotheses = beam_decode(
                    model, images, vocabulary[BOS], vocabulary[EOS], beam_width=width
                )
                rows = hypotheses.tolist()
                for candidate_rows, target in zip(rows, targets_list):
                    reference_ids = target[1:]
                    if vocabulary[EOS] in reference_ids:
                        reference_ids = reference_ids[:reference_ids.index(vocabulary[EOS])]
                    reference = [tokens[index] for index in reference_ids]
                    candidates = []
                    for candidate_row in candidate_rows:
                        candidate_ids = candidate_row[1:]
                        if vocabulary[EOS] in candidate_ids:
                            candidate_ids = candidate_ids[:candidate_ids.index(vocabulary[EOS])]
                        candidates.append([tokens[index] for index in candidate_ids])
                    candidate = candidates[0]
                    stats[width]["exact"] += candidate == reference
                    stats[width]["edits"] += normalized_edit(reference, candidate)
                    stats[width]["tokens"] += len(reference)
                    if width == 5:
                        beam5["top3_any_exact"] += any(item == reference for item in candidates[:3])
                        beam5["top5_any_exact"] += any(item == reference for item in candidates[:5])
                        beam5["top5_unique"] += len({tuple(item) for item in candidates[:5]})
            samples += len(targets_list)

    report = {
        "model_source": "bayazidhs/swordnote-realmath-ocr-stage170",
        "dataset": "valmirmacario/realmath-transcription-subset",
        "split": "same seed 1702026 random expression split; no writer IDs",
        "test_pairs": samples,
        "beam_alpha": 0.6,
        "max_steps": 120,
        "elapsed_seconds": time.time() - started,
        "metrics": {
            str(width): {
                "exact_match": values["exact"] / max(1, samples),
                "token_error_rate": values["edits"] / max(1, values["tokens"]),
            }
            for width, values in stats.items()
        },
        "beam5_alternatives": {
            "top3_exact_recall": beam5["top3_any_exact"] / max(1, samples),
            "top5_exact_recall": beam5["top5_any_exact"] / max(1, samples),
            "mean_unique_hypotheses": beam5["top5_unique"] / max(1, samples),
        },
        "caveat": "This measures only the existing RealMath test split; it is not writer-disjoint or a canvas-stroke benchmark.",
    }
    output = Path("/kaggle/working/swordnote-realmath-beam-stage172")
    output.mkdir(parents=True, exist_ok=True)
    (output / "beam-metrics.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2), flush=True)


if __name__ == "__main__":
    main()
