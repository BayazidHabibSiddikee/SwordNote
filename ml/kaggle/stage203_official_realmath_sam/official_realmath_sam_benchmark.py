"""Private same-split benchmark of the official RealMath SAM checkpoint."""

from __future__ import annotations

import json
import os
import random
import subprocess
import sys
import time
import urllib.request
from pathlib import Path
from tempfile import TemporaryDirectory

import cv2
import numpy as np
import torch

SEED = 1702026
REPO_COMMIT = "421ad5db4b04aede703ac57388383db6f0aed2df"
REPO_ROOT = f"https://raw.githubusercontent.com/valmirf/realmath/{REPO_COMMIT}"
MEDIA_ROOT = f"https://media.githubusercontent.com/media/valmirf/realmath/{REPO_COMMIT}"
MODEL_REL = "aiboxlab/stm/resources/SAM/models/horizontal/SAM_6975778a33344d945017b5b7ecbc56e8_WordRate-0.9408_ExpRate-0.8222_220.pth"
FILES = [
    "aiboxlab/stm/scripts/SAM/counting_utils.py",
    "aiboxlab/stm/scripts/SAM/dataset.py",
    "aiboxlab/stm/scripts/SAM/utils.py",
    "aiboxlab/stm/scripts/SAM/pipeline_inference.py",
    "aiboxlab/stm/scripts/SAM/models/__init__.py",
    "aiboxlab/stm/scripts/SAM/models/backbone.py",
    "aiboxlab/stm/scripts/SAM/models/counting.py",
    "aiboxlab/stm/scripts/SAM/models/densenet.py",
    "aiboxlab/stm/scripts/SAM/models/decoder/__init__.py",
    "aiboxlab/stm/scripts/SAM/models/decoder/attention.py",
    "aiboxlab/stm/scripts/SAM/models/decoder/decoder_v3.py",
]


def locate_data() -> tuple[Path, Path]:
    root = Path("/kaggle/input/datasets")
    print("Dataset mounts:", [str(p) for p in root.iterdir()], flush=True)
    for labels in root.rglob("labels.txt"):
        images = labels.parent / "images"
        if images.is_dir():
            return labels, images
    raise FileNotFoundError("RealMath labels.txt and images/ not found")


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
    labels_path, images_dir = locate_data()
    pairs: list[tuple[Path, list[str]]] = []
    with labels_path.open(encoding="utf-8") as stream:
        for line_no, row in enumerate(stream, 1):
            filename, sep, target = row.rstrip("\r\n").partition("\t")
            if not sep or not target:
                raise ValueError(f"Malformed label row {line_no}")
            image = images_dir / Path(filename).name
            if not image.is_file():
                raise FileNotFoundError(image)
            pairs.append((image, target.split()))
    if len(pairs) != 10265:
        raise ValueError(f"Expected 10,265 pairs, found {len(pairs)}")
    random.Random(SEED).shuffle(pairs)
    test = pairs[-1026:]

    with TemporaryDirectory(prefix="swordnote-sam-") as temporary:
        repo = Path(temporary)
        # An empty parent initializer keeps unrelated GPL pipeline modules out
        # of this transcription-only private benchmark.
        (repo / "aiboxlab/stm/__init__.py").parent.mkdir(parents=True, exist_ok=True)
        (repo / "aiboxlab/stm/__init__.py").write_text("", encoding="utf-8")
        for relative in FILES:
            destination = repo / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            urllib.request.urlretrieve(f"{REPO_ROOT}/{relative}", destination)
        resources = repo / "aiboxlab/stm/resources/SAM/models/horizontal"
        resources.mkdir(parents=True, exist_ok=True)
        config_path = resources / "config.yaml"
        dict_path = resources / "word_base_hibrida_sam.txt"
        matrix_path = resources / "symbol_statistic_final_sem_teste.pkl"
        checkpoint_path = repo / "SAM.pth"
        urllib.request.urlretrieve(
            f"{REPO_ROOT}/aiboxlab/stm/resources/SAM/models/horizontal/config.yaml", config_path)
        urllib.request.urlretrieve(
            f"{REPO_ROOT}/aiboxlab/stm/resources/SAM/models/horizontal/word_base_hibrida_sam.txt", dict_path)
        urllib.request.urlretrieve(
            f"{MEDIA_ROOT}/aiboxlab/stm/resources/SAM/models/horizontal/symbol_statistic_final_sem_teste.pkl",
            matrix_path)
        urllib.request.urlretrieve(f"{MEDIA_ROOT}/{MODEL_REL}", checkpoint_path)
        sys.path.insert(0, str(repo))

        try:
            import einops  # noqa: F401
        except ImportError:
            subprocess.check_call([sys.executable, "-m", "pip", "install", "--quiet", "einops"])

        from aiboxlab.stm.scripts.SAM.dataset import Words
        from aiboxlab.stm.scripts.SAM.models.backbone import Model
        from aiboxlab.stm.scripts.SAM.pipeline_inference import Make_inference
        from aiboxlab.stm.scripts.SAM.utils import load_checkpoint, load_config

        device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        params = load_config(str(config_path))
        params["device"] = str(device)
        params["matrix_path"] = str(matrix_path)
        words = Words(str(dict_path))
        params["word_path"] = str(dict_path)
        params["counting_decoder"]["out_channel"] = params["word_num"] = len(words)
        params["words"] = words
        params["resize"] = [150, 150]
        params.setdefault("use_label_mask", False)
        model = Model(params).to(device)
        load_checkpoint(model, None, str(checkpoint_path))
        model.eval()

        exact = 0
        edit_total = 0
        token_total = 0
        elapsed = 0.0
        failures = []
        for index, (image_path, reference) in enumerate(test, 1):
            image = cv2.imread(str(image_path), cv2.IMREAD_COLOR)
            if image is None:
                raise OSError(f"Could not read {image_path}")
            started = time.perf_counter()
            prediction = Make_inference([image], model)[0].split()
            elapsed += time.perf_counter() - started
            exact += prediction == reference
            edit_total += edit_distance(reference, prediction)
            token_total += len(reference)
            if prediction != reference and len(failures) < 20:
                failures.append({"reference": " ".join(reference),
                                 "prediction": " ".join(prediction)})
            if index % 50 == 0:
                print(f"evaluated {index}/{len(test)}", flush=True)

    metrics = {
        "stage": 203,
        "candidate": "official RealMath SAM horizontal checkpoint",
        "source_commit": REPO_COMMIT,
        "source_license": "GPL-3.0; private benchmark only",
        "dataset": "RealMath - Transcription Subset",
        "dataset_license": "CC BY 4.0; attribution required",
        "split_seed": SEED,
        "split": "same seeded random expression split as SwordNote Stage 170/197/199",
        "dataset_pairs": len(pairs),
        "test_pairs": len(test),
        "writer_disjoint": False,
        "exact_match": exact / len(test),
        "token_error_rate": edit_total / max(1, token_total),
        "mean_inference_seconds": elapsed / len(test),
        "device": str(device),
        "baseline_stage197_exact_match": 0.5087719298245614,
        "baseline_stage197_token_error_rate": 0.31606495772379545,
        "failures_sample": failures,
        "limitations": [
            "image-to-formula benchmark, not live-canvas stroke accuracy",
            "random expression split; RealMath has no writer IDs",
            "GPL-3.0 model code; no app integration or redistribution in this stage",
            "Python inference only; no target-platform runtime evidence",
        ],
    }
    out = Path("/kaggle/working")
    (out / "metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps(metrics, indent=2), flush=True)


if __name__ == "__main__":
    main()
