# SwordNote — Product Vision

## 1. The problem

Learners can copy formulas and memorize procedures while still not understanding what a concept means. Static notes often separate a definition, an equation, a graph, and a real-world phenomenon even when they describe the same thing. Some learners can imagine these relationships; others need a concrete representation. Even confident learners can build an incorrect mental model.

SwordNote should make those relationships visible and testable.

## 2. Product promise

**See it → Understand it → Experiment with it.**

A learner writes or enters an idea. SwordNote identifies the mathematical or physical structure, selects an appropriate verified tool, produces a result, explains it, and links it to a useful visualization. The learner can change parameters and observe what changes.

SwordNote is not intended to be an answer vending machine. It is a learning workspace that helps users construct, inspect, challenge, and correct mental models.

## 3. Target users

Initial users:
- secondary and university learners studying mathematics and introductory physics;
- engineering students who need to connect equations with physical meaning;
- independent learners who benefit from interactive, self-paced exploration.

Teachers and institutions are important future users, but classroom management is not an MVP dependency.

## 4. Core experience

The editor is the foundation. It should combine:
- free writing, typing, drawing, and annotation;
- structured blocks for equations, plots, diagrams, variables, and experiments;
- a contextual side panel for explanations and visualizations;
- links between source notes, assumptions, calculations, and rendered results.

A user should be able to select an equation in a note and inspect its graph, parameters, domain, units, and interpretation without losing the original context.

## 5. Learning representations

A concept may be represented in several complementary ways:
- **Symbolic:** equations, transformations, and derivations.
- **Graphical:** plots, vectors, fields, and geometric relationships.
- **Physical:** a model of the real phenomenon and its assumptions.
- **Intuitive:** a plain-language explanation of what changes and why.
- **Experimental:** interactive controls that let the learner vary inputs and observe outputs.
- **Comparative:** connect two representations and show which quantities correspond.

Representations must agree with one another. An analogy may introduce an idea, but it must not be presented as a literal physical model when it is not one.

## 6. Subject strategy

### Mathematics — first
Start with a narrow, testable sequence:
1. arithmetic and algebraic expressions;
2. equations and inequalities;
3. functions, domains, ranges, and 2D graphs;
4. coordinate geometry and vectors;
5. limits and introductory differentiation;
6. integration and applications;
7. matrices and selected probability/statistics.

Do not attempt every branch at once. Prioritize the topics that can be represented reliably and used in real learner workflows.

### Physics — second
Build on the mathematics foundation:
1. units, dimensions, and measurement;
2. one-dimensional and two-dimensional kinematics;
3. Newtonian mechanics and free-body diagrams;
4. work, energy, momentum, and power;
5. oscillations and waves;
6. introductory electricity and circuits;
7. later: fields, optics, and thermodynamics.

Each physics feature must state its model assumptions and valid operating range.

### Later subjects
Chemistry may follow once the document model, tool pipeline, and validation practices are stable. Biology is explicitly out of the initial scope. CAD is a separate product concern and should not be a launch dependency for SwordNote.

## 7. AI philosophy

AI should coordinate and explain reliable tools, not replace them.

The intended pipeline is:
1. **Input recognition:** parse typed text, equations, handwriting, diagrams, and images. Preserve uncertainty.
2. **Intent and context:** determine the subject, concept, requested operation, and missing information.
3. **Tool routing:** choose an approved tool and produce a typed execution plan.
4. **Deterministic execution:** run symbolic mathematics, numerical solvers, plotting, or domain-specific simulations.
5. **Validation:** check outputs, units, assumptions, ranges, and numerical tolerances.
6. **Explanation and visualization:** generate a learner-appropriate explanation and render the validated result.
7. **Learning feedback:** invite the learner to predict, modify, compare, and explain.

A small specialized router model may eventually be fine-tuned for tool selection. It is not a prerequisite for the first useful release. Begin with explicit rules and a tested tool registry, collect representative cases, benchmark candidate models, and train only if measured results justify it.

## 8. Local-first and accessibility

- Core note editing and essential mathematics workflows should not require an account or network connection.
- Local inference is preferred when it is practical on the user's device.
- Online models may be offered as optional assistance with clear disclosure of data sent.
- A device that cannot run a language model must still be able to use deterministic math and visualization features.
- Benchmark low-memory devices, startup time, battery use, latency, keyboard-only use, screen readers, and touch/stylus input.
- Do not promise that a 3–4B model will run well on every device. Test quantized model sizes and hardware classes.

## 9. Business and access principles

Essential learning features should remain free and usable without a subscription. Optional donations, institutional sponsorship, educational partnerships, or paid hosted services may support maintenance, but must not make offline note-taking, core math tools, or core visualizations inaccessible.

## 10. Product success measures

Measure learning usefulness, not just AI usage:
- percentage of core workflows completed without network access;
- correctness rate of supported symbolic and numerical operations;
- visualization agreement with reference cases;
- time to create and revisit a linked note/equation/visualization;
- learner ability to answer a short transfer question after an interaction;
- frequency of corrected misconceptions;
- crash-free sessions, startup time, memory use, and battery impact;
- accessibility task completion.

Do not optimize for the number of generated explanations or the number of supported subjects.

## 11. Non-goals

- replacing teachers or textbooks;
- claiming that a visualization proves a theory;
- unrestricted code execution from model output;
- training a general-purpose foundation model;
- adding subjects before the existing ones are trustworthy;
- using 3D animation when a clear 2D diagram or graph is more accurate.
