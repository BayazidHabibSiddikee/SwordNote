import copy
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from ink_dataset_package import (
    BLANK_ID, UNKNOWN_ID, MEMBERS, canonical, collect, digest, prepare,
    read_package, safe_output, verify, write_zip,
)
from ink_training_manifest import writer_split


def writers_for_splits():
    selected = {}
    for i in range(1, 1000):
        w = f"{i:032x}"
        selected.setdefault(writer_split(w), w)
    return selected


def sample(n, label, script="latin", prompt="weight", offset=None):
    x = n % 100 if offset is None else offset
    return {
        "id": f"{n:032x}", "promptId": prompt, "script": script,
        "transcription": label,
        "strokes": [[[x, 10, 0]], [[x + 1, 12.5, 15], [x + 2, 14, 35]]],
    }


def batch(writer, *samples):
    return {"version": 1, "kind": "swordnote-ink-training", "modality": "touchscreen-strokes",
            "canvasWidth": 320, "canvasHeight": 180, "consent": "adult-self-authored-local-export-v1",
            "writerId": writer, "samples": list(samples)}


def rows(payloads, split):
    return [json.loads(line) for line in payloads[f"{split}.jsonl"].splitlines()]


class DatasetPackageTest(unittest.TestCase):
    def setUp(self):
        self.private = tempfile.TemporaryDirectory()
        self.addCleanup(self.private.cleanup)
        self.root = Path(self.private.name)
        self.writers = writers_for_splits()

    def save(self, name, value):
        p = self.root / name
        p.write_bytes(canonical(value))
        return p

    def valid_inputs(self):
        return [
            self.save("learn.json", batch(self.writers["train"],
                sample(11, "F = mg"), sample(12, "১/৩ − ১/৪", "bangla", "bangla-fraction"),
                sample(13, "মিশ্র 5", "mixed"))),
            self.save("validation.json", batch(self.writers["validation"],
                sample(21, "y = ২x²"), sample(22, "১/৩ + ১/৪", "bangla", "bangla-fraction"))),
            self.save("test.json", batch(self.writers["test"],
                sample(31, "x²"), sample(32, "০.৫", "bangla", "bangla-decimal"),
                sample(33, "unsure", "unknown"))),
        ]

    def test_writer_disjoint_package_preserves_reviewed_label_and_original_strokes(self):
        raw_files = self.valid_inputs()
        originals = [p.read_bytes() for p in raw_files]
        destination = self.root/"private.zip"
        summary = prepare(raw_files, destination)
        self.assertEqual(summary, verify(destination))
        self.assertEqual([p.read_bytes() for p in raw_files], originals)
        self.assertEqual(summary["eligibleSamples"], 6)
        self.assertEqual(summary["eligibleWriterCodes"], 3)
        self.assertEqual(summary["excludedSourceSamples"], 2)
        self.assertTrue(summary["allSplitsRepresentedByLane"]["bangla"])
        self.assertFalse(summary["trainingReadinessEstablished"])
        payloads = read_package(destination)
        train = rows(payloads, "train")
        val = rows(payloads, "validation")
        test = rows(payloads, "test")
        for split, records in [("train", train), ("validation", val), ("test", test)]:
            self.assertTrue(records)
            self.assertTrue(all(writer_split(r["writerId"]) == split for r in records))
        self.assertEqual(len({r["writerId"] for r in train}
                             & {r["writerId"] for r in val + test}), 0)
        actual = next(r for r in train if r["script"] == "bangla")
        # Prompt implies addition, actual reviewed ink says subtraction.
        self.assertEqual(actual["promptId"], "bangla-fraction")
        self.assertEqual(actual["transcription"], "১/৩ − ১/৪")
        self.assertEqual(actual["strokes"], sample(12, "", "bangla")["strokes"])
        v = json.loads(payloads["vocabulary.json"])
        self.assertEqual(v["blankId"], BLANK_ID)
        self.assertEqual(v["unknownId"], UNKNOWN_ID)
        self.assertNotIn(ord("+"), v["lanes"]["bangla"])
        self.assertNotIn(ord("²"), v["lanes"]["latin"])
        expected = [v["lanes"]["bangla"].index(ord(c)) + 2 for c in actual["transcription"]]
        self.assertEqual(actual["labelIds"], expected)
        self.assertNotIn(UNKNOWN_ID, actual["labelIds"])
        val_bangla = next(r for r in val if r["script"] == "bangla")
        self.assertEqual(val_bangla["labelIds"][4], UNKNOWN_ID)
        self.assertEqual(val_bangla["transcription"], "১/৩ + ১/৪")
        self.assertEqual(summary["byWriterSplit"]["validation"]["bangla"]["unknownLabelCodePoints"], 1)
        self.assertEqual(summary["byWriterSplit"]["test"]["bangla"]["unknownLabelCodePoints"], 3)
        if os.name == "posix":
            self.assertEqual(stat.S_IMODE(destination.stat().st_mode), 0o600)

    def test_deterministic_package_bytes_irrespective_of_input_order(self):
        files = self.valid_inputs()
        p, q = self.root/"a.zip", self.root/"b.zip"
        prepare(files,p)
        prepare(list(reversed(files)),q)
        self.assertEqual(p.read_bytes(), q.read_bytes())
        self.assertEqual(verify(p), verify(q))

    def test_repeated_writer_is_not_split_between_batches(self):
        writer = self.writers["train"]
        a = self.save("a.json",batch(writer,sample(1,"F = mg")))
        b = self.save("b.json",batch(writer,sample(2,"W = ½mv²")))
        summary = prepare([b,a], self.root/"both.zip")
        self.assertEqual(summary["byWriterSplit"]["train"]["latin"]["writerCodes"], 1)
        self.assertEqual(summary["byWriterSplit"]["train"]["latin"]["samples"], 2)
        self.assertFalse(summary["allSplitsRepresentedByLane"]["latin"])

    def test_holdout_without_training_vocab_stays_unknown_and_is_not_ready(self):
        path = self.save("only-test.json", batch(self.writers["test"], sample(71,"০.৫", "bangla")))
        p = self.root/"holdout.zip"
        result = prepare([path],p)
        self.assertEqual(result["trainVocabularySize"]["bangla"],0)
        self.assertEqual(rows(read_package(p),"test")[0]["labelIds"],[1,1,1])
        self.assertFalse(result["trainingReadinessEstablished"])
        self.assertFalse(result["allSplitsRepresentedByLane"]["bangla"])

    def test_reject_duplicate_ids_and_exact_cross_split_geometry(self):
        a = self.save("a.json",batch(self.writers["train"], sample(1,"a",offset=7)))
        b = self.save("b.json",batch(self.writers["validation"], sample(1,"a",offset=8)))
        with self.assertRaises(ValueError):
            collect([a,b])
        b = self.save("b.json",batch(self.writers["validation"], sample(2,"a",offset=7.0)))
        with self.assertRaises(ValueError):
            collect([a,b])
        self.assertFalse((self.root/"private.zip").exists())

    def test_invalid_raw_and_only_unreviewed_lanes_refuse_export(self):
        data = batch(self.writers["train"], sample(10,"a"))
        for mutate in [
            lambda b: b.update(consent="unknown"),
            lambda b: b["samples"][0].update(transcription=" "),
            lambda b: b["samples"][0]["strokes"][0][0].__setitem__(2,17),
            lambda b: b["samples"][0]["strokes"][0][0].__setitem__(0,321),
            lambda b: b["samples"][0].update(script="mixed"),
            lambda b: b["samples"][0].update(script="unknown"),
        ]:
            broken = copy.deepcopy(data); mutate(broken)
            with self.assertRaises(ValueError):
                prepare([self.save("bad.json",broken)],self.root/"never.zip")
            self.assertFalse((self.root/"never.zip").exists())

    def test_safe_destination_existing_file_repo_and_git_ancestor(self):
        raw_files = self.valid_inputs()
        output = self.root/"already.zip"
        output.write_bytes(b"keep original")
        with self.assertRaises(ValueError):
            prepare(raw_files, output)
        self.assertEqual(output.read_bytes(), b"keep original")
        with self.assertRaises(ValueError):
            safe_output(Path(__file__).resolve().parents[2]/"private.zip")
        git = self.root/"checkout"
        git.mkdir()
        (git/".git").mkdir()
        (git/".git"/"HEAD").write_text("ref: refs/heads/main\n")
        (git/"subdir").mkdir()
        with self.assertRaises(ValueError):
            safe_output(git/"subdir"/"private.zip")
        if os.name == "posix":
            (self.root/"link").symlink_to(git/"subdir",target_is_directory=True)
            with self.assertRaises(ValueError):
                safe_output(self.root/"link"/"private.zip")

    def test_atomic_no_clobber_race_and_verification_failure_leave_no_temp(self):
        raw_files = self.valid_inputs()
        dest = self.root/"race.zip"
        real_link = os.link
        def race(src, output):
            Path(output).write_bytes(b"other writer")
            real_link(src, output)
        with patch("ink_dataset_package.os.link",side_effect=race):
            with self.assertRaises(FileExistsError):
                prepare(raw_files,dest)
        self.assertEqual(dest.read_bytes(),b"other writer")
        self.assertEqual(list(self.root.glob(".swordnote-private-*")),[])
        with patch("ink_dataset_package.verify",side_effect=ValueError("test failure")):
            with self.assertRaises(ValueError):
                prepare(raw_files,self.root/"verify-fails.zip")
        self.assertFalse((self.root/"verify-fails.zip").exists())
        self.assertEqual(list(self.root.glob(".swordnote-private-*")),[])

    def test_corrupt_checksum_and_member_names_rejected_without_extraction(self):
        raw_files = self.valid_inputs()
        p = self.root/"good.zip"; prepare(raw_files,p)
        data = read_package(p)
        broken = dict(data)
        broken["train.jsonl"] += b" "
        q = self.root/"broken.zip"; write_zip(q,broken)
        with self.assertRaises(ValueError):
            verify(q)
        q = self.root/"traversal.zip"
        with zipfile.ZipFile(q,"w") as archive:
            for name in MEMBERS:
                archive.writestr(name, data[name])
            archive.writestr("../outside", b"bad")
        with self.assertRaises(ValueError):
            verify(q)
        self.assertFalse((self.root.parent/"outside").exists())

    def test_forged_vocabulary_heldout_symbols_and_labels_rejected_even_with_rehashed_members(self):
        p = self.root/"good.zip"; prepare(self.valid_inputs(),p)
        original = read_package(p)
        def rehash(payloads, name):
            m = json.loads(payloads["manifest.json"])
            m["files"][name] = {"bytes":len(payloads[name]),"sha256":digest(payloads[name])}
            payloads["manifest.json"] = canonical(m)
        for case in ("vocabulary", "labels", "split", "metadata"):
            data = dict(original)
            if case == "vocabulary":
                vocab = json.loads(data["vocabulary.json"])
                vocab["lanes"]["latin"].append(ord("²"))
                data["vocabulary.json"] = canonical(vocab)
                rehash(data,"vocabulary.json")
            elif case == "labels":
                records = rows(data,"train")
                records[0]["labelIds"][0] = UNKNOWN_ID
                data["train.jsonl"] = b"".join(canonical(r) for r in records)
                rehash(data,"train.jsonl")
            elif case == "split":
                data["train.jsonl"] = data["test.jsonl"]
                rehash(data,"train.jsonl")
            else:
                m = json.loads(data["manifest.json"])
                m["summary"]["trainingReadinessEstablished"] = True
                data["manifest.json"] = canonical(m)
            q = self.root/f"{case}.zip"; write_zip(q,data)
            with self.assertRaises(ValueError):
                verify(q)

    def test_cli_only_aggregate_counts_no_private_data(self):
        writer = self.writers["train"]
        label = "PRIVATE-TARGET"
        s = sample(90,label)
        raw_path = self.save("private-raw-filename.json",batch(writer,s))
        output = self.root/"private-dataset-filename.zip"
        script = Path(__file__).resolve().parents[2]/"tools"/"ink_dataset_package.py"
        result = subprocess.run([sys.executable,str(script),"prepare","--output",str(output),str(raw_path)],
                                capture_output=True,text=True)
        self.assertEqual(result.returncode,0,result.stderr)
        verified = subprocess.run([sys.executable,str(script),"verify",str(output)],
                                  capture_output=True,text=True)
        self.assertEqual(verified.returncode,0,verified.stderr)
        self.assertEqual(json.loads(result.stdout),json.loads(verified.stdout))
        for text in (label,writer,s["id"],raw_path.name,output.name):
            self.assertNotIn(text,result.stdout + result.stderr + verified.stdout + verified.stderr)
        failed = subprocess.run([sys.executable,str(script),"prepare","--output",str(output),str(raw_path)],
                                capture_output=True,text=True)
        self.assertEqual(failed.returncode,2)
        self.assertFalse(failed.stdout)
        self.assertNotIn(output.name,failed.stderr)


if __name__ == "__main__":
    unittest.main()
