import json
import tempfile
import unittest
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from ink_training_manifest import read_batch, writer_split, manifest


def batch(writer="a"*32, sample="b"*32):
    return {"version":1,"kind":"swordnote-ink-training","modality":"touchscreen-strokes",
            "canvasWidth":320,"canvasHeight":180,"consent":"adult-self-authored-local-export-v1",
            "writerId":writer,"samples":[{"id":sample,"promptId":"bangla-fraction","script":"bangla",
            "transcription":"১/৩ + ১/৪","strokes":[[[1.0,2.0,0]],[[3.0,4.0,5],[5.0,6.0,9]]]}]}


class TrainingManifestTest(unittest.TestCase):
    def test_valid_and_same_writer_same_split(self):
        with tempfile.TemporaryDirectory() as directory:
            a,b=(Path(directory)/name for name in ("a.json","b.json"))
            a.write_text(json.dumps(batch()), encoding="utf8")
            b.write_text(json.dumps(batch(sample="c"*32)), encoding="utf8")
            self.assertEqual(read_batch(a)["samples"][0]["transcription"],"১/৩ + ১/৪")
            result=manifest([a,b])
            split=writer_split("a"*32)
            self.assertEqual(result["splits"][split]["samples"],2)
            self.assertEqual(result["splits"][split]["writers"],1)
            self.assertFalse(result["allSplitsNonempty"])
            self.assertNotIn("transcription",json.dumps(result))
    def test_invalid_consent_time_label_and_duplicate_ids(self):
        with tempfile.TemporaryDirectory() as directory:
            a=Path(directory)/"a.json"
            for mutate in [
                lambda b:b.update(consent=False),
                lambda b:b["samples"][0]["strokes"][0][0].__setitem__(2,1730000000000),
                lambda b:b["samples"][0]["strokes"][0][0].__setitem__(0,float("nan")),
                lambda b:b["samples"][0]["strokes"][0][0].__setitem__(0,321),
                lambda b:b["samples"][0]["strokes"][1][0].__setitem__(2,-1),
                lambda b:b["samples"][0].update(transcription=" "),
                lambda b:b["samples"][0].update(script=[]),
                lambda b:b.update(email="not allowed"),
            ]:
                data=batch();mutate(data);a.write_text(json.dumps(data))
                with self.assertRaises(ValueError):read_batch(a)
            a.write_text(json.dumps(batch()))
            with self.assertRaises(ValueError):manifest([a,a])
    def test_reject_duplicate_json_key_and_bad_writer(self):
        with tempfile.TemporaryDirectory() as directory:
            a=Path(directory)/"a.json";a.write_text('{"version":1,"version":1}')
            with self.assertRaises(ValueError):read_batch(a)
        with self.assertRaises(ValueError):writer_split("not-an-id")
    def test_writer_split_stable_and_all_possible(self):
        entries=[writer_split(f"{i:032x}") for i in range(200)]
        self.assertEqual(entries,[writer_split(f"{i:032x}") for i in range(200)])
        self.assertEqual(set(entries),{"train","validation","test"})


if __name__ == "__main__":
    unittest.main()
