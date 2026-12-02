# SwordNote Decision Log

This file records decisions that materially affect product scope or architecture. New decisions should include context, alternatives, consequences, and a review trigger.

## SN-ADR-001 — Product purpose

- **Status:** Accepted
- **Decision:** SwordNote is a scientific learning notebook focused on helping learners build correct mental models through connected notes, deterministic tools, explanations, and interactive visualizations.
- **Context:** A generic AI notes app or answer generator does not address the core learning problem.
- **Consequence:** Features must support understanding and experimentation, not merely produce content.

## SN-ADR-002 — Initial subject scope

- **Status:** Accepted
- **Decision:** Mathematics first; physics second. Chemistry is deferred until the core pipeline is proven. Biology is outside the initial scope.
- **Consequence:** Do not build parallel subject systems in the MVP. Build shared contracts and validate them in mathematics before adding physics.

## SN-ADR-003 — Platform sequence

- **Status:** Accepted direction; implementation choice pending
- **Decision:** Web first, then desktop and Android.
- **Context:** The product should be broadly accessible and should not require a high-end mobile device to use its core features.
- **Consequence:** The current Flutter/Android-oriented scaffold must be evaluated against the web-first direction before major feature investment. A small architecture spike must compare Flutter Web with a web-native client. No wholesale rewrite until evidence is available.

## SN-ADR-004 — Local-first, online-optional

- **Status:** Accepted
- **Decision:** Core note-taking and essential learning tools should work locally/offline wherever practical. Online model assistance is optional and must be transparent.
- **Consequence:** Core math/visualization features cannot depend on a remote LLM. Model availability must never block opening or editing notes.

## SN-ADR-005 — Hybrid editor

- **Status:** Accepted
- **Decision:** Combine free writing with structured scientific blocks.
- **Consequence:** The document format must represent both freeform content and typed objects such as equations, plots, diagrams, and experiments.

## SN-ADR-006 — AI orchestration pipeline

- **Status:** Accepted target architecture
- **Decision:** Recognition → intent/context → constrained tool routing → deterministic execution → validation → explanation and visualization.
- **Consequence:** A model is not the calculator, simulator, or validator. Tool outputs must be typed, versioned, and testable.

## SN-ADR-007 — Specialized router model

- **Status:** Accepted as a future experiment, not an MVP dependency
- **Decision:** Start with deterministic routing rules. Collect a labeled evaluation dataset and benchmark small models before fine-tuning a specialized SwordRouter.
- **Consequence:** No model training until the tool registry, schemas, baseline, dataset, and evaluation metrics exist. Do not assume a model below 4B parameters will meet latency and quality requirements on all devices.

## SN-ADR-008 — Access and sustainability

- **Status:** Accepted
- **Decision:** Essential learning features remain free and are not subscription-gated.
- **Consequence:** Explore voluntary support, institutional partnerships, sponsorship, and optional hosted services rather than paywalling core learning functionality.

## SN-ADR-009 — CAD scope

- **Status:** Accepted
- **Decision:** General-purpose CAD generation is not part of the initial SwordNote product.
- **Context:** CAD is a substantial independent engineering workflow and would distract from validating the mathematics/physics learning system.
- **Consequence:** Keep the existing sketch-to-CAD backend and CAD screen as isolated experiments. Do not treat them as a dependency of the core learning architecture. Revisit only with a separate product proposal.

## SN-ADR-010 — Model and engine selection

- **Status:** Open
- **Decision:** No final LLM, math engine, physics solver, or rendering stack is selected by this document.
- **Next step:** Benchmark candidates against representative tasks, licenses, platform support, correctness, memory, latency, and maintainability before committing.
