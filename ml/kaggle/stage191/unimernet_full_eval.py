"""Evaluate the public UniMERNet-tiny checkpoint on the full fixed RealMath test split.

Runs only on Kaggle. No source samples or individual predictions are written
to the kernel output; only aggregate metrics and model hashes are retained.
"""

from __future__ import annotations

import hashlib
import importlib.util
import json
import random
import subprocess
import sys
import time
from types import ModuleType
from pathlib import Path

import torch
from PIL import Image


SEED = 1702026
REPO_COMMIT = "5a2c80d96b1d2dba447ff18d873e5fb73ba03c35"
MODEL_ID = "wanderkid/unimernet_tiny"
MODEL_REVISION = "3f09ac4b1cd583be47ea20a7d7daef839473028a"
LIMIT = None


def normalized(value: str) -> str:
    return "".join(value.split())


def edit_distance(left: str, right: str) -> int:
    previous = list(range(len(right) + 1))
    for i, a in enumerate(left, 1):
        current = [i]
        for j, b in enumerate(right, 1):
            current.append(min(current[-1] + 1, previous[j] + 1, previous[j - 1] + (a != b)))
        previous = current
    return previous[-1]


def install_runtime(root: Path) -> Path:
    repo = root / "UniMERNet"
    subprocess.run(
        ["git", "clone", "--filter=blob:none", "https://github.com/opendatalab/UniMERNet.git", str(repo)],
        check=True,
    )
    subprocess.run(
        [
            sys.executable,
            "-m",
            "pip",
            "install",
            "--quiet",
            "--no-deps",
            "--only-binary=:all:",
            "albumentations==1.4.24",
            "rapidfuzz==3.14.3",
            "timm==0.9.16",
        ],
        check=True,
    )
    subprocess.run(
        [sys.executable, "-m", "pip", "install", "--quiet", "webdataset==0.2.86"],
        check=True,
    )
    subprocess.run(["git", "-C", str(repo), "checkout", REPO_COMMIT], check=True)
    # UniMERNet pins transformers 4.42/tokenizers 0.19, which lacks a Python
    # 3.13 wheel. Keep Kaggle's newer prebuilt pair instead of building Rust.
    subprocess.run(
        [sys.executable, "-m", "pip", "install", "--quiet", "--no-deps", "-e", str(repo)],
        check=True,
    )
    subprocess.run(
        [
            sys.executable,
            "-m",
            "pip",
            "install",
            "--quiet",
            "--only-binary=:all:",
            "transformers==4.49.0",
        ],
        check=True,
    )
    required = {
        "omegaconf": "omegaconf",
        "iopath": "iopath",
        "cv2": "opencv-python-headless",
        "evaluate": "evaluate",
        "ftfy": "ftfy",
    }
    missing = [package for module, package in required.items() if importlib.util.find_spec(module) is None]
    if missing:
        subprocess.run(
            [sys.executable, "-m", "pip", "install", "--quiet", "--only-binary=:all:", *missing],
            check=True,
        )
    return repo


def locate_data() -> tuple[Path, Path]:
    for labels in Path("/kaggle/input").rglob("labels.txt"):
        images = labels.parent / "images"
        if images.is_dir():
            return labels, images
    raise FileNotFoundError("RealMath labels.txt/images were not found in Kaggle input")


def read_pairs(labels_path: Path, images_dir: Path):
    pairs = []
    with labels_path.open(encoding="utf-8") as stream:
        for line_no, row in enumerate(stream, 1):
            filename, sep, target = row.rstrip("\n\r").partition("\t")
            image = images_dir / Path(filename).name
            if not sep or not filename or not target or not image.is_file():
                raise ValueError(f"Malformed or missing RealMath row {line_no}")
            pairs.append((image, normalized(target)))
    random.Random(SEED).shuffle(pairs)
    test_count = max(1, round(len(pairs) * 0.1))
    test_pairs = pairs[-test_count:]
    if LIMIT is not None:
        test_pairs = test_pairs[:LIMIT]
    return test_pairs, len(pairs), test_count


def config_text(model_dir: Path, model_path: Path) -> str:
    return f"""model:
  arch: unimernet
  model_type: unimernet
  model_config:
    model_name: {model_dir}
    max_seq_len: 256
  load_pretrained: True
  pretrained: {model_path}
  tokenizer_config:
    path: {model_dir}
datasets:
  formula_rec_eval:
    vis_processor:
      eval:
        name: formula_image_eval
        image_size: [192, 672]
run:
  runner: runner_iter
  task: unimernet_train
  batch_size_train: 1
  batch_size_eval: 1
  num_workers: 0
  iters_per_inner_epoch: 1
  max_iters: 1
  seed: 42
  output_dir: /kaggle/working/unimernet-screen
  evaluate: True
  test_splits: [eval]
  device: cpu
  world_size: 1
  dist_url: env://
  distributed: False
  generate_cfg:
    temperature: 0.0
"""


