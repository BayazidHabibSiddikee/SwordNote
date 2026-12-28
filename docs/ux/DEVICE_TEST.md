# SwordNote development-device readiness

This branch is deliberately not a release. Debug package:
`com.swordnote.swordnote.debug`, display name **SwordNote Dev**.
The production package is not signed using the debug certificate anymore. A
stable owner-controlled release key and explicit release choice are separate.
No cloud credentials, API keys, paid inference or billing are required.

## Android phone acceptance

1. Install the verified development APK on an ARM64 Android device. Launch
   offline, finish or skip introductory screens, and check bottom navigation.
2. Make a new note. Draw several strokes, change pen/eraser, undo and redo,
   save, close the note, reopen from the actual Notes library, and verify
   original ink is unchanged. Test Dark/Light paper and collapse/expand the
   study-tools tray without losing ink.
3. With Wi-Fi, use Settings → Set up handwriting to download the English model.
   After setup completes, switch to airplane mode. Write one of the formulas
   below, review actual recognized text and select the exact formula line.
4. F = mg: use mass 5 kg and gravity 9.81 m/s²; expected 49.05 N. Adjust
   mass to 10 kg; expected 98.10 N. Confirm the force direction and chart.
5. K = ½mv²: mass 2 kg, speed 3 m/s; expect 9 J; speed 4 m/s, expect 16 J.
   W = ½mv² must clearly show the net-work-from-rest interpretation.
6. V = IR and P = VI update when inputs change. y = 1/x has separate curve
   segments across the undefined point. y = x² and y = sin(x) plot correctly.
   Invalid input shows a useful error and no guessed model.
7. Check projectile and pendulum playback, molecular geometry and balanced
   reaction (N2 + 3H2 -> 2NH3), and an unbalanced equation rejection.
8. Return to the original note without losing ink. Reopen after killing the
   app; check it is still saved. Report any crash, cut-off controls, poor
   handwriting recognition, or device-specific lag.

## Verified in development before phone test

Branch 05: 88 Flutter tests passed, analyzer reports no errors.
Backend: 33 mocked tests passed separately, no paid calls. Widget checks include
simulated handwriting-to-formula handoff, live values, domain gaps, paper
contrast, navigation and note save/return. These are not physical handset
or actual ML Kit handwriting recognition results. Those require the phone above.

Record the build version, package, ABI, certificate, SHA-256 and actual
installation result before considering the development test complete.
