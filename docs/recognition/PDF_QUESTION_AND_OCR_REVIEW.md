# Stage 172: source questions and OCR recovery

A student can select extracted text in a PDF, then tap **Study marked lines**
(or **Study a question**, and choose line numbers). The source reader offers the
same flow for saved PDF/text sources and the annotation list has **Study marked
question**. The exact excerpt and page origin/fingerprint remain visible
and immutable alongside an editable question. Wrapped text can be joined
explicitly without editing the original. Existing checked offline solvers,
practice hints and graphs are used for supported maths/physics questions.
There is no fabricated answer, paid model call, automatic annotation write,
or silent conversion of scan images to text. The temporary PDF study view
does not automatically save a notebook solution; saved annotations remain
available. The student can return to the source unchanged.

Current marking is **extracted PDF text selection and saved line annotations**,
not drawn highlights on the PDF bitmap. Scanned PDFs without a text layer
still need an image OCR engine; no OCR success is claimed for those pages.

## Handwriting recognition

- Dense pen samples used to hit the strict 4,000-point classifier limit.
  For bounded input (40,000 raw points at most), use iterative per-stroke
  simplification only if needed, preserving endpoints and a low geometric
  error tolerance. Do not modify original ink or relax classification gates.
- If both existing complete readers decline, a narrowly gated partial
  draft of a mostly readable single-line equality may recover one uncertain
  symbol as □. The solver refuses any input containing □. The draft does
  not count as a successful full-equation recognition. Example: a synthetic
  F=mg fixture now provides F=m□ for manual review, whereas strict OCR
  still declines the original. No automatic substitution for □.

## Pleias reality check

The full pinned Pleias OCR pipeline (revision in Stage170 documentation)
was also evaluated on 72 composites made from 72 distinct FEMNIST
writer-held-out glyph sources, six original equations, 12 writers each.
The glyphs are real handwriting, but operators are artificial and sequences
are assembled, **not naturally written formulas**. Raw handwriting, writer
IDs and assets are not published; only aggregate counts. No training or
runtime deployment was done. Exact matching retains case and symbols and
ignores only whitespace and math delimiters.

| Variant | Exact |
|---|---:|
| Automatic full pipeline | 20/72 (27.8%) |
| Forced Latin handwriting single-line mode | 30/72 (41.7%) |

Neither configuration read F=mg correctly in the 12 composites, unlike the
small synthetic Stage170 trial. These results argue against replacing our
current reader blindly. Full raw aggregate report:
[pleias-writer-composites.json](pleias-writer-composites.json).

Replay using the pinned model bundle and FEMNIST source from Stage169:

```sh
python tools/evaluate_pleias_writer_composites.py /path/to/pinned-pleias /path/to/femnist.parquet
```

A proper next OCR milestone is independent, consented, naturally written
complete problem statements and formula sequences (including Bangla, case,
fraction/exponent positions, and camera/scanned copies), evaluated on
held-out writers before deploying any model. Distinguish pen recognition
from document OCR and math solving; each needs a clear acceptance gate.
