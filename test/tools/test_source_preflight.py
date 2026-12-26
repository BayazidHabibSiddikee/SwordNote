"""Exercise the real source preflight entry point against isolated fixtures."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which("bash") and shutil.which("git"), "requires bash and git")
class SourcePreflightTest(unittest.TestCase):
    def run_fixture(self, mode):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "tools").mkdir()
            for name in ("verify_source_readiness.sh", "check_client_config.py"):
                shutil.copyfile(ROOT / "tools" / name, root / "tools" / name)
            shutil.copyfile(ROOT / ".env.example", root / ".env.example")
            (root / ".env").write_text("")
            (root / ".gitignore").write_text(".env\n")
            subprocess.run(["git", "init", "-q", str(root)], check=True, capture_output=True)
            fake = root / "flutter-stub"
            fake.write_text("""#!/usr/bin/env bash
printf '%s\\n' "$*" >> "$CALLS"
case " $* " in
  *" --version "*)
    if [[ "$CASE" == wrong-version ]]; then echo '{"frameworkVersion":"0.0.0"}'; else echo '{"frameworkVersion":"3.50.4"}'; fi
    ;;
  *" analyze "*)
    [[ " $* " == *" --fatal-warnings "* ]] || exit 88
    [[ " $* " != *" --no-fatal-warnings "* ]] || exit 89
    echo 'synthetic analyzer warning'
    exit 1
    ;;
  *) echo 'Unexpected test/build call'; exit 90 ;;
esac
""")
            fake.chmod(0o700)
            log = root / "calls"
            env = dict(os.environ, FLUTTER_BIN=str(fake), PYTHON_BIN=sys.executable,
                       CALLS=str(log), CASE=mode)
            result = subprocess.run(
                ["bash", str(root / "tools/verify_source_readiness.sh")],
                env=env, text=True, capture_output=True, timeout=10,
            )
            return result, log.read_text().splitlines()

    def test_warning_stops_before_running_any_tests(self):
        result, calls = self.run_fixture("warning")
        self.assertEqual(result.returncode, 1)
        self.assertEqual(len(calls), 2)
        self.assertIn("--fatal-warnings", calls[1].split())
        self.assertNotIn("--no-fatal-warnings", calls[1].split())
        self.assertIn("synthetic analyzer warning", result.stdout)
        self.assertNotIn("PASS: source-only checks", result.stdout)

    def test_wrong_toolchain_stops_before_analysis(self):
        result, calls = self.run_fixture("wrong-version")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(calls), 1)
        self.assertIn("expected Flutter 3.50.4", result.stderr)


if __name__ == "__main__":
    unittest.main()
