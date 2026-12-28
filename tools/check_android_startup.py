"""Read-only-data startup gate for an installed SwordNote Dev APK over ADB.

Launches the app, observes accessibility hierarchy, and returns a failure if
onboarding/home is not visible. Does not clear data, stop the app, or upload logs.
"""
import argparse
import subprocess
import time
import xml.etree.ElementTree as ET
import uuid

PACKAGE = "com.swordnote.swordnote.debug"
DIAGNOSTIC_PACKAGE = "com.swordnote.swordnote.startupcheck"


def classify_hierarchy(xml, package=PACKAGE):
    """A logo, spinner, or retry page is never a passing launch."""
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return "unavailable"
    labels = " ".join(
        node.get("text", "") + " " + node.get("content-desc", "")
        for node in root.iter("node")
        if node.get("package") == package
        and node.get("visible-to-user", "true") != "false"
    ).casefold()
    if "could not open local settings" in labels and "retry startup" in labels:
        return "settings_error"
    if "opening swordnote" in labels and "preparing your private study workspace" in labels:
        return "starting"
    if "skip intro" in labels and any(marker in labels for marker in (
        "write it your way", "your notes can do more", "study with your notes",
    )):
        return "onboarding"
    if "new note" in labels and "home" in labels:
        return "home"
    return "not_ready"


def adb(serial, *args, timeout=20):
    return subprocess.run(["adb", "-s", serial, *args], capture_output=True,
                          timeout=timeout, check=True).stdout


def select_device(serial):
    rows = subprocess.run(["adb", "devices"], capture_output=True, text=True,
                          timeout=10, check=True).stdout.splitlines()[1:]
    available = [row.split()[0] for row in rows
                 if len(row.split()) >= 2 and row.split()[1] == "device"]
    if serial:
        if serial not in available:
            raise RuntimeError("selected device is not authorized or connected")
        return serial
    if len(available) != 1:
        raise RuntimeError("connect exactly one authorized Android device, or use --serial")
    return available[0]


def run_gate(serial, timeout_seconds, package=PACKAGE):
    activity = f"{package}/com.swordnote.swordnote.MainActivity"
    adb(serial, "shell", "am", "start", "-W", "-n", activity, timeout=40)
    # Unique temporary file, removed even if the check errors. Do not retain
    # or print UI contents (they can include student notebook titles).
    path = f"/data/local/tmp/swordnote-startup-{uuid.uuid4().hex}.xml"
    end = time.monotonic() + timeout_seconds
    state = "unavailable"
    try:
        while time.monotonic() < end:
            try:
                adb(serial, "shell", "uiautomator", "dump", path, timeout=15)
                state = classify_hierarchy(adb(serial, "exec-out", "cat", path), package)
            except (subprocess.SubprocessError, OSError):
                state = "unavailable"
            if state in {"onboarding", "home", "settings_error"}:
                return state
            time.sleep(1)
        return state
    finally:
        try:
            adb(serial, "shell", "rm", "-f", path)
        except (subprocess.SubprocessError, OSError):
            pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--diagnostic", action="store_true", help="launch the separate SwordNote Startup Test app")
    parser.add_argument("--serial", help="ADB serial when more than one device is connected")
    parser.add_argument("--timeout", type=int, default=45, choices=range(10, 121),
                        metavar="10–120")
    args = parser.parse_args()
    try:
        serial = select_device(args.serial)
        result = run_gate(serial, args.timeout, DIAGNOSTIC_PACKAGE if args.diagnostic else PACKAGE)
    except (subprocess.SubprocessError, OSError, RuntimeError):
        print("FAIL: ADB device or startup observation unavailable. No app data was cleared.")
        return 2
    if result in {"onboarding", "home"}:
        print(f"PASS: visible SwordNote {result} detected on device.")
        return 0
    print(f"FAIL: SwordNote startup gate: {result}. No app data was cleared.")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
