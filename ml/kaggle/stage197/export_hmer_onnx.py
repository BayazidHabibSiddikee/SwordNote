"""Export and compare the Stage 197 checkpoint for offline app inference.

This packages existing weights only; it never trains or updates the model.
Run after downloading the Stage 197 Kaggle checkpoint.
"""

from __future__ import annotations

import argparse
import json
import os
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
    args = parser.parse_args()

    checkpoint = torch.load(args.checkpoint, map_location="cpu", weights_only=False)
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
