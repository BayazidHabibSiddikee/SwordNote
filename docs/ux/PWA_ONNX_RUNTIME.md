# PWA ONNX Runtime Web assets

SwordNote serves ONNX Runtime Web 1.30.0 and its SIMD WASM assets from the
same origin. The package files are excluded from Git so a clean checkout does
not need to carry about 42 MB of generated runtime binaries.

Before building or serving the PWA from a clean checkout, prepare the pinned
vendor files:

```sh
python3 tools/prepare_web_onnxruntime.py
```

The script downloads the exact npm tarball, verifies its pinned SHA-512
integrity value, checks the package name and version, and copies only the five
runtime files referenced by `web/index.html` and the service worker. The MIT
license is tracked separately at `web/vendor/onnxruntime-web/LICENSE`.

To inspect an existing vendor directory without modifying it:

```sh
python3 tools/prepare_web_onnxruntime.py --check
```

The check covers package integrity and vendor file identity. It does not test
the Flutter web build, browser execution, service-worker installation, or
offline inference.
