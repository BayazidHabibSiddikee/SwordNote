# Stage 100 — learning workflow quality gate

Source-only milestone built on the Stage 99 expanded offline physics tutor.

## Acceptance scope

* All nine original physics questions are reached through the actual notebook
  saved-study library, visualization composer and physics example picker.
  Answers are independently specified using the source quantities (not
  generated from the tutor's expected answer list): weight/mass 10 kg,
  force/acceleration 4 m/s², kinetic energy/speed 4 m/s, resistance 5 Ω,
  pressure/area 2 m², electrical power/current 2.5 A, density/volume 0.4 m³,
  momentum/mass 4 kg and wave speed/wavelength 3 m.
* Enter wrong substitutions, use progressive hints without revealing an
  answer, then complete and explicitly save the attempt. Check the immutable
  original evidence, focused single-step retry and editable study report.
* Exercise exact linear, fractional, distinct/repeated quadratic, identity,
  contradiction, and real/irrational/no-real-root classifications through
  the actual algebra practice entry point.
* Test compact 360×760 logical-pixel viewports plus a 1024×768 tablet at
  135% text scale. Verify these routes do not produce Flutter exceptions.
* Independently validate all recorded answers at the SQLite persistence
  boundary, capture and restore a mixed practice archive under another
  owner, and export only a deliberately selected study report.

## Privacy regression

An account-owned notebook previously blocked unauthorized writes after an
account change, but an open nested study route could still display its
private question, saved answers or report. The notebook now closes its
active visualization/library route and descendants on profile loss/change,
returning to the existing notebook-unavailable screen. The original
notebook and saved attempts remain unchanged. A library reload triggered
while the route closes no longer results in an unhandled owner-check
failure. Guest notebooks retain the original guest access semantics.

## Limits

These tests exercise the real Flutter widgets and the host SQLite storage
bridge; they are not a physical Android/iOS test. They do not establish
handwriting recognition accuracy, cover arbitrary prose, or turn the tiny
deterministic tutor into a trained neural model. No APK, dependencies,
network inference, paid service, main-branch merge, or chemistry expansion
is part of this milestone.
