"""Convert the trained checkpoint into split ONNX encoder/decoder graphs.

This is packaging and inference verification only; it does not train or update
weights. Run after the Kaggle checkpoint has been downloaded.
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

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "kaggle"))
from realmath_ocr_train import MathOCR  # noqa: E402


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
        # int32 is the portable input type exposed by flutter_onnxruntime on
        # Web. Cast inside the graph before the embedding lookup.
        tokens = tokens.to(dtype=torch.int64)
        positions = torch.arange(tokens.shape[1], device=tokens.device).clamp_max(191)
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


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--checkpoint",
        type=Path,
        default=ROOT / "ml" / "artifacts" / "realmath-hmer-v1.pt",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=ROOT / "ml" / "artifacts" / "realmath-hmer-v1-onnx",
    )
    args = parser.parse_args()
    checkpoint = torch.load(args.checkpoint, map_location="cpu", weights_only=False)
    vocabulary = checkpoint["vocabulary"]
    ids = {token: index for index, token in enumerate(vocabulary)}
    model = MathOCR(len(vocabulary), ids["<pad>"]).eval()
    model.load_state_dict(checkpoint["state_dict"])
    encoder = EncoderGraph(model).eval()
    decoder = DecoderGraph(model).eval()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    encoder_path = args.output_dir / "encoder.onnx"
    decoder_path = args.output_dir / "decoder.onnx"
    dummy_image = torch.zeros((1, 1, 64, 512), dtype=torch.float32)
    dummy_memory = torch.zeros((1, 256, 128), dtype=torch.float32)
    dummy_tokens = torch.tensor([[ids["<bos>"], ids["<unk>"], ids["<eos>"]]], dtype=torch.int32)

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
            {1: torch.export.Dim("token_count", min=1, max=192)},
        ),
    )
    # Embed the small decoder weights in its ONNX file. Flutter assets and the
    # PWA service worker can then load one file per session without relying on
    # external tensor-data sidecars.
    decoder_model = onnx.load(decoder_path, load_external_data=True)
    onnx.save_model(decoder_model, decoder_path, save_as_external_data=False)
    decoder_data = decoder_path.with_name(f"{decoder_path.name}.data")
    if decoder_data.exists():
        os.remove(decoder_data)
    for path in (encoder_path, decoder_path):
        onnx.checker.check_model(onnx.load(path))

    encoder_session = ort.InferenceSession(str(encoder_path), providers=["CPUExecutionProvider"])
    decoder_session = ort.InferenceSession(str(decoder_path), providers=["CPUExecutionProvider"])
    max_errors = []
    with torch.inference_mode():
        for token_count in (1, 3, 12):
            image = torch.rand((1, 1, 64, 512), dtype=torch.float32)
            tokens = torch.randint(0, len(vocabulary), (1, token_count), dtype=torch.int32)
            expected_memory = encoder(image).numpy()
            actual_memory = encoder_session.run(["memory"], {"image": image.numpy()})[0]
            expected_logits = decoder(torch.from_numpy(actual_memory), tokens.to(dtype=torch.int64)).numpy()
            actual_logits = decoder_session.run(
                ["logits"], {"memory": actual_memory, "tokens": tokens.numpy()}
            )[0]
            max_errors.append(float(np.max(np.abs(expected_memory - actual_memory))))
            max_errors.append(float(np.max(np.abs(expected_logits - actual_logits))))

    if max(max_errors) > 2e-3:
        raise RuntimeError(f"ONNX/PyTorch parity error exceeds tolerance: {max(max_errors)}")
    (args.output_dir / "vocabulary.json").write_text(
        json.dumps({"tokens": vocabulary, "input_height": 64, "input_width": 512}, indent=2),
        encoding="utf-8",
    )
    print(
        json.dumps(
            {
                "encoder_bytes": encoder_path.stat().st_size,
                "decoder_bytes": decoder_path.stat().st_size,
                "max_abs_parity_error": max(max_errors),
                "tested_token_lengths": [1, 3, 12],
                "vocabulary_size": len(vocabulary),
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
