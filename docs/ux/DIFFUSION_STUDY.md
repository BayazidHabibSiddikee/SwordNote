# Stage 27 — biology: diffusion and equilibrium

Type or select `Diffusion: left 80, right 20 mmol/L` in Text to visualize.
Explicit grammar preserves both initial concentrations, including zero, and
rejects additional conditions instead of guessing. The displayed default
exchange fraction is 15% per model step. Use the two starting concentration
sliders and exchange slider, play/pause, reset, or scrub any of 20 steps.
The two curves, concentration bars and numerical labels use the same evaluator.

Each chamber is well mixed, with equal fixed volume (1 L). A conceptual
fraction f of the concentration difference transfers between chambers per step:
L' = L - f(L - R), R' = R + f(L - R), with 0 <= f <= 0.5.
Both concentrations are nonnegative; total amount (L+R mmol) is constant.
The gradient decays by a factor of 1-2f per iteration. At f=0 no exchange
occurs; at f=0.5 both sides become equal in one step. For 80/20 at f=.15,
step 1 is 71/29 and step 2 is 64.7/35.3. The target is 50 mmol/L each.
This is not a measured time, cell membrane model, osmosis model, or clinical
prediction. Concentration inputs are limited to 0–1000 mmol/L. Slider changes
reset time. Original notebook text is untouched; persistence of this new
model is not implemented. No APIs, dependency changes, APK or release.
