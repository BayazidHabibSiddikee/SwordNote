# SwordNote Roadmap

This roadmap is intentionally not tied to fixed calendar deadlines. A phase is complete when its exit criteria are met, not when a date arrives. A one-year or longer development cycle is acceptable.

## Roadmap rules

- Keep one primary product objective per phase.
- Finish and validate a narrow workflow before expanding the subject list.
- Prefer a working, tested vertical slice over a large collection of placeholders.
- Every feature must distinguish **implemented**, **experimental**, **planned**, and **deferred**.
- Do not start model training before a deterministic baseline, tool contracts, and evaluation dataset exist.
- Revisit estimates after each phase; do not treat this roadmap as a promise of delivery dates.

## Phase 0 — Repository and product baseline

**Goal:** Know what exists, what works, and what the first product actually is.

Work:
- Inventory Flutter app, Android JNI code, backend, assets, tests, and build workflows.
- Run formatting, static analysis, tests, and builds on the current supported targets.
- Record known failures and remove misleading feature claims from documentation.
- Decide web-first technical direction through a small comparison spike; preserve the current prototype until evidence supports a migration.
- Establish issue labels, architecture decision records, and feature-status conventions.
- Select a project license and document third-party model/code asset obligations.

Exit criteria:
- Reproducible setup instructions.
- A baseline test/build report.
- A feature inventory with implemented/experimental/planned status.
- An approved platform decision and migration plan, if needed.

## Phase 1 — Learning workflow and document foundation

**Goal:** Make notes reliable before adding ambitious AI features.

Work:
- Define the notebook document format and versioning/migration strategy.
- Support text, freehand strokes, images, equation blocks, and basic diagrams.
- Persist documents locally with autosave, recovery, export, and import.
- Define selection, linking, undo/redo, zoom, and navigation behavior.
- Create accessibility and keyboard/stylus interaction requirements.
- Build sample notebooks used as regression fixtures.

Exit criteria:
- A learner can create, edit, close, reopen, export, and import a notebook without data loss.
- Document format is versioned and tested.
- Basic editor performance is measured on target hardware.
- No AI dependency is required for ordinary note-taking.

## Phase 2 — Mathematics core (first complete subject)

**Goal:** Deliver a dependable mathematics learning loop.

Work:
- Define the first supported math topics and supported expression grammar.
- Implement parsing, symbolic transformations, equation solving, and domain checks using deterministic engines.
- Add 2D function plotting with explicit axes, domains, discontinuities, and units/labels where relevant.
- Link equations and graph objects to their source notes.
- Add step explanations only where the underlying operation is known and validated.
- Build a reference test suite with exact cases, edge cases, and numerical tolerances.

Exit criteria:
- Users can enter supported expressions, inspect parsed structure, solve supported problems, and plot supported functions.
- Unsupported or ambiguous input is reported honestly rather than guessed.
- Reference cases pass across supported devices.
- Numerical and symbolic results have regression tests.

## Phase 3 — Shared scientific engine and visualization contract

**Goal:** Prevent features from becoming disconnected one-off generators.

Work:
- Define a versioned intermediate representation (IR) for concepts, variables, units, assumptions, inputs, outputs, provenance, and visualization specifications.
- Define a tool registry with schemas, capability declarations, preconditions, limits, and failure modes.
- Separate tool execution from rendering and explanation.
- Add validation for units, dimensions, domains, numerical tolerances, and input bounds.
- Build visualizations from structured data, never by asking an LLM to invent arbitrary chart code.
- Add deterministic replay fixtures so a saved experiment can be reproduced.

Exit criteria:
- At least two different tools consume/produce the shared contract.
- One validated result can drive both an explanation and a visualization.
- Invalid inputs, unsupported domains, and solver failures are handled predictably.
- Every rendered result can be traced to inputs, tool version, and assumptions.

## Phase 4 — Explanation and learning feedback

**Goal:** Explain validated results at multiple levels without fabricating facts.

