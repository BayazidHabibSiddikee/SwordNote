# Reviewed written chemistry calculations

A bounded set of complete English school questions can now open existing
chemistry worksheets with the student's own inputs. The review card shows
the formula, explicit quantities, units and intended quantity; only explicit
acceptance opens the workbench. Latin and Bangla digits work in numeric
quantities. Chemical formula case and subscript notation are preserved.

- How many moles are in 18.015 g of H₂O? (approximately 1 mol)
- Calculate the mass in grams of 2 mol of NaCl (approximately 116.88 g)
- Calculate the molarity of 0.25 mol of NaCl in 500 mL of total solution
  (0.5 mol/L; initial and final volume equal, no invented dilution)
- What is the final molarity when 0.25 mol of NaCl in 500 mL of total
  solution is diluted to 1 L of total solution? (0.25 mol/L)

The new solution question lane is limited to ordinary school solutes
(NaCl, KCl, glucose, sucrose, sodium bicarbonate) and ideal conserved-solute
arithmetic; mass/mole conversion uses the existing formula-unit reference
engine. There is no lab procedure, dissolution/solubility, reaction, purity,
activity, hydration, charge or pH inference. Solvent volume is not total
solution volume, and an equal or decreasing volume is not a stated dilution.
Wrong case, unsupported units, extra conditions, and unsupported formulas
are not silently converted. All existing input bounds apply.

The exact written question is stored as source and revalidated when loaded;
edited inputs remain independent, and reset restores original numeric values
and units. The displayed result uses the current worksheet quantities.
This does not establish general language understanding or OCR accuracy.
