# SwordNote — the polymath's study workspace

**Product and engineering roadmap | December 23, 2026**

## 1. Think like a student, not a feature list

A polymath student is curious across fields, but time, memory, attention and
money are limited. The same person may study calculus in the morning, circuits
and chemistry in class, biology in the afternoon and a design project at night.
The problem is not a lack of animation demos. It is losing continuity between
reading, writing, understanding, testing, connecting and remembering.

SwordNote should be a **single learning notebook where an idea can become a
working, editable model and then something the student remembers or uses in
another subject**. Pen and keyboard are peers; intelligence is a helper, not
the source of truth. The student controls the work.

### A representative study day

| Moment | Student need | What SwordNote must do |
|---|---|---|
| Before class | Resume a topic in seconds | Recent real notebooks, subject/project search, no mandatory sign-in |
| During class | Write freely without losing anything | Fast ink, typing eventually, autosave, undo, page organization, offline core |
| After writing F = mg | Understand why and how values change | Recognized line → validate → editable quantities → force arrow, graph, result |
| During maths practice | See a general equation, not a canned example | Graph y = x², sin(x), 1/x and multiple variables; label undefined regions and domains |
| During chemistry | Understand composition and reactions | Molecular representations, conserved atoms, balanced equations, stoichiometry; distinguish schematics from kinetics |
| While revising | Recall without seeing the answer | Student-authored cards, reveal only after recall, retry weak cards, later due-date scheduling |
| During an engineering project | Apply knowledge across fields | Reopen saved plots and parameters, link notes, calculations with units and assumptions |
| Before exams | See what is weak, not a vanity score | Local review queue based on attempts, export useful summaries, own source material |

No student should have to leave the note, find unrelated tools, copy a formula
into another app, and then reconstruct the original problem. A visualization
is valuable only if it stays attached to the learning context.

## 2. Product principles

1. **Notebook first.** A working local note is canonical. Every generated
   visual or study card is traceable to a note; never rewrite ink or text to
   fit a parser.
2. **One connected learning loop.** Capture → clarify → visualize → experiment
   → explain in your own words → recall → connect → apply. Each action leads
   back to the student's work.
3. **Accuracy before spectacle.** Validated maths and science models; expose
   quantities, assumptions, units and domain. Unsupported input gets a useful
   explanation, not a plausible-looking scene. A reaction schematic is not a
   mechanism; a sampled plot is not a proof.
4. **Offline by default.** Core writing, recall, models and supported
   calculations work with no account or API subscription. The English
   handwriting model needs a one-time download. Make optional network
   features explicit.
5. **No feature sprawl.** Launch learning tools from the note, not a dashboard
   of disconnected widgets. Library, recall and visuals share context.
   Animation serves understanding, not decoration.
6. **Trustworthy and portable.** No destructive migration, cloud-only lock-in,
   fabricated sources, uncontrolled uploads or hidden paid requests. Self-rated
   recall is not proof of mastery. Preserve accessibility, scalable text,
   contrast, reduced motion and local backups.

## 3. Screen structure and learning experience

Retain the established Navy/Cyan design system and responsive Home, Notes,
Visualize and Settings shell. Phone uses bottom navigation, tablet uses a rail
and wider panes. A fifth tab is unnecessary until student usage justifies it.

- **Home — a useful study desk:** continue last note, real upcoming reviews
  when scheduling exists, quick capture, text-to-visualize, project shortlist.
  No fake streaks or due counts before real persisted data exists.
- **Notes — subject + project context:** searchable real records, recent notes,
  later user-controlled labels/folders/tags and backlinks. A circuit note may
  also be mathematics and physics. Direct entry to saved visuals and study cards.
- **Focused notebook:** preserve ink, typed text, diagrams, pages and history.
  Paper remains central. A small study tools tray provides recognition,
  visualize, pinned models, cards and optional help. Actions start from a
  selected line or explicit text, not silent interpretation of uncertain ink.
- **Visualize — a local STEM workbench:** one editable prompt, validation,
  equation/model, quantities and units, interactive diagram and numerical
  readout. Change parameters, compare, reset, save to source note.
