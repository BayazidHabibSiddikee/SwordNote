# Stage 121 — Difference equations and discrete response

The causal scalar classroom recurrence is
y[k]=Σ aᵢy[k−i]+Σ bⱼu[k−j], i=1…p, j=0…m.
Prior output history is explicitly y[−1],…,y[−p]; input before k=0 is zero.
Inputs are a constant step, scaled impulse, or finite list with zero padding.
An explicitly delayed input uses b₀=0. Empty a and history lists describe a finite input-only convolution (order zero). The exact rational engine independently
runs total, zero-input, zero-state, and unit impulse recurrences;
for every displayed index cross-check zero-state by finite convolution of
h and u, and total by superposition. The stem plots are independently selectable,
without pretending time is continuous; exact sample values appear in the table.

Unilateral transform, q=z⁻¹:
A(q)=1−Σ aᵢqⁱ, B(q)=Σ bⱼqʲ.
A(q)Y(q)=B(q)U(q)+I(q) where
I(q)=Σᵢ aᵢ Σₖ₌₀^{i−1} y[k−i] qᵏ.
The characteristic is zᵖ−Σ aᵢz^(p−i).
The zero-state transfer H(q)=B(q)/A(q) may cancel common factors,
but the initial-history component is not removed. In the worked example
with a=[2], b=[1,−2], y[−1]=1 and unit impulse, H=1 while y[2]=8.

Formal causal power-series identities are not bilateral ROC or infinite-time
stability claims. Finite plotted responses do not establish convergence.
This offline mathematics lesson has no physical controller model or hardware
integration, and does not infer unspecified history.
