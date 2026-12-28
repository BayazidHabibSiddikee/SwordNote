# Inverse and graph challenge (Stage 159)

The circuit exam practice screen offers **Direct calculations** and
**Inverse and graph challenge** from the practice-type menu. The menu is
available before the first checked answer/hint and after a completed set.
The challenge contains six questions:
- Infer an unknown R₂ from supply voltage, total current and R₁, for
  series and parallel connections.
- Infer the supply voltage from two resistors and total current.
- Infer equivalent resistance from a real plotted current vs voltage line,
  with the coordinate values also provided as text for accessibility.

Worked solutions use algebraic rearrangement, current subtraction and the
reciprocal of graph slope. The answer is hidden until an answer is accepted
or the student explicitly reveals it. Existing hints, scoring, interactive
review, fresh sets and explicit repeats still work. No network, additional
model or download is required.

The provided current values are rounded to six significant figures and
clearly marked approximate; the answer is checked within 1%. Verification
reconstructed the answers from the displayed values, independently from
the known component values, for all six fixed questions and 50 fresh sets
(306 challenge questions). Each regenerated corresponding answer rejects
the previous answer. An actual Flutter landscape widget test selects
challenge mode, reveals four questions, checks the graph answer and opens
the matching interactive explorer. The existing direct practice regression
covers 320dp and 200% text.

Scope is ideal two-resistor circuits, not arbitrary circuit networks,
hardware wiring advice or a validated assessment. No APK or physical-device
test is included.
