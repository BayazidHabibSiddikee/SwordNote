# Undergraduate control-systems mathematics roadmap

SwordNote will teach general-purpose mathematics and small, offline,
educational LTI models. The visualizers calculate actual values, distinguish
exact and approximate results, and report limits. This is not a controller
deployment or a hardware/plant validation tool.

Curriculum map informed by the topic outlines of [MIT 6.302 Feedback
Systems](https://ocw.mit.edu/courses/6-302-feedback-systems-spring-2007/pages/syllabus/),
[MIT 2.14 Analysis and Design of Feedback Control
Systems](https://www.ocw.mit.edu/courses/2-14-analysis-and-design-of-feedback-control-systems-spring-2014/pages/syllabus/),
and [University of Michigan Control Tutorials: System
Analysis](https://ctms.engin.umich.edu/CTMS/index.php?example=Introduction&section=SystemAnalysis).
The worksheets below are original examples, not imported textbook exercises.

## Sequential implementation targets

1. **Implemented in Stage 107: spectral foundations.** For real 2×2
   matrices: characteristic polynomial, trace, determinant, discriminant,
   rational eigenvalues/eigenvectors, radical and complex roots, repeated
   and defective roots. Exact continuous Hurwitz and discrete Schur
   boundary classification, autonomous sample response and phase plane.
2. **Implemented in Stage 108: differential equations and transfer functions.** Model linear
   first-/second-order linear ODEs with original classroom examples.
   Initial conditions vs zero-state response, Laplace transforms and
   inverse transforms of bounded rational functions, poles/zeros,
   transfer functions (block algebra follows in a later stage). Distinguish cancellation and
   internal modes, properness, variable units.
3. **Implemented in Stage 109: time domain.** First/second order step, impulse and free response,
   damping ratio, natural frequency, time constants, overshoot and explicit
   10–90% rise/settling metrics with analytical envelope bounds; exact
   zero-state final value. Feedback tracking error follows later.
4. **Stages 110–111 implement block algebra and Routh stability.** Series, parallel and negative/positive feedback
   exact block algebra, characteristic equations and Routh–Hurwitz table including
   zero first-column/all-zero row cases, continuous/discrete boundary
   conditions. Scope: mathematical textbook examples.
5. **Stages 112–113 implement complex frequency response, Bode magnitude/phase, and exact crossover classification.** See BODE_FREQUENCY_MATHEMATICS.md and FREQUENCY_CROSSOVER_MATHEMATICS.md. Stage 114 adds conjugate Nyquist compact frequency loci and exact critical-point hits (NYQUIST_COMPLEX_RESPONSE_MATHEMATICS.md). Stage 115 adds the exact algebraic Nyquist criterion with open/characteristic root counts and explicit contour limitations (NYQUIST_CRITERION_MATHEMATICS.md). Stage 116 adds exact frequency extrema and DC-relative half-power bandwidth (RESONANCE_BANDWIDTH_MATHEMATICS.md). Stage 117 adds exact global crossover candidates and qualified gain/phase margins (MARGIN_MATHEMATICS.md).
6. **Stages 118–119: exact classroom root-locus families and real-factor geometry.** See ROOT_LOCUS_MATHEMATICS.md and LOCUS_GEOMETRY_MATHEMATICS.md. Classical compensation remains future work. Bounded rational examples,
   pole trajectories as a mathematical parameter varies, asymptotes and
   breakaway conditions; PI/PD/PID and lead/lag concepts, saturation as
   a classroom nonlinear model, comparisons and student hints.
7. **Stages 120–123: bilateral z-transform, discrete sequences, exact recurrence, Schur stability and classroom RC sampling.** See Z_TRANSFORM_MATHEMATICS.md and DIFFERENCE_EQUATION_MATHEMATICS.md. See UNIT_CIRCLE_MATHEMATICS.md. See RC_SAMPLING_MATHEMATICS.md for same-time numerical method comparisons. z-transform, discrete dynamics,
   sampling/aliasing, difference equations, discretized classroom
   transfer functions and Schur/Jury tests.
8. **State-space extension.** A/B/C/D dimensions, forced versus
   autonomous response, similarity transformation, controllability/
   observability ranks, modal analysis, simple estimator and state
   feedback mathematics as standalone examples; introductory-only
   optimal-control concepts if validated. No arbitrary high-order
   black-box solver claims.

Every completed lesson should have a written entry path, actual numerical
reference tests, honest figures, responsive UI, saved notebook snapshot
and report. Treat unsupported syntax as unsupported.

## Stage 107 written entries

- `State: continuous [[0,1],[-2,-3]]; x0=[1,0]; t=5`:
  λ = −1, −2, asymptotically stable.
- `State: continuous [[0,-1],[1,0]]; x0=[1,0]; t=6`:
  ±i, bounded rotation (marginal).
- `State: discrete [[0.5,0],[0,0.8]]; x0=[1,1]; n=10`:
  both poles inside unit disk.
- `State: discrete [[1,1],[0,1]]; x0=[0,1]; n=6`:
  defective repeated unit pole, grows as (k,1).
- `Eigen: [[2,1],[1,2]]` opens the same eigenvalue worksheet with an
  explicitly editable continuous default initial state (1,0), horizon 5.

Finite 2×2 matrix and two coordinates only, inputs use existing canonical
decimal limits. Trace/determinant/discriminant and boundary stability use
exact rationals. Rational eigenvalues have independently verified exact
real directions; irrational and complex roots have symbolic eigenvectors; real plotted
directions use approximate normalization with a residual check; complex pairs have no real eigendirections. Equivalent repeated
scalar matrices display two independent basis directions rather than
pretending they are the only eigenvectors.

Continuous samples use a 2×2 matrix exponential formula and exact rational
modal coefficients when available; discrete samples use successive matrix
products. Display range and frequency-sampling guard can withhold a
figure, without changing exact spectrum/stability. Stiff fast transient
detail between samples is not established. Pole plane and phase plane
have common coordinate scales; discrete points are not interpolated as
continuous trajectories. These models have no external input or feedback
loop yet. They are not full control-system synthesis or simulation.

Snapshot saves original input and canonical edited model, computes outputs
again on decode, and uses the existing owner-scoped library/archive/report.
