# SwordNote Target Architecture

This document describes the intended architecture. It is not a claim that all components currently exist.

## 1. Architectural principles

- Domain logic must not depend on Flutter widgets or a particular presentation framework.
- Scientific computation must be deterministic and testable wherever possible.
- Models may interpret, route, and explain; trusted tools calculate and simulate.
- All components communicate through versioned, typed contracts.
- Rendering must be derived from validated data, not untrusted free-form model output.
- Local functionality must remain useful when models, servers, or networks are unavailable.
- Keep the first implementation modular, not distributed. Do not introduce microservices without a demonstrated need.

## 2. Logical layers

```text
Presentation / Notebook UI
          |
Document Model + Local Persistence
          |
Learning Orchestrator
  |       |        |
Input   Tool     Explanation
Parsing Registry  Service
  |       |
Intent   Deterministic Domain Engines
Routing  (Math / Physics)
          |
     Validation Layer
          |
   Scientific Result IR
       /         \
Visualization   Explanation
 Renderer        Composer
       \         /
       Linked Learning Workspace
```

The diagram is logical, not a deployment requirement. On-device and optional remote components may implement the same interfaces.

## 3. Document model

A notebook should be a structured document rather than a flat canvas bitmap. The model should support:
- document metadata and schema version;
- pages/boards or an infinite workspace;
- text, strokes, images, equation blocks, diagrams, plots, and experiment blocks;
- stable object identifiers and spatial/layout metadata;
- references between source notes and derived results;
- provenance for generated or computed content;
- undo/redo operations and recoverable autosave.

Store source content separately from derived outputs. A derived graph should be reproducible from its source expression and parameters.

Define migrations before the document format becomes widely used. Export/import must not depend on a live model service.

## 4. Input recognition

Inputs may include typed text, mathematical notation, handwriting, diagrams, and imported images.

Recognition output must include:
- extracted candidate content;
- type and location of each recognized element;
- confidence or uncertainty;
- alternatives where ambiguity matters;
- provenance linking output to source regions.

Never silently turn a low-confidence symbol into a certain equation. Let the learner confirm or correct recognition before executing consequential calculations.

## 5. Tool registry and routing

Every executable tool must register:
- stable tool ID and version;
- subject/domain and supported operations;
- input/output schemas;
- preconditions and supported ranges;
- units and sign conventions;
- resource/time limits;
- validation strategy;
- known limitations and failure modes.

The router produces a constrained plan, for example:
- intent;
- subject and concept;
- selected tool ID;
- validated arguments;
- missing information;
- confidence and abstention reason.

The router cannot provide arbitrary shell commands, arbitrary URLs, or unrestricted code. Unknown or unsupported tasks must produce a safe abstention or a clarification request.

Start with deterministic routing rules. A specialized SwordRouter model is a later optimization and must be evaluated against the rule-based baseline.

## 6. Scientific Result IR

Use a versioned, typed intermediate representation as the contract between domain engines, validators, explanation services, and visualization renderers.

A result should capture:
- schema version and result ID;
- concept/domain;
- source references;
- variables with names, values, units, and semantic roles;
- input parameters and constraints;
- assumptions, coordinate frames, and sign conventions;
- outputs and uncertainty/error estimates where available;
- solver/tool name and version;
- validation status and validation evidence;
- visualization specifications and supported interactions;
- warnings, limitations, and reproducibility metadata.

Do not use a single untyped JSON blob as a substitute for a schema. Validate every payload at boundaries and version the contract.

### Illustrative shape (not a final schema)

```json
{
  "schema_version": "0.1",
  "domain": "physics.mechanics",
  "concept": "projectile_motion",
  "inputs": [],
  "assumptions": ["uniform gravitational field", "no air resistance"],
  "outputs": [],
  "units_system": "SI",
  "tool": {"id": "physics.projectile_solver", "version": "0.1"},
  "validation": {"status": "passed", "checks": []},
  "visualizations": [{"type": "trajectory_2d", "data_ref": "outputs"}],
  "warnings": []
}
```

## 7. Domain engines

### Mathematics
Use deterministic symbolic and numerical engines for parsing, algebra, solving, differentiation/integration where supported, and evaluation. A candidate Python service may use SymPy/NumPy/SciPy; a web-first client may use a compatible WASM or TypeScript engine. Select only after a platform spike and benchmark.

### Physics
Use domain-specific solvers with explicit assumptions. Compare numerical solutions against analytic solutions or trusted reference cases wherever possible. Do not let a general LLM invent physical equations or simulation behavior.

### Visualization
Renderers consume validated visualization specifications. Prefer the simplest representation that accurately communicates the concept. Interactive controls must state which parameters are changed and which assumptions are held constant.

## 8. Explanation service

The explanation service receives validated result objects plus the learner's requested level and context. It should:
- explain the result in plain language;
- connect symbols to physical or mathematical meaning;
- show steps only when supported by the engine;
- distinguish facts, assumptions, approximations, and analogies;
- cite the relevant note objects and tool outputs;
- ask a question or offer an experiment where useful.

A model-generated explanation is not a validation mechanism.

## 9. Local-first execution and optional online services

Preferred execution order:
1. local deterministic tool;
2. local model for tasks where it is useful and supported;
3. optional online assistance only with user-visible disclosure and consent.

The app must have useful no-model behavior. Do not block note editing, basic math, or saved visualizations while downloading model weights.

Before choosing a 3–4B model, benchmark:
- RAM and storage requirements;
- cold start and time-to-first-token;
- tokens/second and battery impact;
- quantization quality on the actual routing/explanation task;
- performance across low-end, mid-range, and high-end devices;
- model license and redistribution terms.

## 10. Platform strategy

The product direction is web first, followed by desktop and Android. The current repository is Flutter-based and contains Android-specific JNI scaffolding. This is an architectural mismatch to resolve deliberately.

Phase 0 must compare:
- Flutter Web and its suitability for canvas/stylus, accessibility, scientific rendering, and local model integration;
- a web-native client with shared domain packages;
- reuse of existing Flutter UI versus selective migration.

Do not rewrite the app based only on preference. Build a small vertical spike and compare performance, developer experience, offline storage, input support, and model execution. Keep domain contracts portable so the UI decision does not contaminate scientific logic.

## 11. Security and safety boundaries

- Treat imported documents, images, and model outputs as untrusted input.
- Never execute model-generated code in the main application process.
- Prefer fixed, allow-listed tools with strict schemas and resource limits.
- If code execution is ever required for an advanced feature, use a separately designed sandbox with no ambient filesystem/network privileges.
- Avoid sending private notes to a remote service without explicit user consent.
- Keep secrets out of client applications and repository history.

## 12. Observability and testing

Record local diagnostic events without collecting note content by default. Provide opt-in diagnostics where needed.

Test at multiple levels:
- unit tests for parsers, document operations, and domain calculations;
- property tests for mathematical invariants and unit conversions;
- golden/reference tests for visualization geometry;
- integration tests for the complete note → tool → validation → explanation/render path;
- offline and failure-mode tests;
- performance and memory tests on representative hardware.
