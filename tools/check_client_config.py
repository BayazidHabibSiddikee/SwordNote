"""Fail-closed, redacted checker for a local dotenv config file.

This intentionally accepts a small, literal subset of dotenv syntax to avoid
differences between parsers. SwordNote does not load this file into client
builds. It does not authenticate keys or scan Git history.
"""
import argparse
import base64
import json
import re
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
NAMES = {
    "SUPABASE_URL",
    "SUPABASE_PUBLISHABLE_KEY",
    "SWORDNOTE_API_BASE_URL",
    "SWORDNOTE_CAD_BASE_URL",
    "DESMOS_API_KEY",
}
URL_NAMES = NAMES - {"SUPABASE_PUBLISHABLE_KEY", "DESMOS_API_KEY"}
# Only fixed, reviewed reference comments are allowed.
COMMENTS = {
    "# Public build-setting names for local reference; this file is not bundled.",
    "# Optional SwordNote backend proxy URL for authenticated Pro math recognition.",
    "# Optional HTTPS CAD server; leave blank for local-only use.",
    "# Optional Desmos API key for interactive Pro graphs; obtain one at desmos.com/my-api.",
}
MAX_BYTES = 16_384
TOKEN = re.compile(r"[A-Za-z0-9_-]+")
URL = re.compile(r"https://[A-Za-z0-9.:-]+(?:/[A-Za-z0-9._/~:-]*)?")
SECRET_PREFIXES = (
    "sb_secret_", "sk-", "sk_", "ghp_", "gho_", "github_pat_", "xox",
    "AIza", "AKIA", "ASIA", "rk_live_", "pk_live_",
)


def public_supabase_key(value):
    if value.startswith("sb_publishable_"):
        return bool(TOKEN.fullmatch(value.removeprefix("sb_publishable_")))
    parts = value.split(".")
    if len(parts) != 3 or not all(TOKEN.fullmatch(p) for p in parts):
        return False
    try:
        def unique_pairs(pairs):
            obj = {}
            for key, val in pairs:
                if key in obj:
                    raise ValueError("duplicate JSON member")
                obj[key] = val
            return obj

        def decode(part):
            raw = base64.b64decode(
                part + "=" * (-len(part) % 4), altchars=b"-_", validate=True
            )
            return json.loads(raw, object_pairs_hook=unique_pairs)

        header, payload = decode(parts[0]), decode(parts[1])
        return (
            isinstance(header, dict)
            and header.get("alg") in {"HS256", "RS256", "ES256", "EdDSA"}
            and isinstance(payload, dict)
            and payload.get("role") == "anon"
        )
    except (ValueError, UnicodeError, RecursionError):
        return False


def secure_url(name, value):
    if not URL.fullmatch(value):
        return False
    try:
        parsed = urlsplit(value)
        host = parsed.hostname
        if not host or not all(
            re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?", part)
            for part in host.split(".")
        ):
            return False
        if parsed.port is not None and not 1 <= parsed.port <= 65535:
            return False
        if parsed.netloc.endswith(":") or parsed.username or parsed.password:
            return False
        if any(part in {".", ".."} for part in parsed.path.split("/")):
            return False
        if name == "SUPABASE_URL" and parsed.path not in {"", "/"}:
            return False
        return not any(prefix in parsed.path for prefix in SECRET_PREFIXES)
    except ValueError:
        return False


def validate(raw, template=False):
    """Return only fixed messages and line numbers, never configuration text."""
    if len(raw) > MAX_BYTES:
        return ["configuration exceeds size limit"]
    try:
        content = raw.decode("ascii")
    except UnicodeError:
        return ["configuration must use plain ASCII literals"]
    if any(ord(c) < 32 and c not in "\r\n\t" for c in content) or "\x7f" in content:
        return ["configuration contains control characters"]
    errors, seen, configured = [], set(), set()
    for number, original in enumerate(content.split("\n"), 1):
        line = original.strip(" \t\r")
        if not line:
            continue
        if line in COMMENTS:
            continue
        if line.startswith("#"):
            errors.append(f"line {number}: use only template comments; comments are bundled")
            continue
        name, sep, value = line.partition("=")
        if not sep or name not in NAMES:
            errors.append(f"line {number}: unsupported or malformed assignment")
            continue
        if name in seen:
            errors.append(f"line {number}: duplicate {name}")
            continue
        seen.add(name)
        if not value:
            continue
        configured.add(name)
        if template:
            errors.append(f"line {number}: template {name} must be blank")
            continue
        # No quotes, interpolation, escapes, inline comments, or whitespace.
        if name in URL_NAMES:
            valid = secure_url(name, value)
        elif name == "SUPABASE_PUBLISHABLE_KEY":
            valid = public_supabase_key(value)
        else:
            valid = bool(TOKEN.fullmatch(value)) and not value.startswith(SECRET_PREFIXES)
        if not valid:
            errors.append(f"line {number}: {name} is not an allowed public literal")
    if ("SUPABASE_URL" in configured) != ("SUPABASE_PUBLISHABLE_KEY" in configured):
        errors.append("Supabase URL and public key must be configured together")
    # Optional routes send the current user's token; independent CAD is allowed
    # to remain disabled at runtime. No network requests are made here.
    return errors


def inspect(path, template=False):
    try:
        if path.is_symlink() or not path.is_file():
            return ["configuration must be a regular, non-symlink file"]
        with path.open("rb") as handle:
            return validate(handle.read(MAX_BYTES + 1), template=template)
    except OSError:
        return ["configuration could not be read"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", nargs="?", type=Path, default=ROOT / ".env")
    parser.add_argument("--template", action="store_true", help="require blank values")
    args = parser.parse_args()
    errors = inspect(args.path, args.template)
    if errors:
        for error in errors:
            print(f"FAIL: {error}")
        return 1
    print("PASS: client configuration structure (no values printed; no network)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
