# SwordNote UI-first implementation plan

**Status:** development only. Do not produce a final app, publish a release, or
merge unverified branches. The approved working direction is a real, reliable,
offline-first learning notebook. The design prototype is an interaction and
layout reference, not production Flutter code and not proof of feature support.

## Inputs and design evidence

- Tested baseline: `text-visualization-dev`, commit
  `f3a0255b6151c4a8b4c33625175cb833bfd7ac7f` (67 Flutter tests, 33 mocked backend
  tests, no analyzer errors). Text interpretation and physics/chemistry models
  are real limited-domain functionality; no arbitrary AI-generated visualization.
- Editable reference: [SwordNote-UX-Prototype.html](SwordNote-UX-Prototype.html).
  Nine screens, navigation, note search/empty state, note-to-visualizer handoff,
  sample projectile controls, 360 px layout, 390 px layout and desktop review
  were exercised in Chromium without JavaScript errors.
- Open the HTML offline in a browser. It deliberately uses sample notes and
  mockup controls; never copy sample notes into the shipped database. The graph
  screen and redesigned shell are proposals. A PDF screen deck was provided
  to the owner. Figma's Starter editing-call limit prevented authoring the
  native editable file; do not require an upgrade.

## UX contract

- Home, Notes, Visualize and Settings are primary tabs; editors and visualization
  results are focused routes that preserve navigation and note state.
- Let users start offline without signing in. Local data and a truthful model
  readiness message precede optional account/Pro features. No paid request,
  billing change, or required server credential is introduced.
