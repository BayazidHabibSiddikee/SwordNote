# SwordNote

STEM Smart Notebook for engineering students — an infinite canvas where your handwritten notes come alive.

## What it does

- **Infinite canvas** with freehand pen/stylus input
- **Handwriting recognition** — on-device via GGUF model (llama.cpp JNI bridge, like CupCake)
- **Equations → Interactive graphs** — recognize math notation, plot instantly
- **Chemistry** — molecule names → 3D models, molecular structures
- **CAD generation** — sketch → parametric CAD (integrating ADSKAILab/Zero-To-CAD-Qwen3-VL-2B)
- **Contextual UI** — tools appear only when the AI detects STEM context

## Tech stack

| Layer | Technology |
|-------|-----------|
| Frontend | Flutter (Dart) + Riverpod |
| Canvas | `ink` package + custom viewport |
| On-device ML | llama.cpp via JNI (ARM64 NEON) — mirrors CupCake's `llama_jni` bridge |
| Backend (future) | FastAPI + RDKit + SymPy + Zero-To-CAD |

## Architecture

```
lib/
├── main.dart                    # App entry point (ProviderScope)
├── app.dart                     # MaterialApp + routing
├── core/
│   ├── theme/                   # Dark theme (engineering aesthetic)
│   └── utils/                   # Formatters, math helpers
├── features/
│   ├── canvas/                  # Infinite canvas + pen input
│   ├── math/                    # Equation recognition + graphing
│   ├── chemistry/               # Molecule lookup + rendering
│   └── cad/                     # CAD generation (Zero-To-CAD)
├── services/
│   ├── model/                   # NativeModelService (JNI bridge to llama.cpp)
│   └── api/                     # HTTP client for backend
├── providers/                   # Riverpod providers
└── ui/
    ├── screens/                 # HomeScreen, CanvasScreen, etc.
    └── widgets/                 # Reusable components
android/
└── app/src/main/cpp/
    └── swordnote/              # JNI bridge mirroring CupCake's llama_jni.cpp
        ├── CMakeLists.txt
        └── swordnote_jni.cpp
```

## Getting started

Account sign-in uses Supabase. Create a local config file before building:

```bash
cp .env.example .env
```

Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in `.env`. The publishable key is
client-side configuration; never put a Supabase service-role key or other server
secret in the app. If these values are absent, local notes and canvas tools still
work and the Account screen explains that sign-in is unavailable.

For Google sign-in, enable Google in Supabase Auth and add
`com.swordnote.swordnote://auth-callback` to the Supabase redirect allow list.

### Interactive Pro graphing

Pro users can open recognized functions in the Desmos Graphing Calculator. Set
`DESMOS_API_KEY` in `.env` to enable interactive editing and zoom controls. The
Desmos key is supplied to the embedded calculator as required by its API; obtain
one from [Desmos API keys](https://www.desmos.com/my-api). Without a key, the app
keeps showing its local `fl_chart` graph, which also works offline.

Then run:

```bash
flutter pub get
flutter run
```

## Design philosophy

1. **Contextual activation** — tools appear only when AI detects STEM context
2. **Handwriting-first** — canvas feels like paper; typing is secondary
3. **Offline by default** — core features work without internet
4. **Freemium** — free tier for basic, subscription for advanced

## References

- CupCake (`../CupCake/`) — llama.cpp JNI bridge pattern, GGUF model loading
- ADSKAILab/Zero-To-CAD-Qwen3-VL-2B — sketch-to-CAD model
- pen2step (research) — hand-drawn → STEP, not yet production-ready


### Cloud math recognition (Pro)

Set `SWORDNOTE_API_BASE_URL` to the base URL for the proxy in `backend/mathpix_app.py` (see `backend/README.md`). The app sends the image as `image_base64` with the signed-in Supabase access token. The proxy verifies the user through Supabase Auth and checks server-controlled Pro entitlement before calling Mathpix. Keep Mathpix credentials in backend environment variables, never in the Flutter `.env`.

### Pro billing

The Account screen opens Stripe-hosted monthly checkout for free accounts and
the customer portal for existing Stripe customers. Configure the server-side
Stripe Price ID, checkout/return URLs, webhook signing secret, and Supabase
service role key as described in `backend/README.md`. Subscription access is
updated only after signed Stripe subscription events reach `/billing/webhook`;
the app’s **Refresh plan status** button refreshes the Supabase session after
returning from Checkout or the portal.