- **Recall — actual study cards:** accessible from Home and notes.
  Show the question first, reveal the student's answer after recall.
  Current self-rating is session-only until durable scheduling exists.
- **Settings — trust:** offline readiness, storage and export, recognition,
  accessibility and optional providers. Sign-in, cloud sync and commercial
  APIs are not required for core learning.

The editable Canva UX board and earlier local HTML prototype remain design
references. Each new interaction gets a compact wireframe and layout review
at 360/390 dp and tablet widths. Sample design data must never be seeded into
real student records.

## 4. Coverage matrix: accurate breadth, not a fixed list

| Area | First reliable layer | Extend after its tests | Example learning link |
|---|---|---|---|
| Mathematics | Explicit function graphs, variable controls, discontinuities | Multiple curves, slopes/derivatives with stated method, local numeric solvers, vectors/matrices, calculus | Voltage vs current, energy vs velocity, rates of change |
| Physics | F=mg, F=ma, kinetic/P.E., Ohm, power, momentum, density, speed, Hooke; projectile and ideal pendulum | Unit-aware relationships, force diagrams, SHM/energy, basic circuits, pressure/fluids, waves and optics | Spring stiffness, sensors and conservation |
| Chemistry | Validated molecule geometries and conserved-atom reaction illustrations | Formula/molar mass, mole ratios, limiting reactant, concentration/dilution; traceable geometry; pH under assumptions | Gas laws and reaction quantities |
| Biology | Bundled diagrams and supported topic detection | Accurate labeled diagrams, comparisons, sequences and concept links; distinguish observed vs simplified | Diffusion/osmosis, energy and concentration |
| Engineering | Draw, reason with equations and annotate sketches | Verified dimensioned diagrams, units, data tables/plots, circuit and mechanism concepts; optional CAD only when configured | Integrate maths, physics, materials and design |
| Other subjects | General notes and study cards | Source excerpts/citations, timelines, concept maps, comparisons, typed outlines and links | History of science, language, economics/graphs |

The app must support broad study without claiming universal simulation.
Every new visual family needs a model definition, valid input ranges,
reference examples and rejection tests. Where no specialized model exists,
provide editable notes and a clear unsupported message, not invented outputs.
Focus on educational, non-hazardous scenarios; no automatic control of
real-world hardware or safety-critical engineering.

## 5. Implementation contract

**Keep the foundation.** Local SQLite notes, Riverpod, current Flutter UI,
CanvasNote strokes/diagrams/flashcards and offline parser/renderer are the base.
Do not replace the architecture merely to add tools. Verified branch 08 has
note-linked offline cards and 96 tests; branch 07 hardened saves, and branch 05
has actual equation computation. These are source-level tests, not physical
handset acceptance.

### Visual learning architecture

Treat a visual as **data**, not generated code.

- Input: exact student text, editable normalized parse, explicit choice where
  ambiguous. Preserve source. Multi-problem text needs selection.
- Model registry: validated identifier/schema version → variables, units,
  bounds, equations, assumptions, renderer type and numerical evaluator.
- Saved snapshot: note identity/owner, original input, model type/version,
  learner values, axis/domain or simulation controls. Store bounded structured
  fields, not executable code or untrusted HTML. Distinguish sample defaults
  from learner-entered values.
- Renderer: graphs, diagrams, molecular schematics, animated models with pause
  and reset, driven by the same computation. Offline renderer requires no API.
- Recovery: validate stored data again on load; display unsupported/corrupt
  snapshots with repair/remove options and preserve the note.
- Export: later output human-readable values, assumptions and diagrams in
  student-owned formats. No credentials in learning data.

Use additive persistence, migration tests and old note compatibility.
Note-linked content obeys local ownership, survives save/reopen, background,
failure/retry and optional cloud sync. Never drop newer data from an older
client; if not guaranteed, keep new objects local-only until a versioned
sync contract is ready. Never imply an untested migration is safe.

### Learning and assistance architecture

- Cards are student-owned. Optional AI drafts are reviewed before insertion and
  must not replace manual work.
- Recall scheduling uses real card history and transparent rules. Recall
  attempts are evidence, not a diagnosis or prediction.
