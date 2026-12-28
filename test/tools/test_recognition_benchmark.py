import importlib.util
import pathlib
import unittest

script = pathlib.Path(__file__).resolve().parents[2] / "tools" / "recognition_benchmark.py"
spec = importlib.util.spec_from_file_location("benchmark", script)
b = importlib.util.module_from_spec(spec)
spec.loader.exec_module(b)


def native(row, supplied_candidates, **changes):
    return {
        **row, "status": "native", "ink_id": row["case_id"],
        "build": "diagnostic-build", "device": "test-device", "model": "en",
        "offline": True, "elapsed_ms": 30, "candidates": supplied_candidates,
        "recognition_status": "ok" if supplied_candidates else "no-candidate",
        "correction_needed": None, "visual_check": "not-checked", "visual_evidence": "",
        **changes,
    }


class BenchmarkTest(unittest.TestCase):
    def test_pending_not_conflated_with_failure(self):
        r = b.score(b.template())
        self.assertEqual((r["planned_cases"], r["planned_runs"], r["native_runs"], r["pending_runs"]), (24, 30, 0, 30))
        self.assertIsNone(r["by_scope"]["whole-page"]["metrics"])
        self.assertIsNone(r["paired_changes"])

    def test_exact_normalized_alternative_and_wrong_visual_separate(self):
        data = b.template()
        row = next(i for i, r in enumerate(data["runs"]) if r["case_id"] == "writer-1-work")
        data["runs"][row] = native(data["runs"][row], ["W = 1/2mv^2", "W = ½mv²"],
                                   correction_needed=False, visual_check="wrong-but-valid", visual_evidence="Synthetic check.")
        result = b.score(data)
        detail = result["details"][0]
        self.assertFalse(detail["top_exact_line"])
        self.assertTrue(detail["top_normalized_line"])
        self.assertTrue(detail["retained_exact_line"])
        self.assertEqual(result["by_scope"]["whole-page"]["visual_check"]["wrong-but-valid"], 1)

    def test_paired_target_line_and_selection_recovery(self):
        data = b.template()
        for i, row in enumerate(data["runs"]):
            if row["case_id"] == "writer-1-mixed-prose":
                candidates = ["notes\nF = rn g"] if row["scope"] == "whole-page" else ["F = mg"]
                data["runs"][i] = native(row, candidates)
        result = b.score(data)
        self.assertEqual(result["paired_changes"]["top_recovered_by_selection"], 1)
        self.assertEqual(result["pending_runs"], 28)
        for row in data["runs"]:
            if row["case_id"] == "writer-1-mixed-prose" and row["scope"] == "selected-line":
                row["ink_id"] = "different recording"
        with self.assertRaises(ValueError):
            b.score(data)

    def test_operators_and_case_are_not_corrected(self):
        self.assertFalse(b.line_match("F = m9", "F = mg", True))
        self.assertFalse(b.line_match("V = lR", "V = IR", True))
        self.assertFalse(b.line_match("y = x² + 1", "y = x² − 1", True))
        self.assertTrue(b.line_match("notes\ny = x^2 - 1\nmore", "y = x² − 1", True))

    def test_invalid_or_unmeasured_rows_rejected(self):
        for change in ({"offline": False}, {"elapsed_ms": float("nan")}, {"visual_check": "correct"}, {"candidates": []}):
            data = b.template()
            data["runs"][0] = native(data["runs"][0], ["F = mg"], **change)
            with self.assertRaises(ValueError):
                b.score(data)
        data = b.template()
        data["runs"][0]["elapsed_ms"] = 30
        with self.assertRaises(ValueError):
            b.score(data)

    def test_native_unavailable_remains_separate_from_completed_visual(self):
        data = b.template()
        data["runs"][0] = native(data["runs"][0], [], recognition_status="unavailable")
        score = b.score(data)
        self.assertEqual(score["native_runs"], 1)
        self.assertEqual(score["by_scope"]["whole-page"]["recognition_status"]["unavailable"], 1)
        self.assertEqual(score["by_scope"]["whole-page"]["visual_check"]["not-checked"], 1)


if __name__ == "__main__":
    unittest.main()
