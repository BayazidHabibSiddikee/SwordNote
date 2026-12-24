#!/usr/bin/env python3
"""Offline, diagnostic handwriting benchmark. No native accuracy is fabricated."""
import argparse
import json
import math
from pathlib import Path

PROMPTS = (
    ("weight", "F = mg", "Write the weight formula on one line.", "weight/gravity", "49.05 N at m=5 kg, g=9.81 m/s²", False),
    ("work", "W = ½mv²", "Write the net work from rest formula on one line.", "work from rest", "9 J at m=2 kg, v=3 m/s", False),
    ("ohm", "V = IR", "Write Ohm's law, deliberately use a capital I.", "Ohm's law", "6 V at I=2 A, R=3 Ω", False),
    ("quadratic", "y = x² − 1", "Write a quadratic equation on one line.", "mathematical graph", "y=8 at x=3", False),
    ("stacked", "W = ½mv²", "Write the fraction 1 over 2 vertically, then the rest of the equation.", "work from rest (layout stress)", "9 J at m=2 kg, v=3 m/s", False),
    ("wavelength", "v = fλ", "Write the wave equation with Greek lambda. Record unsupported notation honestly.", "wave equation (notation stress)", None, False),
    ("mixed-prose", "F = mg", "Write two prose lines surrounding the weight equation, then select only the equation.", "weight/gravity", "49.05 N at m=5 kg, g=9.81 m/s²", True),
    ("mixed-diagram", "V = IR", "Write a small circuit diagram and another equation beside/above Ohm's law; select only Ohm's law.", "Ohm's law", "6 V at I=2 A, R=3 Ω", True),
)
SCOPES = ("whole-page", "selected-line")
VISUAL_STATES = {"not-attempted", "correct", "wrong-but-valid", "unsupported", "invalid", "not-checked"}

def matrix():
    return [
        {
            "case_id": f"writer-{writer}-{name}",
            "writer_slot": f"writer-{writer}",
            "prompt": prompt,
            "expected_text": expected,
            "expected_model": model,
            "numeric_check": check,
            "scopes": list(SCOPES if mixed else SCOPES[:1]),
        }
        for writer in range(1, 4)
        for name, expected, prompt, model, check, mixed in PROMPTS
    ]

def template():
    return {
        "version": 1,
        "purpose": "diagnostic, not a representative accuracy estimate",
        "runs": [
            {"case_id": case["case_id"], "scope": scope, "status": "pending"}
            for case in matrix()
            for scope in case["scopes"]
        ],
    }

def normalize(text):
    # Narrow, explicit math typography normalization. Do not fold case,
    # remove operators, guess letters/digits, or convert general superscripts.
    text = text.translate(str.maketrans({"−": "-", "×": "*", "÷": "/", "²": "^2", "³": "^3", "½": "1/2"}))
    return "".join(c for c in text if c not in " \t\u00a0")

def line_match(candidate, expected, normalized=False):
    transform = normalize if normalized else (lambda text: text)
    return any(transform(line) == transform(expected) for line in candidate.splitlines())

def validate_native(run):
    required = {"case_id", "scope", "status", "ink_id", "build", "device", "model", "offline", "elapsed_ms", "candidates", "recognition_status", "correction_needed", "visual_check", "visual_evidence"}
    if set(run) != required:
        raise ValueError("Native runs require exactly the documented fields.")
    for key in ("ink_id", "build", "device", "model"):
        if not isinstance(run[key], str) or not run[key].strip() or len(run[key]) > 160:
            raise ValueError(f"Invalid {key}. Use non-identifying metadata.")
    if run["offline"] is not True:
        raise ValueError("Native measurement must be made offline after setup.")
    ms = run["elapsed_ms"]
    if isinstance(ms, bool) or not isinstance(ms, (float, int)) or not math.isfinite(ms) or ms < 0:
        raise ValueError("Elapsed time must be a finite nonnegative number.")
    candidates = run["candidates"]
    if not isinstance(candidates, list) or len(candidates) > 5 or any(not isinstance(c, str) or not c.strip() or len(c) > 12000 for c in candidates) or len(set(candidates)) != len(candidates):
        raise ValueError("Expected at most five distinct, nonempty bounded candidates.")
    status = run["recognition_status"]
    if status not in ("ok", "unavailable", "failed", "no-candidate") or (status == "ok") != bool(candidates):
        raise ValueError("Recognition status and candidates disagree.")
    if run["correction_needed"] is not None and type(run["correction_needed"]) is not bool:
        raise ValueError("Correction status is true, false or null.")
    if not isinstance(run["visual_check"], str) or run["visual_check"] not in VISUAL_STATES:
        raise ValueError("Unknown visual-check status.")
    if not isinstance(run["visual_evidence"], str) or len(run["visual_evidence"]) > 1000:
        raise ValueError("Invalid visual evidence.")
    if run["visual_check"] in {"correct", "wrong-but-valid", "unsupported", "invalid"} and not run["visual_evidence"].strip():
        raise ValueError("A checked visualization needs evidence.")

