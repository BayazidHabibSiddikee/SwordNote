#!/usr/bin/env python3
"""Prepare or verify a private, offline SwordNote digital-ink dataset package.

No real samples are bundled, no model is trained, and nothing is uploaded.
Only explicit input files are read. A new private ZIP requires an explicit
destination outside any Git working tree; existing files are never replaced.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import tempfile
import zipfile

from ink_training_manifest import (
    CONSENT, MAX_BYTES, exact_keys, identifier, integer, read_batch,
    require, unique_keys, validate_batch, writer_split,
)

VERSION = 1
KIND = "swordnote-private-ink-dataset"
SPLITS = ("train", "validation", "test")
LANES = ("latin", "bangla")
EXCLUDED = ("mixed", "unknown")
MAX_FILES = 128
MAX_INPUT_BYTES = 64 * 1024 * 1024
MAX_PACKAGE_BYTES = 96 * 1024 * 1024
MAX_POINTS = 1_000_000
MAX_ROWS = MAX_FILES * 20
BLANK_ID, UNKNOWN_ID = 0, 1
SAMPLE_KEYS = {"id", "promptId", "script", "transcription", "strokes"}
ROW_KEYS = SAMPLE_KEYS | {"writerId", "labelIds"}
DATA_FILES = tuple(f"{split}.jsonl" for split in SPLITS) + ("vocabulary.json",)
MEMBERS = ("manifest.json",) + DATA_FILES
NOTICE = (
    "Private raw strokes and exact labels; writer codes and consent are self-attested. "
    "Nonempty splits or vocabulary coverage do not prove independent writers, accuracy, "
    "representativeness, consent, or training readiness. No model has been trained."
)


def canonical(value: object) -> bytes:
    return json.dumps(value, ensure_ascii=False, sort_keys=True,
                      separators=(",", ":"), allow_nan=False).encode("utf-8") + b"\n"


def decode(raw: bytes):
    def reject_constant(_value):
        raise ValueError("Nonfinite JSON is not allowed.")
    return json.loads(raw.decode("utf-8"), object_pairs_hook=unique_keys,
                      parse_constant=reject_constant)


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def point_count(row: dict) -> int:
    return sum(len(stroke) for stroke in row["strokes"])


def ink_fingerprint(row: dict) -> str:
    # Same numeric coordinate, e.g. 1 versus 1.0 or minus zero, is identical.
    # Stroke boundaries and relative timestamps are part of the fingerprint.
    data = [[[float(x) or 0.0, float(y) or 0.0, t] for x, y, t in stroke]
            for stroke in row["strokes"]]
    return digest(canonical(data))


def sort_key(row: dict) -> tuple:
    return (row["writerId"], row["id"])


def collect(paths: list[Path]) -> tuple[dict[str, list[dict]], dict]:
    require(1 <= len(paths) <= MAX_FILES, "Supply 1–128 private raw batch files.")
    rows = {s: [] for s in SPLITS}
    excluded = {s: {script: 0 for script in EXCLUDED} for s in SPLITS}
    seen, fingerprints = set(), {}
    total_bytes = 0
    points = 0
    for path in paths:
        size = path.stat().st_size
        total_bytes += size
        require(0 < size <= MAX_BYTES and total_bytes <= MAX_INPUT_BYTES,
                "Private source file or total input exceeds its byte limit.")
        batch = read_batch(path)
        writer = batch["writerId"]
        split = writer_split(writer)
        for sample in batch["samples"]:
            require(sample["id"] not in seen, "Duplicate sample ID across source batches.")
            seen.add(sample["id"])
            points += point_count(sample)
            require(len(seen) <= MAX_ROWS and points <= MAX_POINTS,
                    "Private dataset exceeds sample or point limit.")
            if sample["script"] in EXCLUDED:
                excluded[split][sample["script"]] += 1
                continue
            # Original practice prompt metadata never becomes the label.
            # Geometry, timestamps and reviewed transcription are untouched.
            row = {**sample, "writerId": writer}
            fp = ink_fingerprint(row)
            require(fp not in fingerprints or fingerprints[fp] == split,
                    "Identical ink appears across writer splits; review the duplicates.")
            fingerprints[fp] = split
            rows[split].append(row)
    require(any(rows.values()), "No eligible Latin or Bangla samples; keep mixed/unknown for review.")
    for split in SPLITS:
        rows[split].sort(key=sort_key)
    return rows, excluded


def vocabulary(train: list[dict]) -> dict:
    # Each lane uses only its training writers' exact Unicode code points.
    # No NFKC, digit transliteration, whitespace cleanup or held-out symbols.
    return {
        "version": VERSION, "encoding": "unicode-code-point-v1",
        "blankId": BLANK_ID, "unknownId": UNKNOWN_ID,
        "lanes": {
            lane: [ord(char) for char in sorted({
                c for row in train if row["script"] == lane
                for c in row["transcription"]
            })]
            for lane in LANES
        },
    }


def token_map(vocab: dict) -> dict[str, dict[int, int]]:
    return {lane: {cp: i + 2 for i, cp in enumerate(vocab["lanes"][lane])}
            for lane in LANES}


def encode_labels(rows: dict[str, list[dict]], vocab: dict) -> dict[str, list[dict]]:
    maps = token_map(vocab)
    return {
        split: [{**row, "labelIds": [maps[row["script"]].get(ord(c), UNKNOWN_ID)
                                    for c in row["transcription"]]}
                for row in records]
        for split, records in rows.items()
    }


def record_stats(records: list[dict]) -> dict:
    return {
        lane: {
            "writerCodes": len({row["writerId"] for row in records if row["script"] == lane}),
            "samples": sum(row["script"] == lane for row in records),
            "points": sum(point_count(row) for row in records if row["script"] == lane),
            "labelCodePoints": sum(len(row["labelIds"]) for row in records if row["script"] == lane),
            "unknownLabelCodePoints": sum(row["labelIds"].count(UNKNOWN_ID) for row in records
                                          if row["script"] == lane),
        } for lane in LANES
    }


def make_summary(rows: dict[str, list[dict]], excluded: dict, vocab: dict) -> dict:
    stats = {split: record_stats(records) for split, records in rows.items()}
    counts = {
        "eligibleSamples": sum(len(records) for records in rows.values()),
        "eligibleWriterCodes": len({row["writerId"] for records in rows.values() for row in records}),
        "excludedSourceSamples": sum(sum(v.values()) for v in excluded.values()),
        "excludedByWriterSplit": excluded,
        "byWriterSplit": stats,
        "trainVocabularySize": {lane: len(vocab["lanes"][lane]) for lane in LANES},
        "allSplitsRepresentedByLane": {
            lane: all(stats[split][lane]["writerCodes"] > 0 for split in SPLITS)
            for lane in LANES
        },
        "trainingReadinessEstablished": False,
    }
    return counts


def file_payloads(rows: dict[str, list[dict]], vocab: dict) -> dict[str, bytes]:
    return {
        **{f"{split}.jsonl": b"".join(canonical(row) for row in rows[split])
           for split in SPLITS},
        "vocabulary.json": canonical(vocab),
    }


def make_manifest(rows: dict[str, list[dict]], excluded: dict, vocab: dict,
                  files: dict[str, bytes]) -> dict:
    return {
        "kind": KIND, "version": VERSION, "modality": "touchscreen-strokes",
        "sourceKind": "swordnote-ink-training", "sourceVersion": 1,
        "consent": CONSENT, "canvasWidth": 320, "canvasHeight": 180,
        "splitMethod": "sha256-writer-v1", "labelEncoding": "unicode-code-point-v1",
        "inputFeatureFormat": "ordered-strokes-x-y-relative-ms-v1",
        "privacy": "private-not-encrypted", "summary": make_summary(rows, excluded, vocab),
        "files": {name: {"bytes": len(raw), "sha256": digest(raw)}
                  for name, raw in files.items()},
        "notice": NOTICE,
    }


def safe_output(path: Path) -> Path:
    require(path.suffix == ".zip", "Choose an explicit new .zip destination.")
    parent = path.parent.resolve(strict=True)
    require(parent.is_dir(), "Output parent must be an existing directory.")
    # Also reject a symlinked directory which resolves inside a checkout.
    repository = Path(__file__).resolve().parents[1]
    require(not parent.is_relative_to(repository)
            and not any((d / ".git").is_file() or (d / ".git" / "HEAD").is_file()
                        for d in (parent, *parent.parents)),
            "Choose a private destination outside Git working trees.")
    output = parent / path.name
    require(not os.path.lexists(output), "Output already exists; choose a new file.")
    return output


def write_zip(path: Path, payloads: dict[str, bytes]) -> None:
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_STORED, allowZip64=False) as archive:
        for name in MEMBERS:
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100600 << 16
            info.compress_type = zipfile.ZIP_STORED
            archive.writestr(info, payloads[name])


def prepare(paths: list[Path], output_path: Path) -> dict:
    output = safe_output(output_path)
    raw_rows, excluded = collect(paths)
    vocab = vocabulary(raw_rows["train"])
    rows = encode_labels(raw_rows, vocab)
    files = file_payloads(rows, vocab)
    manifest = make_manifest(rows, excluded, vocab, files)
    payloads = {"manifest.json": canonical(manifest), **files}
    require(sum(map(len, payloads.values())) <= MAX_PACKAGE_BYTES,
            "Private dataset package exceeds its byte limit.")
    # Stage to same filesystem with restricted permissions. Verify before
    # publishing using an atomic no-clobber hard link, never replace an
    # existing destination (even if it appears while preparing).
    fd, temp_name = tempfile.mkstemp(prefix=".swordnote-private-", suffix=".zip",
                                     dir=output.parent)
    os.close(fd)
    temp = Path(temp_name)
    try:
        write_zip(temp, payloads)
        with temp.open("rb") as f:
            os.fsync(f.fileno())
        summary = verify(temp)
        os.link(temp, output)
    finally:
        temp.unlink(missing_ok=True)
    return summary


def read_package(path: Path) -> dict[str, bytes]:
    require(0 < path.stat().st_size <= MAX_PACKAGE_BYTES + 65536,
            "Empty or oversized private package.")
    with zipfile.ZipFile(path, "r") as archive:
        infos = archive.infolist()
        require(tuple(info.filename for info in infos) == MEMBERS,
                "Unexpected, duplicate, missing or reordered package member.")
        require(all(info.compress_type == zipfile.ZIP_STORED
                    and info.file_size == info.compress_size and not info.flag_bits & 1
                    and not info.is_dir() for info in infos)
                and sum(info.file_size for info in infos) <= MAX_PACKAGE_BYTES,
                "Invalid or oversized archive members.")
        return {info.filename: archive.read(info) for info in infos}


def validate_excluded(value: object) -> dict:
    require(exact_keys(value, set(SPLITS)), "Invalid excluded-input split counts.")
    for counts in value.values():
        require(exact_keys(counts, set(EXCLUDED)) and
                all(integer(n) and 0 <= n <= MAX_ROWS for n in counts.values()),
                "Invalid excluded-input script counts.")
    require(sum(sum(counts.values()) for counts in value.values()) <= MAX_ROWS,
            "Too many excluded input samples.")
    return value


def validate_dataset_rows(files: dict[str, bytes]) -> dict[str, list[dict]]:
    rows = {split: [] for split in SPLITS}
    seen, fingerprints = set(), {}
    points = 0
    for split in SPLITS:
        raw = files[f"{split}.jsonl"]
        lines = raw.split(b"\n")
        require(lines[-1] == b"", "Invalid JSONL line termination.")
        for line in lines[:-1]:
            row = decode(line + b"\n")
            require(exact_keys(row, ROW_KEYS) and identifier(row["writerId"])
                    and row["script"] in LANES and isinstance(row["labelIds"], list),
                    "Invalid dataset row fields.")
            # Reuse the original Stage 74 schema, consent and bounds.
            sample = {key: row[key] for key in SAMPLE_KEYS}
            validate_batch({
                "version": 1, "kind": "swordnote-ink-training", "modality": "touchscreen-strokes",
                "canvasWidth": 320, "canvasHeight": 180, "consent": CONSENT,
                "writerId": row["writerId"], "samples": [sample],
            })
            require(row["id"] not in seen and writer_split(row["writerId"]) == split,
                    "Duplicate dataset ID or incorrect writer split.")
            require(all(integer(x) and x >= UNKNOWN_ID for x in row["labelIds"])
                    and len(row["labelIds"]) == len(row["transcription"]),
                    "Invalid encoded label sequence.")
            seen.add(row["id"])
            points += point_count(row)
            require(len(seen) <= MAX_ROWS and points <= MAX_POINTS,
                    "Private dataset exceeds sample or point limit.")
            fp = ink_fingerprint(row)
            require(fp not in fingerprints or fingerprints[fp] == split,
                    "Identical ink appears across writer splits.")
            fingerprints[fp] = split
            rows[split].append(row)
        require(rows[split] == sorted(rows[split], key=sort_key),
                "Dataset rows must use stable writer/sample order.")
    require(any(rows.values()), "Package contains no eligible samples.")
    return rows


def verify(path: Path) -> dict:
    payloads = read_package(path)
    files = {name: payloads[name] for name in DATA_FILES}
    manifest = decode(payloads["manifest.json"])
    require(isinstance(manifest, dict) and isinstance(manifest.get("summary"), dict),
            "Invalid private dataset manifest.")
    excluded = validate_excluded(manifest["summary"].get("excludedByWriterSplit"))
    # Hash equality verifies byte integrity, but never authenticity/consent.
    require(manifest.get("files") == {name: {"bytes": len(raw), "sha256": digest(raw)}
                                     for name, raw in files.items()},
            "Package member checksum or size mismatch.")
    rows = validate_dataset_rows(files)
    require(sum(len(records) for records in rows.values())
            + sum(sum(v.values()) for v in excluded.values()) <= MAX_ROWS,
            "Package source sample count exceeds limits.")
    # Compute the vocabulary again solely from training rows. The package must
    # reproduce the exact canonical encoding; no held-out token can leak in.
    expected_vocab = vocabulary(rows["train"])
    require(files["vocabulary.json"] == canonical(expected_vocab),
            "Vocabulary disagrees with training-only code points.")
    expected_rows = encode_labels(rows, expected_vocab)
    require(files == file_payloads(expected_rows, expected_vocab),
            "Row encoding is not canonical or label IDs disagree.")
    expected_manifest = make_manifest(expected_rows, excluded, expected_vocab, files)
    require(payloads["manifest.json"] == canonical(expected_manifest),
            "Manifest metadata or derived counts disagree.")
    return expected_manifest["summary"]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    command = parser.add_subparsers(dest="command", required=True)
    p = command.add_parser("prepare", help="Write an explicitly named new private ZIP.")
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("files", nargs="+", type=Path)
    v = command.add_parser("verify", help="Verify a private ZIP without extracting or writing it.")
    v.add_argument("package", type=Path)
    args = parser.parse_args()
    try:
        summary = (prepare(args.files, args.output) if args.command == "prepare"
                   else verify(args.package))
    except FileExistsError:
        parser.exit(2, "Validation failed: output already exists; no replacement was made.\n")
    except (OSError, UnicodeError, json.JSONDecodeError, RecursionError, TypeError,
            OverflowError, zipfile.BadZipFile, zipfile.LargeZipFile, RuntimeError):
        parser.exit(2, "Validation failed: private input or destination unavailable or malformed.\n")
    except ValueError as error:
        parser.exit(2, f"Validation failed: {error}\n")
    print(json.dumps({"kind": "swordnote-private-ink-package-summary", "version": VERSION,
                      "summary": summary, "notice": NOTICE}, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()
