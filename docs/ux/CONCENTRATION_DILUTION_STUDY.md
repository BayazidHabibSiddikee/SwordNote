# Stage 25 — concentration and dilution from formula text

Type or choose a recognized line such as `Concentration of NaCl` or
`Dilution of C6H12O6` in the notebook's Text to visualize entry.
The explicit prefix opens a local worksheet based on the already verified
formula composition and CIAAW atomic-weight reference.

Students enter solute grams or moles and initial/final total solution volumes
independently in L or mL. Conversion is explicit: M = estimated molar mass,
n = m/M, c = n/V, and theoretical mass concentration = m/V. The model keeps
solute amount constant, reports initial and final concentrations and the
volume ratio, and shows relative concentration bars and a sampled inverse
curve on a linear volume axis. Sampling is logarithmically spaced to resolve
steep changes while all plotted x coordinates remain linear in actual volume.
Example: one mole in 0.5 L has 2 mol/L; with final volume 2 L the theoretical
concentration is 0.5 mol/L, factor 4. Zero solute has zero concentrations and
no relative percentage bars. Equal volumes give one point rather than a
fabricated curve.

Inputs are bounded (amount 0–1e6; nonzero >= 1e-9; each solution volume
1e-6–1e6 L after conversion). Nonfinite, underflow, unsupported compositions,
zero/negative volume and a smaller final volume fail closed. Switching a unit
reinterprets the entered number rather than silently rewriting it.
The model is arithmetic only: no proof of dissolution or solubility,
activity, pH, physical preparation, safety or reaction mechanism. Use the
same amount of a theoretical homogeneous solute and typed total volume, not
a solvent-volume recipe.

No paid inference, dependency change, APK, production release or main merge.
Source input remains unchanged; this worksheet is transient and saving it as
a permanent visual pin is a separate stage. Physical device testing remains.