Work:
- Add explanation templates for the first mathematics topics.
- Support intuitive, step-by-step, formal, and visual explanations.
- Add “explain another way” while preserving the same validated facts.
- Detect known misconceptions using explicit rules and curated examples before using model-based classification.
- Add prediction prompts and small transfer questions after experiments.
- Make uncertainty and unsupported interpretations visible.

Exit criteria:
- Explanations are grounded in structured tool outputs.
- Known misconception test cases are handled correctly.
- Explanations distinguish assumptions from facts.
- Learners can move between note, equation, explanation, and visualization without losing context.

## Phase 5 — Physics core

**Goal:** Extend the same trusted system to introductory physics.

Work:
- Start with units, dimensions, and kinematics.
- Add vector diagrams, motion graphs, and parameterized experiments.
- Add free-body diagrams and Newtonian mechanics after kinematics is validated.
- Add energy, momentum, waves, and introductory circuits in separate sub-milestones.
- State idealizations, sign conventions, coordinate frames, and valid ranges.
- Compare simulation outputs against analytic solutions and trusted reference cases.

Exit criteria:
- Each released physics domain has documented assumptions and validation tests.
- Graphs, diagrams, numerical results, and explanations agree.
- Learners can vary parameters and understand which assumptions remain fixed.

## Phase 6 — Local AI and SwordRouter

**Goal:** Add model assistance only where it improves usability.

Work:
- Establish a rule-based router baseline using the tool registry.
- Create a versioned dataset of realistic user inputs, intended tool plans, ambiguous cases, and out-of-scope requests.
- Include adversarial, malformed, multilingual, and incomplete inputs.
- Benchmark small open models for routing quality, latency, memory, licensing, and device compatibility.
- Fine-tune a specialized router only if it outperforms the baseline on a held-out evaluation set.
- Keep tool permissions allow-listed; never execute arbitrary model-generated code.
- Add optional explanation-model support after tool outputs are validated.
- Test local inference on low-end and mid-range devices; retain a no-model fallback.

Exit criteria:
- Routing precision/recall and unsafe-routing rates are measured.
- The model can abstain and ask for clarification.
- No essential math workflow depends on model availability.
- Model weights, licenses, quantization, and hardware requirements are documented.

## Phase 7 — Reliability, privacy, and release readiness

**Goal:** Make the core product dependable for real learners.

Work:
- Threat model local storage, imported files, model assets, and optional online requests.
- Add privacy controls, clear network disclosures, and data export/deletion.
- Add crash reporting only with transparent consent and a privacy-preserving policy.
- Complete accessibility, localization, and performance reviews.
- Add automated CI for formatting, analysis, tests, and supported builds.
- Test backup/recovery, migrations, corrupted files, offline behavior, and long sessions.
- Write user documentation and a transparent limitations page.

Exit criteria:
- Release checklist passes on the declared target platforms.
- No known critical data-loss or security issues.
- Performance budgets and minimum device requirements are published.
- Users can understand what runs locally and what leaves the device.

## Phase 8 — Expansion

Only after the mathematics and physics core is stable:
- classroom and teacher workflows;
- collaboration and lesson sharing;
- chemistry and molecular visualization;
- desktop packaging and Android polish;
- advanced physics and additional visualization types.

Each expansion receives its own proposal, validation plan, and exit criteria. Biology and general-purpose CAD remain outside the committed roadmap until a separate product case is approved.

## Suggested milestone cadence

Use review points rather than deadlines:
- **End of each phase:** demo, test report, unresolved risks, and decision to proceed or revise.
- **Every few milestones:** revisit product scope and technical debt.
- **Before any major rewrite:** compare migration cost against a working prototype and preserve useful behavior.

## Current priority

The next engineering task is Phase 0: inventory the actual repository, verify the existing build/tests, document the prototype status, and run the web-platform architecture spike. Do not begin large-scale model training or add more subject modules before this is complete.
