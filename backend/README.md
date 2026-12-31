# SwordNote Backend

Phase-2 server that serves the ADSKAILab/Zero-To-CAD-Qwen3-VL-2B model
for multi-view → CadQuery generation.

## Requirements

- Python 3.11+
- CUDA 12.x GPU with ≥16 GB VRAM (or Apple Silicon MPS)
- Git LFS (for model weights)

## Setup

```bash
python -m venv venv
source venv/bin/activate  # or venv\Scripts\activate on Windows
pip install -r requirements.txt
```

## Run

```bash
# Start the FastAPI server (default port 18765)
uvicorn app:app --port 18765

# Or with custom port
uvicorn app:app --port 8080
```

## API

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/health` | GET | Liveness + model status |
| `/math/solve` | POST | Solve a bounded equation with SymPy (verified Pro session required) |
| `/load` | POST | Warm the model (Pro session required) |
| `/generate-b64` | POST | Multi-view images → CadQuery code (Pro session required) |
| `/execute` | POST | Validate generated CadQuery code (Pro session required) |
| `/export-step` | POST | Return a STEP artifact from generated code (Pro session required) |

## Model

The backend loads `ADSKAILab/Zero-To-CAD-Qwen3-VL-2B` from HuggingFace.
First run will download ~4.2 GB.

```bash
export HF_ENDPOINT=https://hf-mirror.com  # optional: use mirror
uvicorn app:app --port 18765
```

## Optional math solving

The `/math/solve` route parses bounded arithmetic, variables, and a small set of math functions with SymPy. It does not perform handwriting recognition. Handwriting recognition is handled in the app by local OCR adapters. This route uses no hosted model provider.

## Cloud note sync

Apply `supabase/migrations/202612220001_canvas_states.sql` to the Supabase
project before enabling sync. It creates an RLS-protected table that permits
only the authenticated note owner to read or write cloud notes. The Flutter
client keeps SQLite as the local copy and merges with last-write-wins timestamps
when a signed-in user taps **Sync notes to cloud**.
First sync assigns previously unowned local notes to the signed-in account;
after that, notes only sync under that account ID.

For production, put the service behind HTTPS and normal request rate and access
controls. Optional hosted services remain unavailable until configured.

## CAD generation and STEP export

CAD model loading, generation, validation, and export now require a verified
Supabase Pro bearer session. The authenticated caller's generated code is parsed
against a restricted CadQuery expression allowlist before it runs in the backend
worker. `/export-step` runs the model through CadQuery, checks the STEP markers,
and returns the artifact as `model/step` up to 20 MB. The Android app opens the
system Create Document picker so the user chooses where to save the file. Pro
users can select a rectangular area of the current canvas and send that crop as
the ISO view, then add orthographic photos for other angles. Live model-server
and STEP export verification remain pending.
