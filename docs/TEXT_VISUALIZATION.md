# Text-to-visualization development milestone

This is a local, deterministic interpreter and renderer, not an LLM that invents
animations. Type a supported problem from Home → Text to visualize, or use
Visualize text below a recognized handwritten note. Review and edit the exact
recognized text before generating. The feature never sends the prompt to a
service and never executes generated code.

## Supported input

| Input example | Result |
| --- | --- |
| Projectile at 20 m/s at 30 degrees | Real constant-gravity trajectory; range ≈ 35.32 m, editable speed/angle |
| A ball is thrown at 72 km/h at 30 degrees | Identical SI speed and trajectory |
| Pendulum length 150 cm amplitude 12 degrees | Small-angle oscillation; period ≈ 2.46 s |
| Show the molecular geometry of NH3 | Approximate trigonal pyramidal geometry, 107° |
| N2 + 3H2 -> 2NH3 | Validated count-preserving atom rearrangement |
| CH4 + 2O2 -> CO2 + 2H2O | Independently parsed equation, not a stored animation |
| H2 + O2 -> H2O | Explicit unbalanced-equation error, no animation |

Unicode subscripts and arrows are accepted. Formulas preserve capitalization.
Projectile speed is 1–100 m/s, angle 1–89°; pendulum length is 0.1–10 m and
amplitude 1–20°. Physics assumes constant Earth gravity, no resistance, and
level-ground launches; extra numeric values or unsupported conditions are
rejected rather than ignored. Reaction input is limited to neutral, simple
unparenthesized formulas, at most eight groups and 32 atoms per side. Reaction
animation is an atom bookkeeping illustration, **not** chemical geometry,
kinetics, a reaction mechanism, or feasibility prediction. Molecular geometry
uses four individually defined structures; arbitrary molecules are not guessed.

## Validation and release gates

- Parser validates units, assignment, bounds, elements and balance before
  constructing a visualization request. Renderer reads values from that request.
- Tests cover equivalent units, trajectory and pendulum equations, molecular
  bond angles, atom conservation at intermediate frames, malformed inputs,
  compact screen navigation, and the handoff from a fake handwriting recognizer.
- Actual device handwriting recognition needs the English model download once
  and a real-phone check; no claim of physical-device testing from widget tests.
- No final app or public release is part of this milestone. Keep signing,
  credentials, and billing separate until the user requests release.
