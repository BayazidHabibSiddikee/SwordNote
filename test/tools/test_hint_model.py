"""No NumPy needed for deployed artifact/evaluation checks."""
import importlib.util
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("hint_model_train", ROOT/"tools/train_hint_model.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


class HintModelTest(unittest.TestCase):
    def setUp(self):
        source = m.OUTPUT.read_text()
        self.p = {k: [int(x) for x in re.findall(r"-?\d+",re.search(rf"{k} = \[(.*?)\];",source,re.S)[1])] for k in ("w1","b1","w2","b2")}
        self.p.update({k:float(re.search(rf"{k} = ([^;]+);",source)[1]) for k in ("s1","s2")})
        self.report = json.loads(m.REPORT.read_text())

    def test_bounded_weights_and_report_version(self):
        self.assertEqual(self.report["parameters"],310)
        self.assertEqual(self.report["architecture"],[12,16,6])
        self.assertEqual(self.report["classes"],list(m.CLASSES))
        self.assertEqual([len(self.p[k]) for k in ("w1","b1","w2","b2")],[192,16,96,6])
        self.assertTrue(all(-127<=x<=127 for k in ("w1","b1","w2","b2") for x in self.p[k]))
        self.assertTrue(all(self.p[k]>0 for k in ("s1","s2")))

    def test_independently_recompute_deployed_holdout(self):
        result=m.evaluate(m.dataset("test",300),self.p)
        self.assertEqual(result,self.report["held_out_test"])
        self.assertGreaterEqual(result["accuracy"],.90)
        self.assertGreaterEqual(result["margin_accuracy"],.94)
        self.assertGreater(result["margin_accepted"],1500)

    def test_validation_uses_different_number_family(self):
        self.assertEqual(m.evaluate(m.dataset("validation",240),self.p),self.report["validation"])
        self.assertEqual(self.report["train_samples"],6600)
        self.assertNotEqual(m.dataset("train",3),m.dataset("test",3))


if __name__=="__main__":
    unittest.main()
