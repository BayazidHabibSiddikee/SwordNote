"""Export and compare the Stage 197 checkpoint for offline app inference.

This packages existing weights only; it never trains or updates the model.
Run after downloading the Stage 197 Kaggle checkpoint.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path

import numpy as np
import onnx
import onnxruntime as ort
import torch
from torch import nn

ROOT = Path(__file__).resolve().parents[3]
STAGE_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(STAGE_DIR))
# The training module imports torch_xla only when this is set. Export uses CPU
# graphs and must not request a TPU session.
os.environ["SWORDNOTE_USE_TPU"] = "0"
from realmath_hmer_capacity_train import MathOCR  # noqa: E402


HEIGHT = 96
MAX_WIDTH = 768
MAX_TOKENS = 190
MODEL_DIM = 256


class EncoderGraph(nn.Module):
    def __init__(self, model: MathOCR):
        super().__init__()
        self.encoder = model.encoder

    def forward(self, image):
        return self.encoder(image)


class DecoderGraph(nn.Module):
    def __init__(self, model: MathOCR):
        super().__init__()
        self.embedding = model.embedding
        self.decoder = model.decoder
        self.output = model.output
        self.position = model.position
        self.pad_id = model.pad_id

    def forward(self, memory, tokens):
        tokens = tokens.to(dtype=torch.int64)
        positions = torch.arange(tokens.shape[1], device=tokens.device).clamp_max(
            MAX_TOKENS - 1
        )
        x = self.embedding(tokens) + self.position(positions)[None, :, :]
        length = tokens.shape[1]
        causal = torch.triu(
            torch.ones(length, length, device=tokens.device, dtype=torch.bool),
            diagonal=1,
        )
        decoded = self.decoder(
            x,
            memory,
            tgt_mask=causal,
            tgt_key_padding_mask=tokens.eq(self.pad_id),
            tgt_is_causal=True,
        )
        return self.output(decoded)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--checkpoint",
        type=Path,
        default=ROOT / "ml" / "artifacts" / "realmath-hmer-stage197" / "model.pt",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=ROOT / "ml" / "artifacts" / "realmath-hmer-v3-onnx",
    )
    parser.add_argument(
        "--metrics",
        type=Path,
        help="Optional metrics.json produced beside the checkpoint.",
    )
    args = parser.parse_args()

    checkpoint = torch.load(args.checkpoint, map_location="cpu", weights_only=True)
    if checkpoint.get("height") != HEIGHT or checkpoint.get("max_width") != MAX_WIDTH:
        raise ValueError("Checkpoint dimensions do not match the Stage 197 exporter.")
    vocabulary = checkpoint["vocabulary"]
    token_ids = {token: index for index, token in enumerate(vocabulary)}
    required_tokens = {"<pad>", "<bos>", "<eos>", "<unk>"}
    if not required_tokens.issubset(token_ids):
        raise ValueError("Checkpoint vocabulary is missing required special tokens.")

    model = MathOCR(len(vocabulary), token_ids["<pad>"]).cpu().eval()
    model.load_state_dict(checkpoint["state_dict"])
    encoder = EncoderGraph(model).eval()
    decoder = DecoderGraph(model).eval()

    args.output_dir.mkdir(parents=True, exist_ok=True)
    encoder_path = args.output_dir / "encoder.onnx"
    decoder_path = args.output_dir / "decoder.onnx"
    dummy_image = torch.zeros((1, 1, HEIGHT, MAX_WIDTH), dtype=torch.float32)
    dummy_memory = torch.zeros((1, 576, MODEL_DIM), dtype=torch.float32)
    dummy_tokens = torch.tensor(
        [[token_ids["<bos>"], token_ids["<unk>"], token_ids["<eos>"]]],
        dtype=torch.int32,
    )

    torch.onnx.export(
        encoder,
        (dummy_image,),
        encoder_path,
        input_names=["image"],
        output_names=["memory"],
        opset_version=18,
        dynamo=False,
    )
    torch.onnx.export(
        decoder,
        (dummy_memory, dummy_tokens),
        decoder_path,
        input_names=["memory", "tokens"],
        output_names=["logits"],
        opset_version=18,
        dynamo=True,
        dynamic_shapes=(
            None,
            {1: torch.export.Dim("token_count", min=1, max=MAX_TOKENS)},
        ),
    )

    decoder_model = onnx.load(decoder_path, load_external_data=True)
    onnx.save_model(decoder_model, decoder_path, save_as_external_data=False)
    decoder_data = decoder_path.with_name(f"{decoder_path.name}.data")
    if decoder_data.exists():
        decoder_data.unlink()
    onnx.checker.check_model(onnx.load(encoder_path))
    onnx.checker.check_model(onnx.load(decoder_path))

    encoder_session = ort.InferenceSession(
        str(encoder_path), providers=["CPUExecutionProvider"]
    )
    decoder_session = ort.InferenceSession(
        str(decoder_path), providers=["CPUExecutionProvider"]
    )
    parity_errors = []
    with torch.inference_mode():
        actual_memory = encoder_session.run(
            ["memory"], {"image": dummy_image.numpy()}
        )[0]
        expected_memory = encoder(dummy_image).numpy()
        parity_errors.append(float(np.max(np.abs(expected_memory - actual_memory))))
        for token_count in (1, 3, 12, 64, MAX_TOKENS):
            tokens = torch.full(
                (1, token_count), token_ids["<unk>"], dtype=torch.int32
            )
            tokens[:, 0] = token_ids["<bos>"]
            expected_logits = decoder(
                torch.from_numpy(actual_memory), tokens
            ).numpy()
            actual_logits = decoder_session.run(
                ["logits"],
                {"memory": actual_memory, "tokens": tokens.numpy()},
            )[0]
            parity_errors.append(
                float(np.max(np.abs(expected_logits - actual_logits)))
            )

    max_error = max(parity_errors)
    if max_error > 2e-3:
        raise RuntimeError(f"ONNX/PyTorch parity error exceeds tolerance: {max_error}")
    (args.output_dir / "vocabulary.json").write_text(
        json.dumps(
            {
                "tokens": vocabulary,
                "input_height": HEIGHT,
                "input_width": MAX_WIDTH,
                "max_generated_tokens": MAX_TOKENS,
            },
            indent=2,
        ),
        encoding="utf-8",
    )
    packaged_checkpoint = args.output_dir / "model.pt"
    shutil.copy2(args.checkpoint, packaged_checkpoint)
    metrics_path = args.metrics or args.checkpoint.with_name("metrics.json")
    if args.metrics is not None and not metrics_path.is_file():
        raise FileNotFoundError(f"Metrics file not found: {metrics_path}")
    metrics = (
        json.loads(metrics_path.read_text(encoding="utf-8"))
        if metrics_path.is_file()
        else None
    )
    if metrics is not None:
        metrics.setdefault("split_seed", checkpoint.get("seed"))
    if metrics is not None:
        (args.output_dir / "metrics.json").write_text(
            json.dumps(metrics, indent=2), encoding="utf-8"
        )

    def sha256(path: Path) -> str:
        digest = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest()

    def metric_text(key: str, formatter) -> str:
        if metrics is None or key not in metrics:
            return "Not available in the supplied metrics file."
        return formatter(metrics[key])

    def metric_percentage(key: str) -> str:
        return metric_text(key, lambda value: format(float(value), ".2%"))

    def metric_number(key: str) -> str:
        return metric_text(key, lambda value: format(float(value), ".6g"))

    baseline_path = ROOT / "ml" / "artifacts" / "realmath-hmer-v2-metrics.json"
    baseline = (
        json.loads(baseline_path.read_text(encoding="utf-8"))
        if baseline_path.is_file()
        else None
    )
    same_split_keys = (
        "dataset",
        "dataset_pairs",
        "train_pairs",
        "validation_pairs",
        "test_pairs",
        "split_seed",
        "writer_disjoint",
    )
    same_split = (
        metrics is not None
        and baseline is not None
        and all(metrics.get(key) == baseline.get(key) for key in same_split_keys)
    )
    comparison = "Candidate held-out metrics were not available."
    improves_both = None
    if metrics is not None:
        if baseline is None:
            comparison = "No v2 baseline metrics were available for comparison."
        elif same_split:
            candidate_exact = float(metrics["test_exact_match"])
            candidate_error = float(metrics["test_token_error_rate"])
            baseline_exact = float(baseline["test_exact_match"])
            baseline_error = float(baseline["test_token_error_rate"])
            improves_both = (
                candidate_exact > baseline_exact and candidate_error < baseline_error
            )
            if improves_both:
                comparison = (
                    "This candidate improves exact match and token error rate over v2 "
                    "on the same held-out split."
                )
            else:
                comparison = (
                    "This candidate does not improve both exact match and token error "
                    "rate over v2 on the same held-out split."
                )
        else:
            comparison = (
                "Metrics are present, but the dataset split does not match v2; "
                "the comparison is not valid."
            )
    evaluation = {
        "candidate": "Stage 197",
        "baseline": "Bundled Stage 192 v2",
        "same_dataset_split": same_split,
        "candidate_improves_exact_match_and_token_error": improves_both,
        "candidate_test_exact_match": (
            None if metrics is None else metrics.get("test_exact_match")
        ),
        "candidate_test_token_error_rate": (
            None if metrics is None else metrics.get("test_token_error_rate")
        ),
        "baseline_test_exact_match": (
            None if baseline is None else baseline.get("test_exact_match")
        ),
        "baseline_test_token_error_rate": (
            None if baseline is None else baseline.get("test_token_error_rate")
        ),
        "eligible_for_app_promotion": False,
        "promotion_blocker": "Real canvas evaluation is still required.",
    }
    (args.output_dir / "model_evaluation.json").write_text(
        json.dumps(evaluation, indent=2), encoding="utf-8"
    )

    model_card = [
        "# RealMath HMER Stage 197 model card",
        "",
        "## Intended use",
        "",
        "Experimental offline image-to-token candidate for short handwritten",
        "mathematical expressions. Use only as editable review output for",
        "explicitly selected canvas ink. It does not replace source ink,",
        "automatically trigger calculations, read whole pages, or reliably parse",
        "arbitrary two-dimensional mathematical layouts.",
        "",
        "## Training and evaluation",
        "",
        "- Architecture: 96 px image height, 256-wide three-layer Transformer",
        "  encoder and decoder, with a two-dimensional convolutional encoder.",
        "- Training kernel: [SwordNote Stage 197 HMER](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-hmer-stage197).",
        f"- Training variant: {metric_text('training_variant', str)}",
        "- Dataset: RealMath - Transcription Subset, 10,265 expression images.",
        "- Split: 8,213 train / 1,026 validation / 1,026 test, seeded by expression.",
        f"- Split seed: {None if metrics is None else metrics.get('split_seed', 'not recorded')}.",
        "- Writer IDs are unavailable; this split is not writer-disjoint.",
        f"- Best checkpoint epoch: {checkpoint.get('epoch', 'not recorded')}.",
        f"- Best validation loss: {metric_number('best_validation_loss')}.",
        f"- Training device: {metric_text('device', str)}.",
        f"- Held-out exact match: {metric_percentage('test_exact_match')}",
        f"- Held-out token error rate: {metric_percentage('test_token_error_rate')}",
        f"- Same-split comparison with v2: {comparison}",
        "- App promotion eligibility: no; real canvas evaluation is still needed.",
        "",
        "These dataset metrics do not establish accuracy on unseen writers, live",
        "canvas strokes, other scripts, arbitrary formulas, whole pages, or",
        "mathematical correctness. A candidate needs better same-split metrics",
        "and real canvas evaluation before replacing v2 in the app.",
        "",
        "## Data attribution and model terms",
        "",
        "Training data: RealMath - Transcription Subset, by Valmir Macario and",
        "Nics04, licensed CC BY 4.0. Source: [valmirf/realmath](https://github.com/valmirf/realmath).",
        "The checkpoint and derived ONNX files are released under CC BY 4.0.",
        "Attribution to the dataset authors and source is required.",
        "",
        "## Artifact integrity",
        "",
        f"- Packaged checkpoint SHA-256: `{sha256(packaged_checkpoint)}`.",
        f"- Encoder ONNX SHA-256: `{sha256(encoder_path)}`.",
        f"- Decoder ONNX SHA-256: `{sha256(decoder_path)}`.",
        f"- Maximum absolute PyTorch/ONNX parity error: `{max_error:.8g}`.",
        "- Parity checks verify export consistency, not recognition accuracy.",
    ]
    (args.output_dir / "MODEL_CARD.md").write_text(
        "\n".join(model_card) + "\n", encoding="utf-8"
    )
    print(
        json.dumps(
            {
                "encoder_bytes": encoder_path.stat().st_size,
                "decoder_bytes": decoder_path.stat().st_size,
                "max_abs_parity_error": max_error,
                "tested_token_lengths": [1, 3, 12, 64, MAX_TOKENS],
                "vocabulary_size": len(vocabulary),
                "checkpoint_epoch": checkpoint.get("epoch"),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