- Project/topic links initially are explicit student-created links, never
  silently forced into a subject silo. Labels, backlinks and search precede
  fancy graph rendering.
- Future document reading uses explicit imports, local excerpts and citations
  to page/section. Network retrieval/AI only with an intentional provider and
  clear limits. Disconnected mode remains useful.

## 6. Sequential branches and gates

Continue from the exact tested base; source branches only. No APK rebuild,
final release, main merge, GitHub Actions, paid plan or billing action.

| Stage | Branch and scope | Definition of done |
|---|---|---|
| 00–05 | Design, shell, real note library, canvas, text visualization, formula engine | Existing verified source branches; 88 Flutter tests |
| 06 | Device packaging | Dev APK verified, but further packaging and device acceptance deferred |
| 07 | Notebook reliability | 92 tests: autosave, slow writes, failure/retry, background flush |
| 08 | Offline note-linked active recall | 96 tests: create/edit/remove/reopen cards, reveal answers, retry missed, original ink retained |
| 08b | Polymath roadmap | This product contract; align subsequent work with the learning loop |
| 09 / P1 | ui/09-visual-study-library: pin valid formula state and reopen it | Same equation, learner values, axis/domain and readout restored; invalid states rejected; old notes safe |
| 10 / P1 | ui/10-stem-coverage: expand formula, graph and chemistry families | Reference result + invalid domain per model, verified units, accurate visual, no API calls |
| 11 / P1 | ui/11-study-capture: typed note sections, explicit multi-subject tags and links | Typing and handwriting coexist; no recognition overwrite; search and persistence; old data intact |
| 12 / P2 | ui/12-revision-planner: durable recall scheduling and Home review access | Real cards due from verified history; correct day/clock handling; no invented mastery |
| 13 / P2 | ui/13-study-projects: backlinks, project collections, reusable experiment summaries | Link two disciplines and navigate both ways; rename/delete tested, notes standalone |
| 14 / P2 | ui/14-reading-sources: import and annotate study materials, local search/citations | Explicit imports only, accurate page/section anchors, readable phone/tablet layout, local persistence |
| 15 / P2 | ui/15-portfolio-export: usable notebooks and project outputs | Documented roundtrip/export, recovery, no credentials or unrelated data |
| 16 / quality gate | ui/16-learning-workspace-review: whole learning loop, accessibility, speed, security | Integrated journeys verified; device limitations recorded; no release until requested |

Priority 2 order can adapt when usage reveals a more useful next step. Do not
build a subscription screen just because an AI feature exists. No percentage
completion based on screens; measure actual capabilities.

## 7. Product-level acceptance

For each source branch: pinned dependencies, analyzer with no errors, full
local Flutter suite, targeted tests of new behavior and previous regression
coverage. Exercise real entry points rather than only units. Record the exact
commit, tree, test counts, numerical references, limitations and no paid calls.
Avoid unrelated refactors during persistence and migration work.

**Whole learner acceptance examples** (not all completed):

- Write a physics note, navigate to formula, set m=5 kg and g=9.81 m/s²,
  see 49.05 N, change mass, pin state, return to the same ink, close/reopen
  and restore the state; use it in another project.
- Graph y=1/x, explain the undefined point, contrast with y=x². Choose a
  variable, change its range, and restore the exact graph later.
- Enter a textbook chemical reaction; check atom counts and stoichiometric
  inputs with units/assumptions. Reject incompatible values.
- Create a card from the work, close/reopen, reveal after recall, practice
  missed cards, and see real next-due state once scheduling exists.
- Capture a non-STEM subject, add notes/citations and link to a related
  science topic without requiring an animation or AI.
- Stress rapid edits during slow saves, failed writes, backgrounding,
  migration of old records, malformed imported content, compact keyboard
  and large text, offline session. No silent data loss.
- Physical stylus, ML Kit and handset responsiveness require real-device
  acceptance later. Owner specifically deferred builds; software tests are
  not physical device results.

**End goal:** learn across disciplines from one durable, understandable
workspace. See and manipulate real relationships, keep experiments, connect
ideas, and return to what needs review. This is worth more than a hundred
standalone animations.
