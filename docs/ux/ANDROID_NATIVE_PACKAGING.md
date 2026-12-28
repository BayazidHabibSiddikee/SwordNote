# Stage 148: Android 16 JNI startup packaging fix

The owner provided app-specific Logcat from an Infinix X6886 running Android
16. Flutter initialized the Dart VM, then SharedPreferencesAndroid threw
`Failed to load dynamic library at path: libdartjni.so` before the old main
could draw. The earlier bounded-startup fix prevents an indefinite native
splash, but cannot replace a missing native plugin.

The exact public Stage 145 APK (SHA-256 verified) was independently inspected:
its ARM64 directory contained Flutter, PDFium and the PDFium gate, but no
`libdartjni.so`. Its DEX files also lacked the JNI, SharedPreferences and
SQLite plugin class definitions. The build had used a cold checkout prepared
with **Dart** pub get and `flutter build --no-pub`, without Flutter's generated
Android plugin dependency metadata. Flutter pub get with the same locked
packages creates this metadata and includes the JNI and other native plugins.
No dependency downgrade or new inference provider is needed.

## Gates before delivering the next diagnostic

- Always run pinned `flutter pub get --offline --enforce-lockfile` (or
  the locked public dependency setup on a fresh machine) before an Android
  build. Do not substitute plain Dart pub get. Android settings fail closed if
  the Flutter plugin manifest or any critical plugin project is missing.
- The diagnostic shell entry point is
  `tools/build_android_startup_check.sh 148`. It explicitly regenerates and
  checks native plugin metadata, requires blank optional cloud settings, then
  uses the pinned Android SDK/JDK/Gradle configuration. It does not publish.
- The artifact audit rejects the exact failed APK: checks required native libs,
  ARM64 ELF machine and type, JNI dynamic dependency closure (with readelf),
  actual DEX class definitions, blank embedded config and ZIP CRC. APK signing,
  16 KB ZIP alignment and the diagnostic package identity are additionally
  checked by the build command. This is not a physical launch test.
- The diagnostic app uses `com.swordnote.swordnote.startupcheck`, labelled
  SwordNote Startup Test, instead of the ordinary debug ID. It installs
  alongside the failed public APK without uninstalling it, wiping its data or
  needing the previous debug signing key. The diagnostic has its own local
  notebook database and is not the production app.
- The owner launches it while the phone is connected and runs
  `python3 tools/check_android_startup.py --diagnostic` to verify visible
  onboarding/Home. Only an actual device pass plus basic notebook saving
  qualifies the new package as install-tested. Keep the public pre-release
  explicitly unverified until actual device success.

The previously published artifact stays unchanged. A diagnostic GitHub
pre-release may distribute the checked package for the owner’s manual test;
it is not a production release or proof of physical launch.
