#!/usr/bin/env bash
# Source-only verification; never package, deploy or install dependencies.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ "${1:-}" == "--help" ]]; then
  echo 'Usage: FLUTTER_BIN=flutter PYTHON_BIN=python3 tools/verify_source_readiness.sh'
  echo 'Requires cached Flutter 3.50.4, locked packages, native test tools and backend test dependencies.'
  echo 'Does not build an APK, install dependencies, or contact production services.'
  exit 0
fi
if [[ $# != 0 ]]; then echo 'Unknown argument; use --help.' >&2; exit 2; fi
flutter_bin="${FLUTTER_BIN:-flutter}"
python_bin="${PYTHON_BIN:-python3}"
# Never inspect or print values in a tracked credential file.
if [[ -n "$(git ls-files -- .env)" ]]; then
  echo 'FAIL: .env is tracked. Remove it from the index and review exposure before proceeding.' >&2
  exit 1
fi
git check-ignore -q .env || { echo 'FAIL: .env must be ignored.' >&2; exit 1; }
"$python_bin" tools/check_client_config.py --template .env.example
"$python_bin" tools/check_client_config.py .env
export CI=true FLUTTER_SUPPRESS_ANALYTICS=true
"$flutter_bin" --no-version-check --suppress-analytics --version --machine |
  "$python_bin" -c 'import json,sys; v=json.load(sys.stdin); sys.exit("FAIL: expected Flutter 3.50.4") if v.get("frameworkVersion")!="3.50.4" else print("PASS: pinned Flutter 3.50.4")'
"$flutter_bin" --no-version-check --suppress-analytics analyze --no-pub --no-fatal-infos --no-fatal-warnings
"$flutter_bin" --no-version-check --suppress-analytics test --no-pub --reporter expanded --concurrency=8
"$python_bin" -m unittest discover -s test/storage -p 'test_*.py'
"$python_bin" -m unittest discover -s test/tools -p 'test_*.py'
(
  cd backend
  "$python_bin" -m unittest -q test_ai_router test_billing_router test_cad_backend test_mathpix_router test_math_solver_router
)
# Catch accidental changes to the tracked lockfile and changes to config while tests ran.
git diff --exit-code -- pubspec.lock
"$python_bin" tools/check_client_config.py .env
echo 'PASS: source-only checks. Physical-device, real handwriting and cloud staging gates are not certified.'
