# Stage 180: independent printed scan, reviewed algebra

## Fixture and reproducibility

Independent public-domain source: Harold O. Rugg and John R. Clark, *Fundamentals of High School Mathematics* (1919), [Library of Congress catalog](https://www.loc.gov/item/19018385/), [physical PDF page 170, printed page 152](https://tile.loc.gov/storage-services/public/gdcmassbookdig/fundamentalsofh00rugg/fundamentalsofh00rugg.pdf#page=170). Download the original separately; the archival PDF and derivatives are not distributed with SwordNote. The original SHA-256, one-page image PDF SHA-256, normalized rectangle coordinates, frozen labels, crop hashes and raw inference results are in `independent-printed-scan-evaluation.json`.

Procedure: Poppler rasterization of PDF page 170 at 220 dpi grayscale; Pillow conversion to RGB and image-only PDF at 220 dpi. `pdftotext` returned zero non-whitespace characters. Actual Stage 179 PDFium session returned no source or mark layout, and rendered all six real question crops within its bounds. Equations and control crops were visually labelled before inference. The three equation crops exclude nearby labels/prose (slivers of punctuation at right of b/c); the blank crop is visibly empty but has textured grey paper. No private/student data.

The three engines used precisely those PNGs: pinned Pleias general automatic, Tesseract 5.5.0 eng+ben PSM6, standalone Pleias math specialist with Otsu bounding box. Model revision, timings and outputs are recorded. This is a small independent-page diagnostic, not an accuracy estimate. The standalone model was evaluated on selected equation regions, not automatically routed. Scores are not probabilities.

## Findings before changing the converter

| Region | Full Pleias | Tesseract | Standalone math |
|---|---|---|---|
| Stacked fractional coefficients | Wrong fractions/signs | Wrong fractions/signs | Correct |
| 6b+3=45 | Correct | Wrong | Correct (TeX thin space) |
| c+5c=20+c | Wrong first symbol | Wrong symbols | Correct |
| Prose | Incomplete | Correct prose | Incomplete/reordered |
| Mixed prose/formula | Incomplete | Wrong formula | Wrong |
| Textured blank | Hallucinated prose | Hallucinated prose | Hallucinated string |

The old candidate converter rejected all three correct specialist strings: fractional coefficient before x, single-letter b/c, and TeX thin-space notation. Stage 180 supports the narrow unambiguous forms, retaining the original raw candidate and requiring review. The checked solver now also accepts a/b/c (and uppercase equivalents) for explicitly reviewed unitless single-unknown algebra; the original physics bounds and generic interval remain unchanged. The actual selected equation answers are x=48/17, b=7, c=4. The original three control crops all decline as formula drafts. Extra equations, units, mixed-number adjacency and multiple unknowns still decline. This does not establish a general image router or blanket blank detection.

No model is bundled, downloaded by the app, or wired to automatically solve an image. Mobile/runtime performance, Bangla, handwriting, more modern textbook scans, and safely selecting the recognition path remain open.

Verification: 27 focused Flutter tests passed (including three actual specialist outputs and all three control refusals, reviewed algebra, solver UI/save/restore). One separate real PDFium crop test passed.