def score(data):
    if not isinstance(data, dict) or type(data.get("version")) is not int or data["version"] != 1 or not isinstance(data.get("runs"), list):
        raise ValueError("Invalid benchmark version or run list.")
    cases = {c["case_id"]: c for c in matrix()}
    expected_keys = {(c["case_id"], scope) for c in cases.values() for scope in c["scopes"]}
    actual = {}
    for run in data["runs"]:
        if not isinstance(run, dict):
            raise ValueError("Each run must be an object.")
        key = (run.get("case_id"), run.get("scope"))
        if not all(isinstance(value, str) for value in key):
            raise ValueError("Case and scope must be strings.")
        if key not in expected_keys or key in actual:
            raise ValueError(f"Unexpected or duplicate case/scope: {key}")
        if run.get("status") == "pending":
            if set(run) != {"case_id", "scope", "status"}:
                raise ValueError("Pending rows must not carry fabricated measurements.")
        elif run.get("status") == "native":
            validate_native(run)
        else:
            raise ValueError("Only pending or explicitly measured native runs are valid.")
        actual[key] = run

    if actual.keys() != expected_keys:
        raise ValueError("Include all planned rows; use pending for unmeasured rows.")

    measured = []
    for key in sorted(actual):
        run = actual[key]
        if run["status"] == "pending":
            continue
        target = cases[key[0]]["expected_text"]
        candidates = run["candidates"]
        top = candidates[0] if candidates else ""
        measured.append({
            "case_id": key[0], "scope": key[1],
            "top_exact_whole": top == target,
            "top_exact_line": line_match(top, target),
            "top_normalized_line": line_match(top, target, True),
            "retained_exact_line": any(line_match(c, target) for c in candidates),
            "retained_normalized_line": any(line_match(c, target, True) for c in candidates),
            "recognition_status": run["recognition_status"],
            "correction_needed": run["correction_needed"],
            "visual_check": run["visual_check"],
            "elapsed_ms": run["elapsed_ms"],
        })
    scored = {(m["case_id"], m["scope"]): m for m in measured}
    pairs = []
    for c in cases.values():
        if len(c["scopes"]) != 2:
            continue
        keys = [(c["case_id"], scope) for scope in SCOPES]
        if not all(k in scored for k in keys):
            continue
        whole, selected = (actual[k] for k in keys)
        if any(whole[f] != selected[f] for f in ("ink_id", "build", "device", "model")):
            raise ValueError("Paired rows must replay the same ink on the same build/device/model.")
        w, s = (scored[k] for k in keys)
        pairs.append({
            "case_id": c["case_id"],
            "whole_top_normalized": w["top_normalized_line"],
            "selected_top_normalized": s["top_normalized_line"],
            "whole_retained_normalized": w["retained_normalized_line"],
            "selected_retained_normalized": s["retained_normalized_line"],
        })

    def counts(rows):
        if not rows:
            return {"measured": 0, "metrics": None}
        flags = ("top_exact_whole", "top_exact_line", "top_normalized_line", "retained_exact_line", "retained_normalized_line")
        return {
            "measured": len(rows),
            "metrics": {flag: sum(r[flag] for r in rows) for flag in flags},
            "recognition_status": {status: sum(r["recognition_status"] == status for r in rows) for status in ("ok", "unavailable", "failed", "no-candidate")},
            "visual_check": {status: sum(r["visual_check"] == status for r in rows) for status in sorted(VISUAL_STATES)},
            "correction_needed": sum(r["correction_needed"] is True for r in rows),
            "correction_unknown": sum(r["correction_needed"] is None for r in rows),
        }

    return {
        "planned_cases": len(cases),
        "planned_runs": len(expected_keys),
        "native_runs": len(measured),
        "pending_runs": len(expected_keys) - len(measured),
        "by_scope": {scope: counts([r for r in measured if r["scope"] == scope]) for scope in SCOPES},
        "complete_pairs": pairs,
        "paired_changes": None if not pairs else {
            "top_recovered_by_selection": sum(not p["whole_top_normalized"] and p["selected_top_normalized"] for p in pairs),
            "top_lost_by_selection": sum(p["whole_top_normalized"] and not p["selected_top_normalized"] for p in pairs),
            "retained_recovered_by_selection": sum(not p["whole_retained_normalized"] and p["selected_retained_normalized"] for p in pairs),
        },
        "details": measured,
    }

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("matrix", "template", "score"))
    parser.add_argument("input", nargs="?", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "score":
            if args.input is None:
                parser.error("score requires an input JSON file")
            result = score(json.loads(args.input.read_text(encoding="utf-8")))
        else:
            if args.input is not None:
                parser.error("matrix/template takes no input")
            result = matrix() if args.command == "matrix" else template()
        print(json.dumps(result, ensure_ascii=False, indent=2))
    except (OSError, ValueError, TypeError) as error:
        parser.error(str(error))

if __name__ == "__main__":
    main()
