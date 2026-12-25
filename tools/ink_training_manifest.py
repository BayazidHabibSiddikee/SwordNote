#!/usr/bin/env python3
"""Validate private raw-stroke exports and assign whole writers to data splits.

This script never trains, uploads, moves, or modifies sample files.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
from collections import Counter
from pathlib import Path

MAX_BYTES = 8 * 1024 * 1024
ID = re.compile(r"[0-9a-f]{32}\Z")
SCRIPTS = {"latin", "bangla", "mixed", "unknown"}
PROMPTS = {
    "weight", "ohm", "quadratic", "decimal", "fraction", "energy",
    "bangla-fraction", "bangla-decimal", "bangla-words", "mixed",
}
CONSENT = "adult-self-authored-local-export-v1"
CONTROL = re.compile(r"[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def unique_keys(pairs: list[tuple]) -> dict:
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate JSON key.")
        result[key] = value
    return result


def integer(value: object) -> bool:
    return type(value) is int


def exact_keys(value: object, keys: set[str]) -> bool:
    return isinstance(value, dict) and set(value) == keys


def identifier(value: object) -> bool:
    return isinstance(value, str) and ID.fullmatch(value) is not None


def valid_label(value: object) -> bool:
    if not isinstance(value, str) or not value.strip() or CONTROL.search(value):
        return False
    try:
        return len(value.encode("utf-16-le")) // 2 <= 256
    except UnicodeEncodeError:
        return False


def coordinate(value: object, maximum: int) -> bool:
    return type(value) in (int, float) and 0 <= value <= maximum and math.isfinite(value)


def read_batch(path: Path) -> dict:
    with path.open("rb") as f:
        raw = f.read(MAX_BYTES + 1)
    require(0 < len(raw) <= MAX_BYTES, "Empty or oversized file.")
    return validate_batch(json.loads(raw, object_pairs_hook=unique_keys))


def validate_batch(data: object) -> dict:
    """Validate an already decoded private Stage 74 batch without changing it."""
    require(exact_keys(data, {
        "version", "kind", "modality", "canvasWidth", "canvasHeight", "consent",
        "writerId", "samples",
    }), "Invalid batch fields.")
    require(integer(data["version"]) and data["version"] == 1
            and data["kind"] == "swordnote-ink-training"
            and data["modality"] == "touchscreen-strokes"
            and integer(data["canvasWidth"]) and data["canvasWidth"] == 320
            and integer(data["canvasHeight"]) and data["canvasHeight"] == 180
            and data["consent"] == CONSENT and identifier(data["writerId"]),
            "Invalid batch metadata.")
    samples = data["samples"]
    require(isinstance(samples, list) and 1 <= len(samples) <= 20,
            "Invalid sample count.")
    seen: set[str] = set()
    total = 0
    for sample in samples:
        require(exact_keys(sample, {
            "id", "promptId", "script", "transcription", "strokes",
        }), "Invalid sample fields.")
        require(identifier(sample["id"]) and sample["id"] not in seen,
                "Invalid or duplicate sample ID.")
        seen.add(sample["id"])
        require(isinstance(sample["script"], str) and sample["script"] in SCRIPTS
                and isinstance(sample["promptId"], str) and sample["promptId"] in PROMPTS
                and valid_label(sample["transcription"]), "Invalid label, prompt or script.")
        strokes = sample["strokes"]
        require(isinstance(strokes, list) and 1 <= len(strokes) <= 100,
                "Invalid stroke count.")
        count, previous = 0, None
        for stroke in strokes:
            require(isinstance(stroke, list) and bool(stroke), "Empty or invalid stroke.")
            count += len(stroke)
            total += len(stroke)
            require(count <= 5000 and total <= 50000, "Too many points.")
            for point in stroke:
                require(isinstance(point, list) and len(point) == 3, "Invalid point.")
                x, y, t = point
                require(coordinate(x, 320) and coordinate(y, 180)
                        and integer(t) and 0 <= t <= 600000
                        and (t == 0 if previous is None else t >= previous),
                        "Invalid coordinate or relative time.")
                previous = t
    return data


def writer_split(writer_id: str) -> str:
    require(identifier(writer_id), "Invalid writer code.")
    # Fixed versioned hash; never split individual strokes or samples.
    bucket = int.from_bytes(hashlib.sha256(
        ("swordnote-writer-split-v1:" + writer_id).encode("ascii")
    ).digest()[:8], "big") % 100
    return "train" if bucket < 80 else "validation" if bucket < 90 else "test"


def manifest(paths: list[Path]) -> dict:
    require(bool(paths), "Supply at least one private batch.")
    writers: dict[str, str] = {}
    samples = set()
    counts: Counter[str] = Counter()
    scripts: dict[str, Counter[str]] = {
        split: Counter() for split in ("train", "validation", "test")
    }
    for path in paths:
        batch = read_batch(path)
        writer = batch["writerId"]
        split = writers.setdefault(writer, writer_split(writer))
        for sample in batch["samples"]:
            require(sample["id"] not in samples,
                    "Duplicate sample across files; pass a single copy of each sample.")
            samples.add(sample["id"])
            counts[split] += 1
            scripts[split][sample["script"]] += 1
    writer_counts = Counter(writers.values())
    splits = {
        s: {"writers": writer_counts[s], "samples": counts[s],
            "scripts": dict(sorted(scripts[s].items()))}
        for s in ("train", "validation", "test")
    }
    return {
        "kind": "swordnote-ink-manifest-summary",
        "version": 1,
        "samples": len(samples),
        "writers": len(writers),
        "splitMethod": "sha256-writer-v1",
        "splits": splits,
        "allSplitsNonempty": all(v["writers"] > 0 for v in splits.values()),
        "notice": "Self-attested consent and writer codes are not independently verified. Nonempty splits alone do not establish sufficient data or accuracy.",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="+", type=Path)
    args = parser.parse_args()
    try:
        print(json.dumps(manifest(args.files), indent=2, ensure_ascii=False))
    except (OSError, ValueError, TypeError, OverflowError) as error:
        parser.exit(2, f"Validation failed: {error}\n")


if __name__ == "__main__":
    main()
