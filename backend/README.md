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

## Pro math recognition proxy

Run the lightweight authenticated OCR proxy without loading the CAD model:

```bash
cp .env.example .env
# Set the four server-side values in .env, then export them into the process.
set -a && source .env && set +a
uvicorn mathpix_app:app --host 0.0.0.0 --port 18766
```

The Flutter app should set `SWORDNOTE_API_BASE_URL` to this server's HTTPS base URL. Leave it blank for local-only use. A separately configured HTTPS `SWORDNOTE_CAD_BASE_URL` enables optional CAD against the appropriate server; no cleartext emulator default is used. The
proxy verifies the bearer token through Supabase Auth, reads `app_metadata` from
the verified user, rejects non-Pro or expired subscriptions, then sends the image
to Mathpix `/v3/text`. The Mathpix app key must remain server-side. The server
accepts PNG/JPEG images up to 1.5 MB and returns `{ "latex": "..." }`.
The same lightweight app exposes `/math/solve`: it accepts a short equation or
supported Mathpix LaTeX, parses only arithmetic, variables, and a small set of
math functions, then returns real solutions from SymPy. A verified Pro session
is required server-side; the Flutter Pro check only controls the UI.

## Stripe subscriptions

The same lightweight app exposes:

| Route | Method | Purpose |
|---|---|---|
| `/billing/checkout` | POST | Creates a Stripe-hosted monthly subscription checkout for the signed-in user |
| `/billing/portal` | POST | Opens the Stripe customer portal for an existing billing account |
| `/billing/webhook` | POST | Verifies Stripe signatures and updates Supabase `app_metadata` from subscription events |
| `/ai/ask` | POST | Answers a question using recognized text from the current canvas note |
| `/math/solve` | POST | Solves a bounded symbolic equation with SymPy (Pro session required) |

Configure the `STRIPE_*` and `SUPABASE_SERVICE_ROLE_KEY` settings from
`.env.example`. The service role key is used only by the webhook endpoint and
must never be bundled into the app. Create one recurring monthly Pro price in
Stripe and set its Price ID as `STRIPE_PRO_PRICE_ID`. Set the webhook to send
`customer.subscription.created`, `customer.subscription.updated`, and
`customer.subscription.deleted` events to `/billing/webhook`. The subscription
metadata maps each event to the user ID supplied by the authenticated checkout
endpoint. The Stripe webhook signature is checked against the raw body before
any access is granted or removed.

The mobile account screen opens Checkout and the Portal in the external browser.
After returning, tap **Refresh plan status** to refresh the Supabase session.
Stripe webhooks, rather than the browser redirect, determine the Pro entitlement.

## Canvas AI tutor

The canvas result panel provides **Ask AI about this note**. The request sends the
note title and retrieved recognized text, not raw ink, to the authenticated
`/ai/ask` route. Retrieval ranks local recognized-text entries from the signed-in
account by keyword overlap and includes the most relevant saved notes with the
open note. This keeps retrieval offline and filters the local corpus by stored
note ownership before any context leaves the device.
The server calls the OpenAI Responses API with server-only `OPENAI_API_KEY` and
`OPENAI_MODEL` settings. The canvas AI route answers note-specific questions and
can generate six schema-constrained study flashcards from recognized text. Pro
users have no monthly query cap. Other signed-in users consume up to five queries per UTC
month using the atomic counter in `supabase/migrations/202612220002_ai_query_usage.sql`; migration
`202612220003_ai_query_refunds.sql` adds the reservation month and refund RPC.
Apply both migrations before enabling the route. A free query is reserved
atomically before the OpenAI request and released if that request fails, without
decrementing a later UTC month's allowance. The Supabase service role key is
required for both budget RPCs and must remain on the server. Recognition text is stored alongside each local
note and synced in its JSON state so the same account can retrieve it across
devices after cloud sync.

## Cloud note sync

Apply `supabase/migrations/202612220001_canvas_states.sql` to the Supabase
project before enabling sync. It creates an RLS-protected table that permits
only the authenticated note owner with an active Pro entitlement to read or
write cloud notes. The Flutter client keeps SQLite as the local copy and merges
with last-write-wins timestamps when a Pro user taps **Sync notes to cloud**.
First sync assigns previously unowned local notes to the signed-in account;
after that, notes only sync under that account ID.

For production, put the service behind HTTPS and normal request rate and access
controls. Mathpix OCR requests incur third-party costs after authorization. Do not
expose that route without the required Supabase and Mathpix configuration.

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
