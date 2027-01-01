"""Export the Stage 198 checkpoint to the app's split ONNX format.

This Kaggle-only job packages a completed checkpoint and verifies numerical
parity. It does not train or fine-tune weights.
"""

from __future__ import annotations

import hashlib
import importlib.util
import json
import os
import subprocess
import sys
from pathlib import Path

required_packages = {
    "onnx": "onnx",
    "onnxruntime": "onnxruntime",
    "onnxscript": "onnxscript",
}
missing_packages = [
    package
    for module, package in required_packages.items()
    if importlib.util.find_spec(module) is None
]
if missing_packages:
    subprocess.check_call(
        [sys.executable, "-m", "pip", "install", *missing_packages]
    )

import onnx
import onnxruntime as ort
import torch
from torch import nn


MODEL_DIM = 256
INPUT_HEIGHT = 96
INPUT_WIDTH = 768
MAX_TOKENS = 190


class ConvEncoder(nn.Module):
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
            d_model=width,
            nhead=4,
            dim_feedforward=width * 3,
            dropout=0.1,
            batch_first=True,
            norm_first=True,
        )
        self.transformer = nn.TransformerEncoder(
            layer, num_layers=3, enable_nested_tensor=False
        )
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
            d_model=MODEL_DIM,
            nhead=4,
            dim_feedforward=MODEL_DIM * 3,
            dropout=0.1,
            batch_first=True,
            norm_first=True,
        )
        self.decoder = nn.TransformerDecoder(layer, num_layers=3)
        self.output = nn.Linear(MODEL_DIM, vocab_size)
        self.position = nn.Embedding(256, MODEL_DIM)
        self.pad_id = pad_id

    def decode(self, memory, tokens):
        positions = torch.arange(tokens.shape[1], device=tokens.device).clamp_max(255)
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


class EncoderGraph(nn.Module):
    def __init__(self, model):
        super().__init__()
        self.encoder = model.encoder

    def forward(self, image):
        return self.encoder(image)


class DecoderGraph(nn.Module):
    def __init__(self, model):
        super().__init__()
        self.model = model

    def forward(self, memory, tokens):
        return self.model.decode(memory, tokens.to(dtype=torch.int64))


def locate_checkpoint() -> Path:
    root = Path("/kaggle/input")
    matches = sorted(root.rglob("model.pt"))
    if not matches:
        raise FileNotFoundError("Stage 198 model.pt is missing from Kaggle inputs")
    for path in matches:
        try:
            candidate = torch.load(path, map_location="cpu", weights_only=True)
        except Exception:
            continue
        if "state_dict" in candidate and "vocabulary" in candidate:
            return path
    raise FileNotFoundError("No compatible Stage 198 checkpoint was found")


def main() -> None:
    source = locate_checkpoint()
    checkpoint = torch.load(source, map_location="cpu", weights_only=True)
    vocabulary = checkpoint["vocabulary"]
    token_ids = {token: index for index, token in enumerate(vocabulary)}
    required = {"<pad>", "<bos>", "<eos>", "<unk>"}
    if not required.issubset(token_ids):
        raise ValueError("Stage 198 vocabulary is incomplete")

    model = MathOCR(len(vocabulary), token_ids["<pad>"]).eval()
    model.load_state_dict(checkpoint["state_dict"])
    encoder = EncoderGraph(model).eval()
    decoder = DecoderGraph(model).eval()
    output = Path("/kaggle/working/swordnote-realmath-hmer-stage198-onnx")
    output.mkdir(parents=True, exist_ok=True)
    encoder_path = output / "encoder.onnx"
    decoder_path = output / "decoder.onnx"
    image = torch.zeros((1, 1, INPUT_HEIGHT, INPUT_WIDTH), dtype=torch.float32)
    memory = torch.zeros((1, 6 * 96, MODEL_DIM), dtype=torch.float32)
    tokens = torch.tensor(
        [[token_ids["<bos>"], token_ids["<unk>"], token_ids["<eos>"]]],
        dtype=torch.int32,
    )

    torch.onnx.export(
        encoder,
        (image,),
        encoder_path,
        input_names=["image"],
        output_names=["memory"],
        opset_version=18,
        dynamo=False,
    )
    torch.onnx.export(
        decoder,
        (memory, tokens),
        decoder_path,
        input_names=["memory", "tokens"],
        output_names=["logits"],
        opset_version=18,
        dynamo=True,
        dynamic_shapes=(None, {1: torch.export.Dim("token_count", min=1, max=192)}),
    )

    decoder_model = onnx.load(decoder_path, load_external_data=True)
    onnx.save_model(decoder_model, decoder_path, save_as_external_data=False)
    sidecar = decoder_path.with_name(f"{decoder_path.name}.data")
    if sidecar.exists():
        sidecar.unlink()
    for path in (encoder_path, decoder_path):
        onnx.checker.check_model(onnx.load(path))

    encoder_session = ort.InferenceSession(
        str(encoder_path), providers=["CPUExecutionProvider"]
    )
    decoder_session = ort.InferenceSession(
        str(decoder_path), providers=["CPUExecutionProvider"]
    )
    errors = []
    with torch.inference_mode():
        for count in (1, 3, 12):
            sample_image = torch.rand((1, 1, INPUT_HEIGHT, INPUT_WIDTH))
            sample_tokens = torch.randint(0, len(vocabulary), (1, count), dtype=torch.int32)
            expected_memory = encoder(sample_image).numpy()
            actual_memory = encoder_session.run(
                ["memory"], {"image": sample_image.numpy()}
            )[0]
            expected_logits = decoder(
                torch.from_numpy(actual_memory), sample_tokens
            ).numpy()
            actual_logits = decoder_session.run(
                ["logits"],
                {"memory": actual_memory, "tokens": sample_tokens.numpy()},
            )[0]
            errors += [
                float(abs(expected_memory - actual_memory).max()),
                float(abs(expected_logits - actual_logits).max()),
            ]
    if max(errors) > 2e-3:
        raise RuntimeError(f"ONNX/PyTorch parity failed: max error {max(errors)}")

    manifest = {
        "tokens": vocabulary,
        "input_height": INPUT_HEIGHT,
        "input_width": INPUT_WIDTH,
        "max_generated_tokens": MAX_TOKENS,
        "training_stage": 198,
        "dataset_license": "CC BY 4.0; attribution required",
    }
    (output / "vocabulary.json").write_text(json.dumps(manifest, indent=2))
    sizes = {path.name: path.stat().st_size for path in output.iterdir() if path.is_file()}
    digest = hashlib.sha256(encoder_path.read_bytes() + decoder_path.read_bytes()).hexdigest()
    report = {
        "stage": 352,
        "source_checkpoint": str(source),
        "source_epoch": int(checkpoint.get("epoch", -1)),
        "vocabulary_size": len(vocabulary),
        "max_abs_parity_error": max(errors),
        "tested_token_lengths": [1, 3, 12],
        "onnx_sha256_combined": digest,
        "files": sizes,
        "training_performed": False,
    }
    (output / "export_metrics.json").write_text(json.dumps(report, indent=2))
    print(json.dumps(report, indent=2), flush=True)


if __name__ == "__main__":
    main()
