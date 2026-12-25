import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from ink_report_summary import (
    Budget, FIXED_KIND, PAIR_KIND, PAIR_BUILD, MAX_EDIT_CELLS,
    code_point_edits, read_report, summarize,
)
from ink_training_manifest import writer_split


def row(sample, *, language="en", reference="F = mg", candidates=None):
    if candidates is None:
        candidates = [reference]
    usable = bool(candidates)
    return {
        "sampleId": sample, "promptId": "weight" if language == "en" else "bangla-fraction",
        "script": "latin" if language == "en" else "bangla",
        "modelLanguage": language, "reference": reference, "candidates": candidates,
        "elapsedMs": 12, "measured": usable,
        "exactFirst": candidates[0] == reference if usable else None,
        "exactTopFive": reference in candidates if usable else None,
        "codePointEdits": code_point_edits(reference, candidates[0], Budget()) if usable else None,
        "referenceCodePoints": len(reference),
    }


def pair(sample, *, language="en", reference="F = mg", fixed=None, notebook=None,
         notebook_first=False):
    a = row(sample, language=language, reference=reference, candidates=fixed)
    b = row(sample, language=language, reference=reference, candidates=notebook)
    return {
        "sampleId": sample, "modelLanguage": language,
        "order": ["notebook-padded", "fixed-320x180"] if notebook_first else
                 ["fixed-320x180", "notebook-padded"],
        "comparable": a["measured"] and b["measured"],
        "fixed": {**a, "writingWidth": 320, "writingHeight": 180},
        "notebook": {**b, "writingWidth": 60, "writingHeight": 68},
    }


def report(writer, rows, *, paired=False, extra=0, unsupported=0):
    return {
        "version": 1, "kind": PAIR_KIND if paired else FIXED_KIND,
        "engine": "ML Kit Digital Ink", "modality": "touchscreen-strokes",
        "offlineAttestation": "self-reported-before-measurement",
        "writerId": writer, "sampleCount": len(rows) + extra + unsupported,
        "unsupportedSamples": unsupported,
        **({"build": PAIR_BUILD, "notebookPadding": 24, "pairs": rows} if paired
           else {"results": rows}),
    }


def raw(writer, rows):
    return {
        "version": 1, "kind": "swordnote-ink-training", "modality": "touchscreen-strokes",
        "canvasWidth": 320, "canvasHeight": 180, "consent": "adult-self-authored-local-export-v1",
        "writerId": writer,
        "samples": [
            {"id": r["sampleId"], "promptId": r["promptId"], "script": r["script"],
             "transcription": r["reference"], "strokes": [[[8, 10, 0]], [[20, 30, 35]]]}
            for r in rows
        ],
    }


class InkReportSummaryTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.writer = "a" * 32
        self.sample = "b" * 32

    def save(self, name, data):
        path = self.root / name
        path.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        return path

    def test_exact_codepoints_and_unavailable_nulls(self):
        self.assertEqual(code_point_edits("১/৩ + ১/৪", "1/3 + 1/4", Budget()), 4)
        self.assertEqual(code_point_edits("😀x²", "😀x2", Budget()), 1)
        self.assertEqual(code_point_edits("−0.5", "0.5", Budget()), 1)
        self.assertEqual(code_point_edits("a", "", Budget()), 1)
        with self.assertRaises(ValueError):
            code_point_edits("ab", "cd", Budget(cells=MAX_EDIT_CELLS - 1))
        p = self.save("bangla.json", report(self.writer, [
            row(self.sample, language="bn", reference="১/৩ + ১/৪", candidates=["1/3 + 1/4", "১/৩ + ১/৪"]),
            row("c"*32, language="bn", reference="০.৬", candidates=[]),
        ]))
        s = summarize([p])["cohorts"]["legacyFixed"]["bn"]["all"]
        self.assertEqual((s["attempts"], s["usable"], s["unavailable"]), (2, 1, 1))
        self.assertEqual((s["exactFirst"], s["exactTopFive"]), (0, 1))
        self.assertEqual(s["codePointEditsUsable"], 4)
        self.assertEqual(s["referenceCodePointsUsable"], len("১/৩ + ১/৪"))
        self.assertEqual(s["codePointErrorRateUsable"], 4/len("১/৩ + ১/৪"))

    def test_distinct_cohorts_and_overlap_do_not_inflate_sample_or_writer_counts(self):
        a = self.save("fixed.json", report(self.writer, [row(self.sample)]))
        b = self.save("paired.json", report(self.writer, [
            pair(self.sample, fixed=["F + mg", "F = mg"], notebook=["F = mg"]),
            pair("c"*32, fixed=[], notebook=["F = mg"], notebook_first=True),
        ], paired=True))
        result = summarize([a,b])
        self.assertEqual(result["uniqueReportedSamples"], 2)
        self.assertEqual(result["writerCodes"], 1)
        self.assertEqual(result["cohorts"]["legacyFixed"]["en"]["all"]["attempts"], 1)
        self.assertEqual(result["cohorts"]["pairedFixed"]["en"]["all"]["attempts"], 2)
        self.assertEqual(result["cohorts"]["pairedNotebook"]["en"]["all"]["attempts"], 2)
        p = result["pairedComparison"]["en"]["all"]
        self.assertEqual((p["pairs"], p["comparable"], p["exactFirstGains"], p["notebookOnlyUsable"]), (2,1,1,1))
        self.assertEqual(p["exactTopFiveGains"], 0)
        self.assertEqual(p["notebookMinusFixedCodePointErrorRate"], -1/len("F = mg"))
        self.assertFalse(result["trainingReadinessEstablished"])
        self.assertFalse(result["rawBatchLinkageChecked"])
        self.assertIsNone(result["rawLinkedReportedSamples"])

    def test_pair_regression_and_no_comparable_denominator(self):
        p = self.save("p.json", report(self.writer, [
            pair(self.sample, fixed=["F = mg"], notebook=["F + mg"]),
            pair("c"*32, fixed=["F = mg"], notebook=[], notebook_first=True),
            pair("d"*32, fixed=[], notebook=[],),
        ], paired=True))
        stats = summarize([p])["pairedComparison"]["en"]["all"]
        self.assertEqual((stats["comparable"], stats["exactFirstLosses"],
                          stats["exactTopFiveLosses"], stats["fixedOnlyUsable"],
                          stats["bothUnavailable"]), (1,1,1,1,1))
        self.assertGreater(stats["notebookMinusFixedCodePointErrorRate"], 0)
        n = summarize([p])["pairedComparison"]["bn"]["all"]
        self.assertEqual(n["comparable"], 0)
        self.assertIsNone(n["notebookMinusFixedCodePointErrorRate"])

    def test_entire_writer_codes_stay_in_fixed_split_and_language_coverage_is_separate(self):
        writers = {}
        for i in range(1000):
            code = f"{i:032x}"
            writers.setdefault(writer_split(code), code)
        self.assertEqual(set(writers), {"train", "validation", "test"})
        paths = []
        for i, (split, writer) in enumerate(writers.items()):
            paths.append(self.save(f"{split}.json", report(writer, [row(f"{1000+i:032x}")])))
        paths.append(self.save("bn.json", report(writers["train"], [
            row("f"*32, language="bn", reference="১/৩ + ১/৪")
        ])))
        r = summarize(paths)
        self.assertEqual(r["writerCodes"], 3)
        self.assertTrue(r["coverage"]["en"]["allSplitsRepresented"])
        self.assertFalse(r["coverage"]["bn"]["allSplitsRepresented"])
        self.assertEqual(r["coverage"]["bn"]["writerCodesBySplit"],
                         {"train":1, "validation":0, "test":0})
        self.assertFalse(r["trainingReadinessEstablished"])

    def test_writer_weighted_metrics_do_not_treat_repeated_samples_as_new_writers(self):
        writer_two = "d"*32
        a = self.save("many.json", report(self.writer, [
            row(f"{i:032x}") for i in range(4)
        ]))
        b = self.save("one.json", report(writer_two, [
            row(self.sample, candidates=["wrong"])
        ]))
        result = summarize([a,b])
        stats = result["cohorts"]["legacyFixed"]["en"]["all"]
        self.assertEqual(stats["writerCodes"], 2)
        self.assertEqual(stats["exactFirstRateUsable"], .8)
        self.assertEqual(stats["meanWriterExactFirstRateUsable"], .5)

    def test_corrupt_scores_build_fields_and_language_are_rejected(self):
        a = report(self.writer, [row(self.sample)])
        for mutate in [
            lambda r: r.update(version=True),
            lambda r: r.update(offlineAttestation="online"),
            lambda r: r.update(extra="private"),
            lambda r: r.update(unsupportedSamples=1),
            lambda r: r["results"][0].update(exactFirst=1),
            lambda r: r["results"][0].update(exactTopFive=False),
            lambda r: r["results"][0].update(codePointEdits=1),
            lambda r: r["results"][0].update(referenceCodePoints=True),
            lambda r: r["results"][0].update(elapsedMs=-1),
            lambda r: r["results"][0].update(candidates=["F = mg","F = mg"]),
            lambda r: r["results"][0].update(candidates=["x"*12001]),
            lambda r: r["results"][0].update(script="mixed"),
            lambda r: r["results"][0].update(reference="\x00"),
            lambda r: r["results"][0].update(candidates=[], measured=True),
        ]:
            data = copy.deepcopy(a); mutate(data)
            with self.assertRaises(ValueError):
                read_report(self.save("bad.json", data))
        b = report(self.writer, [pair(self.sample)], paired=True)
        for mutate in [
            lambda r: r.update(build="another model"),
            lambda r: r.update(notebookPadding=25),
            lambda r: r["pairs"][0].update(order=["notebook-padded","notebook-padded"]),
            lambda r: r["pairs"][0].update(comparable=False),
            lambda r: r["pairs"][0]["fixed"].update(writingHeight=179),
            lambda r: r["pairs"][0]["notebook"].update(writingWidth=float("nan")),
            lambda r: r["pairs"][0]["notebook"].update(sampleId="c"*32),
        ]:
            data = copy.deepcopy(b); mutate(data)
            with self.assertRaises(ValueError):
                read_report(self.save("bad.json", data))

    def test_duplicate_replays_and_conflicting_identity_rejected(self):
        a = self.save("a.json", report(self.writer, [row(self.sample)]))
        with self.assertRaises(ValueError):
            summarize([a,a])
        b = self.save("b.json", report(self.writer, [pair(self.sample)], paired=True))
        with self.assertRaises(ValueError):
            summarize([b,b])
        c = self.save("c.json", report("d"*32, [pair(self.sample)], paired=True))
        with self.assertRaises(ValueError):
            summarize([a,c])
        d = self.save("d.json", report(self.writer, [pair(self.sample, reference="y=x²")], paired=True))
        with self.assertRaises(ValueError):
            summarize([a,d])
        e = self.save("e.json", report(self.writer, [row(self.sample),row(self.sample)]))
        with self.assertRaises(ValueError):
            read_report(e)

    def test_optional_raw_link_verifies_lanes_and_crop_without_claiming_actual_replay(self):
        a = row(self.sample)
        b = row("c"*32, language="bn", reference="১/৩ + ১/৪")
        raw_data = raw(self.writer, [a,b])
        raw_file = self.save("raw.json", raw_data)
        fixed = self.save("fixed.json", report(self.writer, [a], extra=1))
        paired_data = report(self.writer, [pair(self.sample)], paired=True, extra=1)
        paired = self.save("paired.json", paired_data)
        out = summarize([fixed, paired], [raw_file])
        self.assertTrue(out["rawBatchLinkageChecked"])
        self.assertEqual(out["rawLinkedReportedSamples"], 1)
        self.assertIn("not actual replay", out["notice"])
        wrong = copy.deepcopy(paired_data)
        wrong["pairs"][0]["notebook"]["writingWidth"] = 60.1
        with self.assertRaises(ValueError):
            summarize([self.save("wrong.json", wrong)], [raw_file])
        wrong = copy.deepcopy(paired_data)
        wrong["pairs"][0]["order"].reverse()
        with self.assertRaises(ValueError):
            summarize([self.save("wrong.json", wrong)], [raw_file])
        raw_data["samples"].append(raw(self.writer, [row("d"*32)])["samples"][0])
        with self.assertRaises(ValueError):
            summarize([self.save("partial.json", report(self.writer, [a], extra=2))],
                      [self.save("raw-more.json", raw_data)])
        with self.assertRaises(ValueError):
            summarize([paired], [raw_file,raw_file])

    def test_raw_link_rejects_wrong_label_and_mixed_batch_membership(self):
        a = row(self.sample)
        b = row("c"*32)
        p = self.save("fixed.json", report(self.writer, [a,b]))
        r1 = self.save("a-raw.json", raw(self.writer,[a]))
        r2 = self.save("b-raw.json", raw(self.writer,[b]))
        with self.assertRaises(ValueError):
            summarize([p], [r1,r2])
        wrong = raw(self.writer,[a,b]); wrong["samples"][0]["transcription"] = "different"
        with self.assertRaises(ValueError):
            summarize([p], [self.save("wrong.json",wrong)])

    def test_cli_only_aggregate_never_echoes_private_inputs_even_on_failure(self):
        label = "PRIVATE-ORIGINAL-LABEL"
        p = self.save("private-filename.json", report(self.writer, [
            row(self.sample, reference=label, candidates=["PRIVATE-CANDIDATE"])
        ]))
        script = Path(__file__).resolve().parents[2] / "tools" / "ink_report_summary.py"
        result = subprocess.run([sys.executable,str(script),str(p)], capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stderr)
        for private in (label,"PRIVATE-CANDIDATE",self.writer,self.sample,p.name):
            self.assertNotIn(private,result.stdout + result.stderr)
        self.assertEqual(json.loads(result.stdout)["uniqueReportedSamples"],1)
        p.write_text('{"version":1,"version":1}',encoding="utf8")
        result = subprocess.run([sys.executable,str(script),str(p)], capture_output=True,text=True)
        self.assertEqual(result.returncode,2)
        self.assertFalse(result.stdout)
        self.assertNotIn(p.name,result.stderr)
        self.assertNotIn(self.writer,result.stderr)


if __name__ == "__main__":
    unittest.main()
