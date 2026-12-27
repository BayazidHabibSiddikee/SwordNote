# Stage 170: one selected-ink action; Pleias OCR feasibility

## Candidate decision

Use one **Recognize selection** action instead of requiring students to select
Basic maths, Expanded OCR, or native text. The current source uses the broad
bundled reader and automatically falls back to already-installed native
digital ink when the local reader declines or returns text without equation
operators. The restricted alphabet remains only for explicit benchmarks,
never an automatic mode that can silently change letters into digits. All
outputs remain editable drafts; original ink, symbol alternatives, cancellations,
account and revision guards remain intact. Wi-Fi setup is only offered when
the installed native reader is unavailable and the local reader cannot help.

Pleias is a promising future single OCR engine, **not yet the shipped engine**.
The official MIT-licensed [Pleias-OCR](https://huggingface.co/PleIAs/Pleias-OCR)
bundle at revision `62cdc1b3e666d80e03c27183315808670ab22a9c` has 28.34M
parameters and 114,432,735 bytes (109.1 MiB) of ONNX/config assets. Its
standalone line-math submodel is about 20.7 MB; this is not a substitute for
the full routing/handwriting system. [Extended](https://huggingface.co/PleIAs/Pleias-OCR-Extended)
includes a Bengali handwriting specialist but is larger and untested here.
The official source routes detected handwritten lines differently from
printed math. That design matters for notebook ink.

## Real CPU inference, no external inference API

We obtained the pinned ONNX bundle locally and verified published LFS SHA-256
hashes. ONNX Runtime 1.32.0, OpenCV 5.1.0, four CPU threads. The input corpus
is **18 synthetic transforms of only two original stroke equations**. It is not
a real student handwriting, independent-writer, camera, or phone benchmark.
Each variant was rasterized with a bounding crop, black lines and white
background. Expected answers were never provided to either model. Case,
literal symbols and operators are scoring-sensitive; only spaces and math
delimiters are ignored for Pleias. Exact candidate retention for the original
reader is additionally reported because it has explicit alternatives.

| Reader | Exact top | Retained exact alternative | Median inference |
|---|---:|---:|---:|
| Stage169 broad bundled model | 1/18 | 8/18 including top | not measured here |
| Pleias direct math-line model | 0/18 | not exposed | 18.8 ms |
| Pleias complete automatic pipeline | 13/18 | not exposed | 138.5 ms |

The complete automatic pipeline reads F=mg on 8/9 variants and x=2+3 on
5/9. It is meaningfully better on this narrow test; incorrect results
include Greek chi instead of x, uppercase X, and 9 instead of g. The
direct math-only model is unsuitable for this ink. Raw outputs and times:
[pleias-ocr-evaluation.json](pleias-ocr-evaluation.json).
Neither model is proven generally better based on this small benchmark.

## Reproduce

Download the official pinned repository's `onnx/*` and `pleias_ocr/*` into
a local directory (review code and verify model artifact hashes); don't add
weights, raw user handwriting, or downloaded code to this repository. Use
ONNX Runtime, OpenCV headless, NumPy and Pillow in a separate local Python
environment. From this repo:

```sh
dart --packages=.dart_tool/package_config.json tools/export_pleias_ocr_fixtures.dart > /tmp/pleias-fixtures.json
python tools/evaluate_pleias_math.py /path/to/pinned-pleias /tmp/pleias-fixtures.json --pipeline
```

## Before replacing the current engine

1. Benchmark real consented and independent handwritten equations and prose,
   including fractions, powers, implicit multiplication, case, mixed
   physics notation, Bengali, poor lighting and dense pages. Separate printed
   PDF/camera inputs and pen stroke inputs. Log exact error rates and declines.
2. Verify the full automatic pipeline's CPU, peak memory, local package and
   quantization fidelity on Android, desktop, and web; ONNX availability alone
   does not make its Python/OpenCV pipeline portable. No inference cloud cost.
3. Port only verified preprocessing/routing/decoding and optional model pack
   installation to native/desktop/web with checksum-pinned artifacts,
   Wi-Fi preference and offline/manual recovery. Do not claim mobile latency
   from desktop measurements.
4. Keep **one Recognize action** and a single review screen regardless of
   internal engine; replace bundled engines only after demonstrating parity
   and improvement. Continue separating benchmark diagnostics from student UI.
