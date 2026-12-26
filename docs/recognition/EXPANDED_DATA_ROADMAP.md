# Handwriting training data and evaluation roadmap

Development target: a small model running locally in SwordNote, with
case-sensitive mathematical notation and reliable rejection of unknown
inputs. Do not turn isolated-symbol accuracy into entire-equation accuracy.

## Dataset selection

| Source | Coverage and use |
| --- | --- |
| [FEMNIST, Flower Labs on Hugging Face](https://huggingface.co/datasets/flwrlabs/femnist) | 814k glyph images; Latin uppercase, lowercase, and digits; writer IDs; dataset card declares BSD-2-Clause. Derived from [NIST SD19](https://www.nist.gov/srd/nist-special-database-19) and the LEAF benchmark. Priority for expanding the small glyph model, with writers separated across splits. |
| [BHMSDS](https://github.com/wblachowski/bhmsds) | Existing 27,000 isolated math glyphs, including plus, minus, slash and dot. MIT license. Retain the original Stage 150 held-out split to check regression. Writer IDs are not available. |
| [HASYv2](https://zenodo.org/records/259444) / [Hugging Face listing](https://huggingface.co/datasets/galilai-group/hasy-v2) | More than 150,000 handwritten symbols across 369 classes, including Greek and math operators. The [original paper](https://arxiv.org/abs/1701.08380) identifies ODbL terms. Candidate for a later specialist symbol model; verify database/contents attribution and how distribution terms apply before use. Prefer the original archive, not remote dataset code. |
| [HWRT](https://www.martin-thoma.de/write-math/data/) | Online stroke recordings with symbol and user identifiers, useful for closing the gap between image models and phone ink. ODbL; needs license review and privacy-minimizing ingestion before use. |
| [BanglaLekha-Isolated](https://data.mendeley.com/datasets/hf6sf8zrkc/2) | Original CC BY 4.0 dataset with 166,105 isolated Bengali character images, 10 numeral classes and form IDs. Candidate for a separate Bangla numerals model; ignore demographic metadata, group by form/writer, verify exact label mapping. |
| [BN-HTRd on Hugging Face](https://huggingface.co/datasets/shaoncsecu/BN-HTRd_Splitted) | Bangla word, line and document-level annotation resource; confirm source license and splits before use. Candidate for later full-text recognition, not a substitute for learning mathematical notation. |

## Expression-level candidates

- [MathWriting-human](https://huggingface.co/datasets/deepcopy/MathWriting-human)
  is an attractive 230,000-expression corpus but is explicitly noncommercial
  share-alike. Do not assume the free app may redistribute trained weights
  without addressing these terms.
- [Aida Calculus Math Handwriting](https://huggingface.co/datasets/deepcopy/Aida-Calculus-Math-Handwriting)
  contains synthetic expressions and references CDLA-Sharing 1.0. Check
  the original dataset's terms; generated expressions do not establish
  real-writer accuracy.
- [English Handwritten Math Notes](https://huggingface.co/datasets/norivicjr/English-Handwritten-Math-Notes-Dataset)
  claims CC BY 4.0, but its card also cautions against unauthorized
  commercial use. Verify contributor permissions and annotation quality
  before bundling a model from this source.
- Aggregated equation datasets can contain differently licensed upstream
  data. A permissive wrapper license cannot establish rights for every row.

## Evaluation gates

1. Pin dataset provenance and hashes. Train on labeled glyphs only; hold out
   whole writers when identifiers exist. Report counts by class and writer.
2. Reserve untouched tests. Compare to the existing small model on the same
   BHMSDS held-out images; report both accuracy and decline/coverage.
3. Measure case-sensitive ambiguities (O/0, I/l/1, x/X, m/M) and expression
   exact matches, not just valid parser outputs. Do not silently swap symbols.
4. Test the production Dart classifier with physically plausible strokes,
   then use the built-in six-equation phone check. Its summary exports only
   fixed prompts, predicted text and timing, not raw handwriting.
5. Extend to layout (superscripts, fractions, matrices), Greek operators and
   Bengali numerals only when each new capability can be evaluated separately.
   No claims of arbitrary OCR from a glyph classifier.

The future training datasets are candidates, not imported or used in the
current model merely by being listed here. Do not commit original sample
images, demographic records, or private classroom ink.
