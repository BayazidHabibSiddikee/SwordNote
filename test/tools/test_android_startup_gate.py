import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from check_android_startup import PACKAGE, DIAGNOSTIC_PACKAGE, classify_hierarchy


def hierarchy(*labels, package=PACKAGE, visible="true"):
    return "<hierarchy>" + "".join(
        f'<node package="{package}" visible-to-user="{visible}" content-desc="{label}"/>'
        for label in labels
    ) + "</hierarchy>"


class AndroidStartupGateTest(unittest.TestCase):
    def test_reads_real_ready_markers_only(self):
        self.assertEqual(classify_hierarchy(hierarchy("Write it your way.", "Skip intro")), "onboarding")
        self.assertEqual(classify_hierarchy(hierarchy("SwordNote", "New Note", "Home")), "home")
        self.assertEqual(classify_hierarchy(hierarchy("SwordNote")), "not_ready")
        self.assertEqual(classify_hierarchy(hierarchy("New Note", "Home", package="other.app")), "not_ready")
        self.assertEqual(classify_hierarchy(hierarchy("New Note", "Home", visible="false")), "not_ready")

    def test_diagnostic_identity_is_distinct(self):
        content = hierarchy("New Note", "Home", package=DIAGNOSTIC_PACKAGE)
        self.assertEqual(classify_hierarchy(content), "not_ready")
        self.assertEqual(classify_hierarchy(content, DIAGNOSTIC_PACKAGE), "home")

    def test_loading_and_recovery_fail_not_pass(self):
        self.assertEqual(classify_hierarchy(hierarchy("Opening SwordNote", "Preparing your private study workspace.")), "starting")
        self.assertEqual(classify_hierarchy(hierarchy("Could not open local settings", "Retry startup")), "settings_error")
        self.assertEqual(classify_hierarchy(b"invalid xml"), "unavailable")


if __name__ == "__main__":
    unittest.main()
