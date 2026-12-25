#!/usr/bin/env python3
"""Validate and aggregate private SwordNote ink reports locally, without training.

The stdout summary contains counts/metrics only, not raw ink, transcripts,
candidates, writer/sample identifiers, or file paths. Never upload inputs.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
from dataclasses import dataclass
import json
import math
from pathlib import Path
from statistics import median

from ink_training_manifest import (
    PROMPTS, exact_keys, identifier, integer, read_batch, require,
    unique_keys, valid_label, writer_split,
)

MAX_REPORT_BYTES = 16 * 1024 * 1024
MAX_TOTAL_BYTES = 64 * 1024 * 1024
MAX_FILES = 128
MAX_EDIT_CELLS = 25_000_000
LANGUAGES = {"en": "latin", "bn": "bangla"}
SPLITS = ("train", "validation", "test")
FIXED_KIND = "swordnote-private-ink-baseline"
PAIR_KIND = "swordnote-private-ink-paired-baseline"
PAIR_BUILD = "SwordNote stage77; google_mlkit_digital_ink_recognition 1.0.3"
FIXED_MODE = "fixed-320x180"
NOTEBOOK_MODE = "notebook-padded"
COMMON = {
    "version", "kind", "engine", "modality", "offlineAttestation",
    "writerId", "unsupportedSamples", "sampleCount",
}
RESULT_FIELDS = {
    "sampleId", "promptId", "script", "modelLanguage", "reference",
    "candidates", "elapsedMs", "measured", "exactFirst", "exactTopFive",
    "codePointEdits", "referenceCodePoints",
}


@dataclass
class Budget:
    byte_count: int = 0
    cells: int = 0

    def add_bytes(self, n: int) -> None:
        self.byte_count += n
        require(self.byte_count <= MAX_TOTAL_BYTES, "Input exceeds aggregate byte limit.")

    def add_cells(self, n: int) -> None:
        self.cells += n
        require(self.cells <= MAX_EDIT_CELLS, "Recognition text exceeds scoring work limit.")


def code_point_edits(reference: str, candidate: str, budget: Budget) -> int:
    """Exact Levenshtein distance, Unicode code points, no normalization."""
    budget.add_cells(len(reference) * len(candidate))
    row = list(range(len(reference) + 1))
    for j, char in enumerate(candidate, 1):
        next_row = [j]
        for i, expected in enumerate(reference, 1):
            next_row.append(min(next_row[-1] + 1, row[i] + 1,
                                row[i - 1] + (expected != char)))
        row = next_row
    return row[-1]


def candidate_valid(value: object) -> bool:
    if not isinstance(value, str) or not value.strip():
        return False
    try:
        return len(value.encode("utf-16-le")) // 2 <= 12000
    except UnicodeEncodeError:
        return False


def same_value(actual: object, expected: object) -> bool:
    return type(actual) is type(expected) and actual == expected


def bounded_number(value: object, low: float, high: float) -> bool:
    return type(value) in (int, float) and low <= value <= high and math.isfinite(value)


@dataclass(frozen=True)
class Attempt:
    writer: str
    sample: str
    prompt: str
    script: str
    language: str
    reference: str
    elapsed_ms: int
    measured: bool
    exact_first: bool | None
    exact_top_five: bool | None
    edits: int | None

    @property
    def identity(self) -> tuple:
        return self.writer, self.sample, self.prompt, self.script, self.language, self.reference

    @property
    def split(self) -> str:
        return writer_split(self.writer)


@dataclass(frozen=True)
class Pair:
    fixed: Attempt
    notebook: Attempt
    notebook_first: bool
    width: float
    height: float

    @property
    def comparable(self) -> bool:
        return self.fixed.measured and self.notebook.measured


@dataclass(frozen=True)
class Report:
    writer: str
    sample_count: int
    unsupported: int
    fixed: tuple[Attempt, ...] = ()
    pairs: tuple[Pair, ...] = ()


def parse_attempt(row: object, writer: str, budget: Budget, *, paired: bool) -> Attempt:
    fields = RESULT_FIELDS | ({"writingWidth", "writingHeight"} if paired else set())
    require(exact_keys(row, fields), "Invalid recognition result fields.")
    require(identifier(row["sampleId"]) and isinstance(row["promptId"], str)
            and row["promptId"] in PROMPTS and isinstance(row["modelLanguage"], str)
            and row["modelLanguage"] in LANGUAGES
            and row["script"] == LANGUAGES[row["modelLanguage"]]
            and valid_label(row["reference"]), "Invalid sample, language or label.")
    candidates = row["candidates"]
    require(isinstance(candidates, list) and len(candidates) <= 5
            and all(candidate_valid(c) for c in candidates)
            and len(set(candidates)) == len(candidates), "Invalid candidate list.")
    require(integer(row["elapsedMs"]) and 0 <= row["elapsedMs"] <= 86_400_000,
            "Invalid recognition elapsed time.")
    reference = row["reference"]
    measured = bool(candidates)
    first = candidates[0] == reference if measured else None
    top_five = reference in candidates if measured else None
    edits = code_point_edits(reference, candidates[0], budget) if measured else None
    require(same_value(row["measured"], measured)
            and same_value(row["exactFirst"], first)
            and same_value(row["exactTopFive"], top_five)
            and same_value(row["codePointEdits"], edits)
            and same_value(row["referenceCodePoints"], len(reference)),
            "Reported scores disagree with exact candidate transcription.")
    return Attempt(writer, row["sampleId"], row["promptId"], row["script"],
                   row["modelLanguage"], reference, row["elapsedMs"],
                   measured, first, top_five, edits)


def parse_pair(row: object, writer: str, budget: Budget) -> Pair:
    require(exact_keys(row, {"sampleId", "modelLanguage", "order", "comparable",
                             "fixed", "notebook"}), "Invalid paired result fields.")
    require(row["order"] in ([FIXED_MODE, NOTEBOOK_MODE], [NOTEBOOK_MODE, FIXED_MODE]),
            "Invalid writing-area run order.")
    fixed = parse_attempt(row["fixed"], writer, budget, paired=True)
    notebook = parse_attempt(row["notebook"], writer, budget, paired=True)
    require(fixed.identity == notebook.identity
            and row["sampleId"] == fixed.sample and row["modelLanguage"] == fixed.language
            and same_value(row["comparable"], fixed.measured and notebook.measured),
            "Pair identities, language or availability disagree.")
    f, n = row["fixed"], row["notebook"]
    require(bounded_number(f["writingWidth"], 320, 320)
            and bounded_number(f["writingHeight"], 180, 180)
            and bounded_number(n["writingWidth"], 48, 368)
            and bounded_number(n["writingHeight"], 48, 228),
            "Invalid fixed or notebook writing area.")
    return Pair(fixed, notebook, row["order"][0] == NOTEBOOK_MODE,
                n["writingWidth"], n["writingHeight"])


def read_report(path: Path, budget: Budget | None = None) -> Report:
    budget = budget or Budget()
    with path.open("rb") as f:
        data_bytes = f.read(MAX_REPORT_BYTES + 1)
    require(0 < len(data_bytes) <= MAX_REPORT_BYTES, "Empty or oversized recognition report.")
    budget.add_bytes(len(data_bytes))
    def reject_constant(_value):
        raise ValueError("Nonfinite JSON value.")
    data = json.loads(data_bytes.decode("utf-8"), object_pairs_hook=unique_keys,
                      parse_constant=reject_constant)
    require(isinstance(data, dict), "Report must be a JSON object.")
    kind = data.get("kind")
    require(kind in (FIXED_KIND, PAIR_KIND), "Unsupported report kind.")
    paired = kind == PAIR_KIND
    require(exact_keys(data, COMMON | ({"build", "notebookPadding", "pairs"} if paired
                                      else {"results"})), "Invalid report fields.")
    require(same_value(data["version"], 1) and data["engine"] == "ML Kit Digital Ink"
            and data["modality"] == "touchscreen-strokes"
            and data["offlineAttestation"] == "self-reported-before-measurement"
            and identifier(data["writerId"]) and integer(data["sampleCount"])
            and integer(data["unsupportedSamples"])
            and 1 <= data["sampleCount"] <= 20
            and 0 <= data["unsupportedSamples"] < data["sampleCount"],
            "Invalid report version, engine, offline attestation or counts.")
    if paired:
        require(data["build"] == PAIR_BUILD and bounded_number(data["notebookPadding"], 24, 24),
                "Unsupported paired benchmark build or padding.")
    entries = data["pairs"] if paired else data["results"]
    require(isinstance(entries, list) and 1 <= len(entries) <=
            data["sampleCount"] - data["unsupportedSamples"], "Invalid result count.")
    writer = data["writerId"]
    parsed = tuple(parse_pair(row, writer, budget) if paired else
                   parse_attempt(row, writer, budget, paired=False) for row in entries)
    ids = [p.fixed.sample if paired else p.sample for p in parsed]
    require(len(set(ids)) == len(ids), "Duplicate sample within a report.")
    return Report(writer, data["sampleCount"], data["unsupportedSamples"],
                  () if paired else parsed, parsed if paired else ())


def raw_index(paths: list[Path], budget: Budget) -> dict:
    """Optional private raw-batch linkage. Does not prove model replay occurred."""
    require(len(paths) <= MAX_FILES, "Too many raw batch files.")
    index = {}
    for path in paths:
        budget.add_bytes(path.stat().st_size)
        batch = read_batch(path)
        for sample in batch["samples"]:
            require(sample["id"] not in index, "Duplicate sample across raw batches.")
            index[sample["id"]] = (batch, sample)
    return index


def verify_raw_link(report: Report, index: dict) -> None:
    attempts = report.fixed or tuple(p.fixed for p in report.pairs)
    first_batch = None
    for attempt in attempts:
        require(attempt.sample in index, "Report sample is absent from the supplied raw batches.")
        batch, sample = index[attempt.sample]
        if first_batch is None:
            first_batch = batch
        require(batch is first_batch and batch["writerId"] == report.writer
                and sample["promptId"] == attempt.prompt and sample["script"] == attempt.script
                and sample["transcription"] == attempt.reference,
                "Raw batch identity, script or reference mismatch.")
    require(report.sample_count == len(first_batch["samples"])
            and report.unsupported == sum(s["script"] in ("mixed", "unknown")
                                          for s in first_batch["samples"]),
            "Raw batch counts disagree.")
    for lang in {a.language for a in attempts}:
        expected = [s["id"] for s in first_batch["samples"] if s["script"] == LANGUAGES[lang]]
        observed = [a.sample for a in attempts if a.language == lang]
        require(observed == expected, "Report omits, adds or reorders samples in a measured lane.")
        if report.pairs:
            for i, pair in enumerate(p for p in report.pairs if p.fixed.language == lang):
                require(pair.notebook_first == bool(i % 2), "Pair order differs from the raw lane.")
                sample = index[pair.fixed.sample][1]
                points = [point for stroke in sample["strokes"] for point in stroke]
                xs, ys = [p[0] for p in points], [p[1] for p in points]
                require(math.isclose(pair.width, max(xs) - min(xs) + 48, abs_tol=1e-9)
                        and math.isclose(pair.height, max(ys) - min(ys) + 48, abs_tol=1e-9),
                        "Notebook writing area disagrees with supplied raw ink.")


def attempt_summary(attempts: list[Attempt]) -> dict:
    usable = [a for a in attempts if a.measured]
    exact_first = sum(a.exact_first is True for a in usable)
    exact_top_five = sum(a.exact_top_five is True for a in usable)
    reference_points = sum(len(a.reference) for a in usable)
    edits = sum(a.edits for a in usable)
    per_writer = defaultdict(list)
    for attempt in usable:
        per_writer[attempt.writer].append(attempt)
    def macro(field):
        return (sum(sum(getattr(a, field) is True for a in rows) / len(rows)
                    for rows in per_writer.values()) / len(per_writer)
                if per_writer else None)
    return {
        "writerCodes": len({a.writer for a in attempts}),
        "usableWriterCodes": len({a.writer for a in usable}),
        "attempts": len(attempts), "usable": len(usable),
        "unavailable": len(attempts) - len(usable),
        "exactFirst": exact_first, "exactTopFive": exact_top_five,
        "exactFirstRateUsable": exact_first / len(usable) if usable else None,
        "exactTopFiveRateUsable": exact_top_five / len(usable) if usable else None,
        "meanWriterExactFirstRateUsable": macro("exact_first"),
        "meanWriterExactTopFiveRateUsable": macro("exact_top_five"),
        "codePointEditsUsable": edits, "referenceCodePointsUsable": reference_points,
        "codePointErrorRateUsable": edits / reference_points if reference_points else None,
        "medianElapsedMsUsable": median(a.elapsed_ms for a in usable) if usable else None,
    }


def pair_summary(pairs: list[Pair]) -> dict:
    comparable = [p for p in pairs if p.comparable]
    gain = lambda field: sum(not getattr(p.fixed, field) and getattr(p.notebook, field)
                             for p in comparable)
    loss = lambda field: sum(getattr(p.fixed, field) and not getattr(p.notebook, field)
                             for p in comparable)
    refs = sum(len(p.fixed.reference) for p in comparable)
    fixed_edits = sum(p.fixed.edits for p in comparable)
    notebook_edits = sum(p.notebook.edits for p in comparable)
    per_writer = defaultdict(list)
    for p in comparable:
        per_writer[p.fixed.writer].append(p)
    macro_delta = (sum(sum(int(p.notebook.exact_first) - int(p.fixed.exact_first) for p in rows) / len(rows)
                       for rows in per_writer.values()) / len(per_writer) if per_writer else None)
    def order_summary(notebook_first):
        selected = [p for p in comparable if p.notebook_first == notebook_first]
        return {
            "comparable": len(selected),
            "exactFirstGains": sum(not p.fixed.exact_first and p.notebook.exact_first for p in selected),
            "exactFirstLosses": sum(p.fixed.exact_first and not p.notebook.exact_first for p in selected),
        }
    return {
        "writerCodes": len({p.fixed.writer for p in pairs}),
        "comparableWriterCodes": len({p.fixed.writer for p in comparable}),
        "pairs": len(pairs), "comparable": len(comparable),
        "fixedOnlyUsable": sum(p.fixed.measured and not p.notebook.measured for p in pairs),
        "notebookOnlyUsable": sum(p.notebook.measured and not p.fixed.measured for p in pairs),
        "bothUnavailable": sum(not p.fixed.measured and not p.notebook.measured for p in pairs),
        "exactFirstGains": gain("exact_first"), "exactFirstLosses": loss("exact_first"),
        "exactTopFiveGains": gain("exact_top_five"), "exactTopFiveLosses": loss("exact_top_five"),
        "fixedCodePointEditsComparable": fixed_edits,
        "notebookCodePointEditsComparable": notebook_edits,
        "referenceCodePointsComparable": refs,
        "notebookMinusFixedCodePointErrorRate": (notebook_edits - fixed_edits) / refs if refs else None,
        "fixedFirst": sum(not p.notebook_first for p in pairs),
        "notebookFirst": sum(p.notebook_first for p in pairs),
        "meanWriterNotebookMinusFixedExactFirstRateComparable": macro_delta,
        "byOrder": {"fixedFirst": order_summary(False), "notebookFirst": order_summary(True)},
    }


def by_language_and_split(entries: list, key, split_key, summary) -> dict:
    return {
        lang: {"all": summary([v for v in entries if key(v) == lang]),
               "byWriterSplit": {
                   split: summary([v for v in entries if key(v) == lang and split_key(v) == split])
                   for split in SPLITS
               }}
        for lang in LANGUAGES
    }


def summarize(report_paths: list[Path], raw_paths: list[Path] | None = None) -> dict:
    require(1 <= len(report_paths) <= MAX_FILES, "Supply 1–128 private recognition reports.")
    budget = Budget()
    index = raw_index(raw_paths, budget) if raw_paths else None
    reports = [read_report(path, budget) for path in report_paths]
    legacy, pairs = [], []
    identities = {}
    seen = set()
    for report in reports:
        if index is not None:
            verify_raw_link(report, index)
        attempts = report.fixed or tuple(p.fixed for p in report.pairs)
        for a in attempts:
            require(a.sample not in identities or identities[a.sample] == a.identity,
                    "Conflicting writer, language or reference for one sample ID.")
            identities[a.sample] = a.identity
            key = (a.sample, "legacy-fixed" if report.fixed else "paired")
            require(key not in seen, "Duplicate measurement for one sample and cohort.")
            seen.add(key)
        legacy.extend(report.fixed)
        pairs.extend(report.pairs)
    paired_fixed = [p.fixed for p in pairs]
    paired_notebook = [p.notebook for p in pairs]
    cohorts = {name: by_language_and_split(values, lambda a: a.language,
                                          lambda a: a.split, attempt_summary)
               for name, values in (("legacyFixed", legacy),
                                    ("pairedFixed", paired_fixed),
                                    ("pairedNotebook", paired_notebook))}
    all_attempts = legacy + paired_fixed + paired_notebook
    coverage = {}
    for lang in LANGUAGES:
        counts = {split: len({a.writer for a in all_attempts
                             if a.language == lang and a.split == split})
                  for split in SPLITS}
        coverage[lang] = {
            "writerCodesBySplit": counts,
            "allSplitsRepresented": all(counts.values()),
            "usableWriterCodesBySplit": {
                split: len({a.writer for a in all_attempts
                            if a.language == lang and a.split == split and a.measured})
                for split in SPLITS
            },
        }
    return {
        "version": 1, "kind": "swordnote-private-ink-aggregate-summary",
        "reports": len(reports), "uniqueReportedSamples": len(identities),
        "writerCodes": len({a.writer for a in all_attempts}),
        "rawBatchLinkageChecked": index is not None,
        "rawLinkedReportedSamples": len(identities) if index is not None else None,
        "splitMethod": "sha256-writer-v1",
        "cohorts": cohorts,
        "pairedComparison": by_language_and_split(pairs, lambda p: p.fixed.language,
                                                  lambda p: p.fixed.split, pair_summary),
        "coverage": coverage, "trainingReadinessEstablished": False,
        "notice": (
            "Counts are writer codes, not verified independent people. Reports cannot establish "
            "consent, native model provenance, representative accuracy or training readiness. "
            "Legacy fixed reports contain no model revision; do not combine cohorts. "
            "Optional raw linkage checks labels and geometry, not actual replay. All metrics "
            "are descriptive; no significance test or worksheet-routing score is inferred."
        ),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", nargs="+", type=Path)
    parser.add_argument("--raw", type=Path, action="append", default=[],
                        help="Optionally link every report to its original private raw batch; repeat.")
    args = parser.parse_args()
    try:
        summary = summarize(args.reports, args.raw)
    except (OSError, UnicodeError, json.JSONDecodeError, RecursionError, TypeError, OverflowError):
        parser.exit(2, "Validation failed: unreadable or malformed private input.\n")
    except ValueError as error:
        # All validator ValueErrors use static messages. Do not print private
        # filenames, labels or individual measurement records.
        parser.exit(2, f"Validation failed: {error}\n")
    print(json.dumps(summary, indent=2, ensure_ascii=False, allow_nan=False))


if __name__ == "__main__":
    main()