- Theme: dark study space (#0B1220), surface (#111D2F), elevated surface
  (#19283C), border (#2A3B52), cyan action (#38BDF8), text (#F3F7FA),
  secondary text (#A6B7CA); light paper (#F6F8FC) only after safe canvas
  color and contrast handling. Use a legible platform font offline rather than
  depending on runtime font fetches. 16/24 dp spacing, 12–20 dp radii, 48 dp touch
  targets, accessible contrast, responsive 360/390 dp and large screens.
- Preserve note save semantics, recognized text, ownership, existing account
  checks, undo/redo, local SQLite and all existing free features. No destructive
  database migration or forced export. No fabricated content or unsupported
  physics/chemistry outputs.
- Motion is helpful only: pause/reset, scrub where appropriate; honor reduced
  motion; never imply chemistry kinetics or mechanism using an atom-count schematic.

## Sequential branches

Each next branch starts from the *verified commit* of the preceding branch.
Keep main unchanged. A branch is not complete until its new functional tests
and all existing regressions pass. Do not create a PR that triggers Actions
while the user is keeping costs zero; use local tests. Record exact commit and
unverified device-specific requirements.

| Order | Branch | Scope | Acceptance gate |
|---|---|---|---|
| 00 | `ui/00-design-plan` | Design, interaction contract and test plan only | Nine design screens reviewed; 360/390 dp and desktop mock navigation tested |
| 01 | `ui/01-navigation-foundation` | Theme tokens; app shell and navigation; honest onboarding/local mode; preserve existing routes | Launch offline, tabs work at 360×760 and tablet, back behavior does not discard notes, Flutter full test suite and analyzer pass |
| 02 | `ui/02-notebook-library` | Home recent notes and continue action from actual SQLite; searchable note library, filters, loading/empty/error states | Create/read/reopen real records, search and empty states; no demo notes; database schema and existing note ownership preserved |
| 03 | `ui/03-canvas-workspace` | Focused canvas toolbar, readable paper and drawing contrast, collapsible recognized-text tray, safe save and undo | Stroke/eraser/undo/redo/zoom and persistence tests; compact canvas visible while tray and keyboard open; actual stylus/touch test pending |
| 04 | `ui/04-text-visualization` | Design-matched composer and validated typed/recognized input; controls, rejection, and editable parameters | No server; 67 existing tests plus focus/keyboard/error/overflow tests; one supported problem and one rejected input work end to end |
| 05 | `ui/05-visualization-workbench` | Reliable local explicit-function graphing with domain gaps, physics results, balanced chemistry, consistent controls | Numeric sample reference values, discontinuities, domain validation, atom conservation, correct labels and play/pause/reset/scrub; no guessed outputs |
| 06 | `ui/06-device-stability` | Build a development APK only after earlier branches pass; physical ARM64 tests and offline performance | Clean tester install under debug package, first ink model download over Wi-Fi, airplane-mode note reopen/recognition/graph, compact layout, no crashes/data loss; verified signature/hash/version. No stable release key or public release without a later user decision. |

## Verification checklist

For each branch, run pinned Flutter dependencies (`flutter pub get --offline
--enforce-lockfile` when cached), analyzer, and `flutter test --no-pub`.
Distinguish widget simulation from on-device tests. For graphing, do not simply
connect all sampled finite points across undefined intervals: segment or clip
curves defensibly, expose the domain, and reject invalid syntax or unsupported
functions. For reaction animation, validate counts before rendering and never
claim numerical reaction rates or feasibility. For the UI, inspect compact
and tablet true layouts, not only screenshot mockups.

For final readiness (not requested now), require stable signing, physical phone
smoke, optional backend authorization and security verification, and explicit
owner release decision.

## Formula-first scope clarification (owner, 2026-12-23)

Projectile motion is only an example. A student writing formulas such as
`F = mg` or `W = 1/2 mv²` must be able to visualize the relationship while
working in their notebook. The visualization architecture must not be a list of
navigation links to four hard-coded demonstrations.

Branch 04: normalize supported equations from typed or handwritten text, offer
individual recognized formula lines when a note contains several, and expose
editable variable roles, units and values. Do not overwrite the ink or auto-run
guessed handwriting. Show a contextual visualization action and preserve the
original note while the student explores the result.

Branch 05: add a safe, extensible formula engine. Recognized formula families map
to a validated scene specification (no generated executable code); separate
mathematical expression evaluation from rendering. Initial scenes include
weight `F=mg` (mass, local gravitational acceleration, force arrow in N),
Newton's second law `F=ma`, kinetic energy `K=½mv²` (or work W = change in
kinetic energy only under stated initial-rest assumptions), gravitational
potential energy `E=mgh`, Ohm's law `V=IR`, electrical power `P=VI`, simple
function graphs and existing projectile, pendulum, molecule and reaction models.
Provide meaningful units and bounds, edit mass/speed/gravity/current/etc,
recompute immediately, label sample values rather than pretend the student
supplied them, and allow selection of a valid independent variable for a
relationship graph. Ambiguous symbols require clarification; generic supported
pure math can use a 2D plot; unknown or dimensionally invalid formulas must be
reported rather than inventing a scene. Each formula family needs independent
numerical reference and rendering tests.

Reference supplement: [Formula-Examples.html](Formula-Examples.html) demonstrates
the intended weight and kinetic-energy interaction with labeled sample inputs.
The prototype was checked in Chromium (5 kg × 9.81 = 49.05 N; changing mass to
10 kg gives 98.10 N; 2 kg at 3 m/s gives 9 J and at 4 m/s gives 16 J).
These are design examples, not an integrated app feature yet.


## Study-first continuation (owner clarification, 2026-12-23)

Do not build additional APKs or rush a release. The development package exists
but physical device acceptance and all release work are deferred. Continue
from the verified source branches and prioritize learning quality and durability.

| Order | Branch | Scope | Acceptance gate |
|---|---|---|---|
| 07 | `ui/07-notebook-reliability` | Serialize local saves, persist recognized text with its ink, debounce idle edits and flush on background/exit | Slow writes cannot lose newer revisions; failure retains dirty state; regressions and lifecycle widget tests |
| 08 | `ui/08-study-cards` | Offline manual flashcards and active-recall sessions using actual notes, no AI required | Create/edit/review/reopen; hidden answers until reveal; no cloud calls |
| 09 | `ui/09-visual-study-library` | Save and reopen validated visualization inputs/parameters in study context | Same formula and values restored; no fake simulations or note loss |
| 10 | `ui/10-stem-coverage` | Extend independently verified math, physics and chemistry models based on common learning needs | Reference results, units, domain errors, animation truthfulness; compact/tablet review |

Each checkpoint is source-only and tested locally. The earlier device build does
not establish live handset handwriting quality. Preserve existing notes, and
avoid automatic external model requests or billing.

## Polymath study product contract

The owner clarified that SwordNote should be planned from the perspective of
a student who learns across disciplines, not a release-driven collection of
STEM demos. See [POLYMATH_STUDY_ROADMAP.md](POLYMATH_STUDY_ROADMAP.md) for the
connected learning loop, cross-subject coverage, versioned model approach,
branch sequence, and product acceptance criteria. It supersedes the previous
short continuation table for branches 09 onward. APK and final-release work
remain deferred.
