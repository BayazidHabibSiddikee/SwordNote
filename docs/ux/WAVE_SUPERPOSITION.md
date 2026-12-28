# Wave superposition and interference

Enter `Waves: A1=2 cm, A2=2 cm, wavelength=1 m, f=1 Hz, phase=180 deg`
from a notebook or the catalog. The explicit grammar requires two amplitude
values in cm, one common wavelength in m, one common frequency in Hz, and a
phase offset in degrees. Bounds: amplitude zero or 0.000001–10 cm, wavelength
0.1–20 m, frequency 0.1–5 Hz, phase 0–360°. These are teaching-app bounds.

The two ideal waves travel in +x, with y1=A1 sin(2π(x/λ−ft)) and
y2=A2 sin(2π(x/λ−ft)+φ). The resultant is their sum, and its amplitude is
sqrt((A1+A2 cos φ)²+(A2 sin φ)²). Exact cardinal phases avoid spurious
floating-point residual at complete cancellation. In-phase waves add;
equal opposite-phase waves cancel, while unequal amplitudes leave their
absolute difference. At 90°, the resultant amplitude is the root-sum-square.
Period is 1/f and speed is λf, not inferred from material properties.

Edit amplitudes, wavelength, frequency and phase independently, or select a
cardinal phase. Explore both component curves and their actual sum across two
wavelengths, with a shared displacement scale and a movable position probe.
Play/pause or scrub one period (four real seconds per model period). The probe
and selected time are separate; the resultant amplitude is not the instantaneous
probe displacement. No sound is generated. This is an ideal linear model,
not a standing wave, beat, attenuation, boundary, interference intensity, or
measured material-specific wave simulation.

Saving freezes original input, exact edited parameters and both position/time
fractions. The library restores a paused study; results are recomputed from
validated data. Owner-scoped SQLite, backup, search, comparison and editable
reports use existing infrastructure. Raw entered phase differences in comparison
are not shortest circular angles. No network, paid API, APK or deployment.
