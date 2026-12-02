# Engineering Standards

## 1. Feature status labels

Use these terms consistently in issues, pull requests, and documentation:
- **Implemented:** code exists and acceptance tests pass on a declared target.
- **Experimental:** prototype exists but has known gaps or lacks full validation.
- **Planned:** approved direction with no complete implementation yet.
- **Deferred:** intentionally postponed; not part of current phase.
- **Rejected:** evaluated and intentionally not pursued.

A scaffold, mock response, placeholder screen, or successful compile is not proof that a user-facing capability is implemented.

## 2. Definition of ready

Before implementation, a feature proposal must state:
- user problem and target learner;
- exact supported workflow;
- in-scope and out-of-scope behavior;
- dependencies and alternatives considered;
- data/privacy implications;
- performance and accessibility constraints;
- acceptance tests and known limitations.

## 3. Definition of done

A feature is not done until:
- acceptance criteria pass;
- unit and integration tests are added where applicable;
- static analysis and formatting pass;
- errors and unsupported inputs are handled;
- offline behavior is defined;
- data migration/export implications are addressed;
- documentation and feature status are updated;
- performance is measured on at least one representative low/mid-range target where relevant.

## 4. Scientific correctness

Every calculation or simulation must document:
- equations or algorithm references;
- units and dimensional assumptions;
- valid input ranges;
- coordinate frames and sign conventions;
- approximation and solver tolerances;
- edge cases and failure behavior.

Use known analytical cases and independent reference calculations. For numerical tools, define tolerances rather than expecting bit-for-bit equality across platforms. Add property tests for invariants where possible.

A visually convincing animation is not evidence of a correct model.

## 5. AI quality

- Separate recognition, routing, execution, validation, explanation, and rendering.
- Validate model outputs against strict schemas.
- Require abstention for ambiguous or unsupported requests.
- Never give models unrestricted tool access.
- Keep a held-out evaluation set and record regressions.
- Measure unsafe tool selection, not only overall accuracy.
- Preserve a deterministic fallback for core workflows.
- Do not train or download a model into the repository without a documented license, size, and distribution plan.

## 6. Privacy and offline behavior

- Do not upload notebook contents by default.
- Explain exactly what data an optional online feature sends.
- Provide a clear opt-in action before sending private content.
- Do not require account creation for local note-taking.
- Test airplane-mode workflows and recovery from interrupted sync/downloads.

## 7. Repository hygiene

- Keep generated build artifacts, model weights, datasets containing personal information, and secrets out of Git.
- Use lockfiles for reproducible application dependencies.
- Pin or constrain external model/tool versions and document update procedures.
- Keep experimental CAD and future chemistry code isolated from the stable math/physics core.
- Prefer small, reviewable pull requests with a clear purpose.
- Update the roadmap only when scope or evidence changes.

## 8. Release gates

Before a public release:
- supported platforms and minimum requirements are declared;
- fresh-install and upgrade paths are tested;
- data loss, crash, and security issues are triaged;
- offline capability is accurately described;
- licenses for code, fonts, icons, models, and datasets are reviewed;
- known limitations are published;
- backups and exports are tested.
