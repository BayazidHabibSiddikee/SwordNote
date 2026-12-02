# SwordNote

**See it. Understand it. Experiment with it.**

SwordNote is a local-first scientific notebook designed to help learners build correct mental models of mathematics and physics. It connects notes, symbolic reasoning, numerical tools, explanations, and interactive visualizations in one workspace.

> SwordNote is a long-term educational software project. The repository currently contains an early Flutter application scaffold and experimental services; the product described here is the target, not a claim that every capability is already implemented.

## Product principles

1. **Understanding over answer generation.** Help learners see why a result is true, not only what the result is.
2. **Correctness before spectacle.** Visualizations must represent the underlying mathematics or physics faithfully, expose assumptions, and use correct units.
3. **Local-first, online-optional.** Core learning workflows should work offline wherever practical. Online assistance must be optional, transparent, and never the only way to access essential features.
4. **Free core learning tools.** Do not place essential note-taking, mathematics, physics, or visualization capabilities behind a subscription.
5. **Multiple representations.** Connect symbolic, graphical, geometric, physical, verbal, and experimental views of the same concept.
6. **Progressive scope.** Build and validate mathematics first, physics second. Do not expand into every STEM discipline at once.

## Product scope

### Initial focus
- A reliable notebook/editor with free writing and structured scientific blocks.
- Mathematics: expressions, equations, functions, graphs, algebra, calculus foundations, vectors/matrices, and selected statistics.
- Physics: begin with mechanics and kinematics, then energy, waves, and introductory electricity/circuits.
- Interactive visualizations driven by validated, typed scientific data.
- Explanations at adjustable levels, with explicit assumptions and links to the source note.
- A tool-routing layer that chooses from approved, deterministic tools rather than inventing calculations.

### Later, only after the core is proven
- Chemistry and molecular visualization.
- More advanced physics domains.
- Classroom, lesson-sharing, and collaboration features.
- Desktop and Android distributions after the web experience is dependable.

### Not part of the initial product
- General-purpose CAD generation or a CAD editor. Keep CAD experiments isolated; do not let them distort the mathematics/physics architecture.
- A broad “all STEM subjects” launch.
- Training a foundation model from scratch.
- Mandatory cloud inference or subscription-gated essential features.

## Current repository status

The codebase is an early Flutter/Riverpod scaffold. It includes a canvas direction, math-related dependencies, Android JNI scaffolding, and a FastAPI service currently focused on experimental sketch-to-CAD generation. The latest native build change explicitly allows builds without a vendored llama.cpp checkout. Therefore:

- Treat the canvas, math, native inference, chemistry, and CAD areas as prototypes until each has tests and documented acceptance criteria.
- Do not describe handwriting recognition, offline LLM inference, scientific validation, or CAD generation as production-ready without end-to-end evidence.
- The current Flutter/Android-oriented implementation does not yet settle the previously chosen web-first delivery direction. Resolve that with a small architecture spike before a major rewrite.
- The CAD backend is an experiment, not the core SwordNote backend.

See [Product Vision](docs/PRODUCT_VISION.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Engineering Standards](docs/ENGINEERING_STANDARDS.md), and [Decision Log](docs/DECISIONS.md).

## Development sequence

1. Validate the product thesis and the smallest useful learning workflow.
2. Establish the document model, scientific data contract, tool registry, and test strategy.
3. Deliver a dependable notebook and mathematics workflow.
4. Add the explanation and visualization pipeline with correctness checks.
5. Add physics domains incrementally.
6. Add local model assistance only where it demonstrably improves the experience.
7. Expand to classroom workflows and additional platforms.

The roadmap is milestone- and evidence-driven, not deadline-driven. Taking a year or longer is acceptable; shipping a trustworthy learning tool matters more than shipping a large feature list.

## Development

This repository currently uses Flutter and Dart. Start by checking the installed Flutter/Dart versions and the current project status before changing dependencies:

```bash
flutter --version
dart --version
flutter pub get
flutter analyze
flutter test
```

Run the app on a supported target:

```bash
flutter run
```

These commands describe the current scaffold; web support, native inference, and backend integration must be verified on their actual target environments.

## Contribution rule

Every substantial feature should have:
- a user problem and a bounded use case;
- a technical design and explicit assumptions;
- measurable acceptance criteria;
- unit, integration, and where relevant numerical/property tests;
- an offline/failure behavior;
- accessibility and performance considerations;
- documentation of what is implemented versus planned.

Do not add a new subject area or model simply because it is interesting. First prove that it improves the learning workflow and can be maintained.

## License

A project license has not yet been selected. Do not assume that the repository or its model assets are open for unrestricted reuse until a license and third-party asset policy are added.
