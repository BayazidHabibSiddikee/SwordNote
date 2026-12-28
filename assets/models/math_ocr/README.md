# Offline formula model

These Math1D v2 files come from PleIAs/Pleias-OCR, revision
62cdc1b3e666d80e03c27183315808670ab22a9c. The authors identify the model
as MIT licensed at https://huggingface.co/PleIAs/Pleias-OCR.

The bundled files and SHA-256 digests are

- math1d_v2_enc.onnx — 4b7103755ea11d83ef076263199f24273d1a80364c951c78de53d686ce09f431
- math1d_v2_dec_step_kv.onnx — 589a577159cb2a5bdee313d3dc0adea2d39d1d45f27c894ae0535cc79b88af79
- swordnote-math-vocab.json — 0a58576f6a2a871d52fdc87f79835d587532b5659ef473c01c0343f233475eb1

The recognizer returns unverified model output. A student must compare the
text with the image before using it. The model supports selected formula
regions and is not a general scanned-page or handwriting recognizer.
