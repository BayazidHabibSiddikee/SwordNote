"""Offline checks using synthetic keys only."""
import base64
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import check_client_config as config


def part(value):
    return base64.urlsafe_b64encode(value.encode()).decode().rstrip("=")


def jwt(role):
    return ".".join((part('{"alg":"HS256"}'), part(json.dumps({"role": role})), "fakeSignature"))


class ClientConfigTest(unittest.TestCase):
    def check(self, source):
        return config.validate(source.encode())

    def test_blank_offline_and_actual_template(self):
        self.assertEqual(config.validate(b""), [])
        self.assertEqual(config.inspect(ROOT / ".env.example", template=True), [])

    def test_supported_literals(self):
        for key in ("sb_publishable_synthetic-Example", jwt("anon")):
            with self.subTest(key_type=key.startswith("sb_publishable_")):
                self.assertEqual(self.check(
                    f"SUPABASE_URL=https://example.supabase.co/\n"
                    f"SUPABASE_PUBLISHABLE_KEY={key}\n"
                    "SWORDNOTE_API_BASE_URL=https://api.example.test:8443/v1\n"
                    "SWORDNOTE_CAD_BASE_URL=https://cad.example.test\n"
                    "DESMOS_API_KEY=syntheticBrowserKey\n"
                ), [])

    def test_incomplete_supabase_pair(self):
        for value in ("SUPABASE_URL=https://example.com", "SUPABASE_PUBLISHABLE_KEY=sb_publishable_example"):
            self.assertTrue(self.check(value))

    def test_privileged_keys_are_rejected(self):
        for key in ("sb_secret_example", jwt("service_role"), jwt("authenticated"),
                    "sb_publishable_", "not-a-jwt", jwt("anon").replace("fakeSignature", ""),
                    ".".join((part('{"alg":"none"}'), part('{"role":"anon"}'), "fake")),
                    ".".join((part('{"alg":"HS256"}'), part('{"role":"service_role","role":"anon"}'), "fake"))):
            with self.subTest(key_type=key[:5]):
                self.assertTrue(self.check(f"SUPABASE_URL=https://example.com\nSUPABASE_PUBLISHABLE_KEY={key}"))

    def test_all_url_fields_reject_unsafe_syntax(self):
        for name in config.URL_NAMES:
            for url in (
                "http://example.test", "https://", "https://a:b@example.test",
                "https://example.test?token=x", "https://example.test/#x",
                "https://example.test:99999", "https://example.test:",
                "https://example.test/a/../b", "https://example.test/a%2fb",
                "https://example.test/a\\b", "https://example.test/$VAR",
                "https://example.test/sk-private",
            ):
                with self.subTest(name=name, url=url):
                    self.assertFalse(config.secure_url(name, url))
        self.assertFalse(config.secure_url("SUPABASE_URL", "https://example.test/path"))

    def test_unknown_duplicate_and_ambiguous_assignments(self):
        for line in (
            "SUPABASE_SERVICE_ROLE_KEY=placeholder",
            "DESMOS_API_KEY=x\nDESMOS_API_KEY=y",
            "export DESMOS_API_KEY=x", "DESMOS_API_KEY =x",
            "DESMOS_API_KEY=\"x\"", "DESMOS_API_KEY=x # comment",
            "DESMOS_API_KEY=$OTHER", "DESMOS_API_KEY=x\\n",
            "DESMOS_API_KEY=sk-private", "DESMOS_API_KEY=AIzaexample",
            "# unapproved comment", "not an assignment", "DESMOS_API_KEY=é",
            "DESMOS_API_KEY=x\x00", "DESMOS_API_KEY=x\x7f",
        ):
            self.assertTrue(self.check(line), line)
        self.assertTrue(config.validate(b"x" * (config.MAX_BYTES + 1)))

    def test_example_cannot_contain_values(self):
        self.assertTrue(config.validate(b"DESMOS_API_KEY=browser", template=True))

    def test_cli_failure_is_redacted_and_nonzero(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "fixture.env"
            path.write_text("SENSITIVE_FIXTURE_NAME=REDACTION_MARKER\n# COMMENT_MARKER\n")
            result = subprocess.run(
                [sys.executable, str(ROOT / "tools/check_client_config.py"), str(path)],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
            )
            self.assertEqual(result.returncode, 1)
            for marker in ("SENSITIVE_FIXTURE_NAME", "REDACTION_MARKER", "COMMENT_MARKER"):
                self.assertNotIn(marker, result.stdout)
            self.assertIn("line 1", result.stdout)
            self.assertIn("line 2", result.stdout)

    def test_missing_and_symlink_files_are_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            parent = Path(directory)
            missing = parent / "missing"
            self.assertTrue(config.inspect(missing))
            actual = parent / "actual"
            actual.write_bytes(b"")
            symlink = parent / "symlink"
            symlink.symlink_to(actual)
            self.assertTrue(config.inspect(symlink))
            self.assertEqual(config.inspect(actual), [])


if __name__ == "__main__":
    unittest.main()
