# Stage 19: Chemical composition from text

The student explicitly enters “molar mass of Ca(OH)2” or “composition of NaCl”
in Text to visualize. Recognize the request prefix, preserve case and original
ink, and validate one formula; never reinterpret a bare molecule or an equation.
The separate local worksheet shows atom count per formula unit, per-element
weight and mass contribution, estimated molar mass and percent by mass as
labeled proportional bars. It also converts grams to moles and moles to grams
with one explicit editable quantity. No inferred bonds, structure, reaction
conditions, experimental yield, or AI service. Existing geometry/reaction and
formula graph flows remain unchanged.

Data: [CIAAW Abridged Standard Atomic Weights 2024](https://www.ciaaw.org/abridged-atomic-weights.htm),
including revised Zr/Gd/Lu. Transcribe numeric central estimates and associated
tabulated uncertainty for the 84 elements having a standard value; do not
substitute isotopic mass numbers when no value is listed. These apply to
normal materials, not enriched isotopes or all samples. The worksheet's
linear sum of count × tabulated uncertainty is an indicative combined
reference variation, not a statistically proven error bound. Rounded display
does not imply exact measured mass.

Bounded, case-sensitive element symbols and counts; normalize Unicode
subscripts. Allow parentheses with a limited nesting depth/count multiplier
and total atom count; reject charges, hydrates, state labels, coefficients,
isotope annotations, missing/empty groups, unexpected characters and
zero/oversized counts rather than guessing. No arbitrary code. The model
describes composition, not existence, geometry, synthesis or reactions.
Use compact scrolling phone layout, tablet maximum width, text alongside
bars and exact counts; clear transient local worksheet and no silent saved
snapshot changes. Verify H2O, CO2, NaCl, Ca(OH)2, nested groups, capitalization,
percentage totals, conversion and invalid input rejection. Native handset
acceptance and release explicitly deferred.

Validation: all 84 numeric value/uncertainty pairs independently compared
against the cited table, zero mismatches; 160 Flutter tests and 11 additional
host SQLite checks passed, analyzer no errors. Compact phone and large-text
tablet worksheet flows verified. No new dependency, APK or native build.
