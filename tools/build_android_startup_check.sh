#!/usr/bin/env bash
# Build only a separate debug diagnostic APK. No release publishing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ $# != 1 || ! "$1" =~ ^[1-9][0-9]*$ ]]; then
  echo 'Usage: FLUTTER_BIN=flutter tools/build_android_startup_check.sh BUILD_NUMBER' >&2
  exit 2
fi
number="$1"
flutter_bin="${FLUTTER_BIN:-flutter}"
python_bin="${PYTHON_BIN:-python3}"
sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
test -n "$sdk"
build_tools="$sdk/build-tools/36.0.0"
"$python_bin" tools/check_client_config.py .env
"$python_bin" -c 'from pathlib import Path; from sys import exit; rows=[x.strip() for x in Path(".env").read_text().splitlines() if x.strip() and not x.strip().startswith("#")]; exit("Diagnostic APK requires blank cloud settings") if any(x.partition("=")[2] for x in rows) else print("PASS: offline diagnostic config")'
# Flutter (not plain dart pub get) must generate native plugin metadata.
"$flutter_bin" --no-version-check --suppress-analytics pub get --offline --enforce-lockfile
"$python_bin" - <<'PY'
import json
from pathlib import Path
data=json.loads(Path('.flutter-plugins-dependencies').read_text())
native={p['name'] for p in data['plugins']['android'] if p.get('native_build') and not p.get('dev_dependency')}
required={'jni','jni_flutter','shared_preferences_android','sqflite_android','flutter_secure_storage','google_mlkit_digital_ink_recognition','google_mlkit_commons','file_selector_android','webview_flutter_android'}
if missing:=required-native: raise SystemExit(f'Missing native plugins: {sorted(missing)}')
print('PASS: Flutter generated required native plugin metadata')
PY
export ORG_GRADLE_PROJECT_swordnoteStartupDiagnostic=true
"$flutter_bin" --no-version-check --suppress-analytics build apk --debug --target-platform android-arm64 --no-pub --build-name "1.0.0-startup.$number" --build-number "$number"
apk=build/app/outputs/flutter-apk/app-debug.apk
"$python_bin" tools/verify_android_apk.py "$apk"
"$build_tools/apksigner" verify --verbose --print-certs "$apk"
"$build_tools/zipalign" -c -P 16 4 "$apk"
badging="$("$build_tools/aapt2" dump badging "$apk")"
grep -q "package: name='com.swordnote.swordnote.startupcheck'" <<< "$badging"
grep -q "versionCode='$number'" <<< "$badging"
grep -q 'application-debuggable' <<< "$badging"
echo 'PASS: signed diagnostic APK artifact gates. Physical launch remains unverified.'