def install_inference_only_fairscale_shim() -> None:
    """FairScale's checkpoint wrapper is training-only for this eval run."""
    try:
        import fairscale.nn.checkpoint.checkpoint_activations  # noqa: F401
        return
    except ModuleNotFoundError:
        pass

    fairscale = ModuleType("fairscale")
    fairscale.__path__ = []
    nn = ModuleType("fairscale.nn")
    nn.__path__ = []
    checkpoint = ModuleType("fairscale.nn.checkpoint")
    checkpoint.__path__ = []
    activations = ModuleType("fairscale.nn.checkpoint.checkpoint_activations")
    activations.checkpoint_wrapper = lambda module, *args, **kwargs: module
    sys.modules.update(
        {
            "fairscale": fairscale,
            "fairscale.nn": nn,
            "fairscale.nn.checkpoint": checkpoint,
            "fairscale.nn.checkpoint.checkpoint_activations": activations,
        }
    )


def force_eager_attention() -> None:
    """UniMERNet's custom MBart decoder predates Transformers SDPA support."""
    from transformers.modeling_utils import PreTrainedModel

    original = PreTrainedModel._autoset_attn_implementation.__func__

    def select_eager(cls, config, *args, **kwargs):
        # The custom MBart decoder does not declare SDPA support, but the
        # Transformers 4.49 initializer auto-selects SDPA before the custom
        # class can fall back to its own manual attention implementation.
        # Mark the setting explicit before HF's normal validation/dispatch.
        config._attn_implementation_internal = "eager"
        for name in getattr(config, "sub_configs", {}):
            sub_config = getattr(config, name, None)
            if sub_config is not None:
                sub_config._attn_implementation_internal = "eager"
        return original(cls, config, *args, **kwargs)

    PreTrainedModel._autoset_attn_implementation = classmethod(select_eager)


def main() -> None:
    started = time.monotonic()
    torch.set_num_threads(min(4, torch.get_num_threads()))
    repo = install_runtime(Path("/tmp"))
    sys.path.insert(0, str(repo))
    install_inference_only_fairscale_shim()
    force_eager_attention()
    from huggingface_hub import snapshot_download
    from unimernet.common.config import Config
    import unimernet.tasks as tasks
    from unimernet.processors import load_processor

    model_dir = Path(
        snapshot_download(
            repo_id=MODEL_ID,
            revision=MODEL_REVISION,
            allow_patterns=[
                "config.json", "preprocessor_config.json", "tokenizer.json",
                "tokenizer_config.json", "unimernet_tiny.pth",
            ],
        )
    )
    model_path = model_dir / "unimernet_tiny.pth"
    checksum = hashlib.sha256()
    with model_path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(chunk)
    digest = checksum.hexdigest()
    yaml_path = Path("/kaggle/working/unimernet-screen.yaml")
    yaml_path.write_text(config_text(model_dir, model_path), encoding="utf-8")
    cfg = Config(argparse_namespace(yaml_path))
    task = tasks.setup_task(cfg)
    model = task.build_model(cfg).to("cpu").eval()
    processor = load_processor("formula_image_eval", cfg.config.datasets.formula_rec_eval.vis_processor.eval)

    labels, images_dir = locate_data()
    pairs, total_pairs, test_count = read_pairs(labels, images_dir)
    exact = 0
    edit_total = 0
    chars_total = 0
    inference_seconds = 0.0
    with torch.inference_mode():
        for index, (path, target) in enumerate(pairs, 1):
            image = Image.open(path).convert("RGB")
            tensor = processor(image).unsqueeze(0)
            before = time.monotonic()
            prediction = model.generate({"image": tensor})["pred_str"][0]
            inference_seconds += time.monotonic() - before
            predicted = normalized(prediction)
            exact += predicted == target
            edit_total += edit_distance(predicted, target)
            chars_total += len(target)
            if index % 32 == 0:
                print(json.dumps({"completed": index, "total": len(pairs)}), flush=True)

    metrics = {
        "model": MODEL_ID,
        "model_revision": MODEL_REVISION,
        "model_sha256": digest,
        "runtime_commit": REPO_COMMIT,
        "dataset_license": "RealMath transcription subset; CC BY 4.0 attribution required",
        "dataset_pairs": total_pairs,
        "fixed_random_test_split_pairs": test_count,
        "evaluated_pairs": len(pairs),
        "selection": "full Stage 170 seeded test split",
        "device": "cpu",
        "exact_match": exact / max(1, len(pairs)),
        "character_error_rate": edit_total / max(1, chars_total),
        "mean_inference_seconds": inference_seconds / max(1, len(pairs)),
        "elapsed_seconds": time.monotonic() - started,
        "caveat": "Full random expression split, but the dataset has no writer IDs; this is not a writer-disjoint or canvas-stroke accuracy result.",
    }
    output = Path("/kaggle/working/metrics.json")
    output.write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    print(json.dumps(metrics, indent=2), flush=True)


def argparse_namespace(path: Path):
    from argparse import Namespace

    return Namespace(cfg_path=str(path), options=None)


if __name__ == "__main__":
    main()
