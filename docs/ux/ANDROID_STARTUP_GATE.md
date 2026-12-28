# Stage 147: investigate Android splash-screen stall

A phone tester reported that the Stage 145 test APK stayed on its logo.
The APK signature, archive checks and host widget checks in that release did
not establish that it rendered a frame on Android. Do not treat those checks
as evidence of physical startup.

The published Dart entry point waits for optional configuration, optional
Supabase initialization, and required shared preferences before calling
`runApp`. A hung or rejected platform settings call can therefore prevent
the first app frame. This is a reproducible source-level weakness, **not a
confirmed diagnosis of the specific phone** without that device's logs.

The corrected entry point immediately mounts a Flutter startup screen before
starting asynchronous initialization. Settings have an 8-second bound, and
failure gives a visible retry without clearing data or pretending settings
were recovered. Optional configuration and account initialization have
bounded waits; an unavailable optional dependency does not block offline
onboarding. A late config/SDK result does not promote the app to an account.
A device on which the native Flutter engine never renders can still remain
on the Android splash; inspect device logs rather than guessing.

The fixed entry point produces value-free startup logs at the Dart entry
point, first-frame callback and dependency readiness/failure. These are
diagnostics, not proof that the physical display rendered.

## Required device acceptance

Before publishing another APK as install-tested:

1. Verify exact artifact identity, signature, checksum and blank public
   service settings; keep previous test data intact.
2. Install on an actual supported ARM64 Android device and start from a
   clean *process*, not by clearing notebooks. Obtain consent to use the
   device or have the owner launch it. Verify initial onboarding or Home
   is visibly interactive within a bounded time; a retry or spinner fails.
3. With the test APK installed and ADB connected/authorized, on the computer
   run `python3 tools/check_android_startup.py`. The tool launches the debug
   package and polls the accessibility hierarchy for onboarding/Home markers.
   It does not force-stop, clear data, print notebook titles, or upload logs.
   It removes only its own temporary UI dump. If already on a different app
   page, return to Home first. It fails on startup error, logo, timeout,
   missing device or inaccessible hierarchy. Synthetic hierarchy tests are not
   device evidence. A visual check still matters.
4. If opening fails, obtain the app process's filtered Logcat locally (do
   not share unrelated logs). On Linux/macOS with an authorized connected
   device and the app still running:

   ```sh
   pid="$(adb shell pidof -s com.swordnote.swordnote.debug | tr -d '\r')"
   if [ -n "$pid" ]; then
     adb logcat -d --pid="$pid" -s flutter AndroidRuntime
   else
     echo "SwordNote process not running; inspect just its crash report."
   fi
   ```

   The owner can review/redact output before sharing the relevant startup
   lines. Do not clear storage to diagnose a splash stall. A changed debug
   signing key may require backup/recovery before reinstalling.
5. Open a notebook, write and save, reopen it, and run the physical checks in
   [DEVICE_READINESS.md](DEVICE_READINESS.md). Only then call the device
   smoke test passed; handwriting accuracy remains a separate measurement.

No new APK or production release is produced by this source-fix stage.
