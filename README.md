# SwordNote

STEM smart notebook for students and educators. Write on an infinite canvas and use contextual tools for equations, chemistry, biology, study questions, and CAD.

## Try it offline

| Home | Chemistry | Math Solver |
| --- | --- | --- |
| ![Home with notebook and subject buttons](docs/ux/student/home.png) | ![Water model with a 104.5 degree bond angle](docs/ux/student/chem.png) | ![Exact answer and graph for a linear equation](docs/ux/student/solved.png) |

- **Chemistry** opens a model you can drag to rotate. Switch between water, carbon dioxide, methane and ammonia. For a different formula, tap **Molar mass**, enter `Ca(OH)2` and tap **Calculate** to explore the composition and convert grams to moles.
- **Math Solver** accepts equations such as `2x + 3 = 11`. Try **Practice with hints** before revealing the answer. For supported polynomial equations, **Show algebraic steps** explains the exact solution, including solutions outside the graph’s default range of −10 to 10.
- **Review** starts up to five due flashcards from Home. Open **Revision planner** to change the subject or session size.

## What it does

- **Infinite canvas** with freehand pen/stylus input
- **Handwriting recognition** — Google ML Kit Digital Ink recognizes timestamped pen strokes on device after its free English model is downloaded once. On Android/iOS, Google ML Kit Text Recognition also reads a rendered canvas crop and contributes an editable candidate; it is supplementary because image text OCR is not a mathematical layout parser. Both paths are on-device. Web and desktop use the bundled local formula model and explicit capability fallbacks.
- **Equations → Graphs and solutions** — recognize equation candidates with the bundled on-device math OCR and graph locally, including offline. Pro users can solve supported equations with the authenticated SymPy service and open the interactive Desmos calculator when a key is configured.
- **Chemistry and biology** — recognized molecule names look up PubChem structures; 2D diagrams can be saved with a note, Pro users can view 3D conformers, and bundled biology diagrams can be placed on the canvas.
- **AI study help** — when the authenticated service is configured, ask questions or generate flashcards from recognized note text and relevant saved notes. Free accounts have five monthly queries; Pro accounts have unlimited access.
- **CAD generation** — when its authenticated endpoint is configured, Pro users can send selected canvas regions and additional views to the FastAPI service for CadQuery generation and STEP export.
- **Text to visualize (offline)** — type supported physics questions with units or open recognized note text in an editable input. The parser validates actual projectile speeds and angles, pendulum lengths and amplitudes, four molecular geometries, and simple balanced chemical equations; numerical data drives the animation. Unsupported or unbalanced input returns an explicit error, never a guessed visual.
- **Offline Science Lab** — animate ideal projectile motion, a small-angle pendulum, rotating molecular geometry (H₂O, CO₂, CH₄, NH₃), and balanced water-formation atom rearrangement. Adjust parameters, pause, scrub and reset. The reaction illustration is not a kinetic or mechanistic simulation.
- **Contextual tools** — graphing, chemistry, and biology actions appear when the canvas has relevant content. Cloud AI, equation solving, CAD, and molecule OCR actions also require their configured service and a signed-in account.

Local notebooks, note writing, local math OCR, graphs, exam practice, and PDF reading/marking do not require an account or cloud service. On Android and iOS, Google ML Kit Digital Ink reads canvas strokes after its selected language model is downloaded through Settings over Wi-Fi; subsequent recognition runs on device. Google ML Kit image-text OCR is a separate editable text candidate for English canvas or PDF-page images, not a guarantee of handwriting or mathematical-layout accuracy. Web and desktop keep local math OCR but do not offer general handwriting-to-text recognition.

### Read handwriting and scanned PDF pages

- On a canvas, **Recognize handwriting** combines available stroke-aware and image-text candidates. Expand the result panel to correct the transcription; corrections save with the notebook. On Android/iOS, the document-scanner toolbar button runs English Google ML Kit Text Recognition by itself. Select ink and choose **Google image OCR** to run it only on that region. The returned text is an editable hypothesis; it does not verify equations or stacked math layout.
- For a scanned PDF page with no embedded text, choose **Try on-device text OCR**, compare and correct the result against the rendered page, then choose **Add OCR text to notebook** if it is useful. Confirm the source save, then add line annotations from Reading Sources. The source keeps the PDF filename, physical page and PDF digest, and remains labeled as OCR text.
- For equations, use **Math OCR** on selected ink. It combines Google's available candidates with the bundled local math recognizers. Review the alternatives before visualizing; none of these recognizers automatically changes the original ink.

Google image-text OCR runs locally on Android/iOS and uses the bundled Latin recognizer; it does not use Google Cloud or upload the page image. Web and desktop do not have this image-text action.

## Tech stack

| Layer | Technology |
|-------|-----------|
| Frontend | Flutter (Dart) + Riverpod |
| Canvas | Flutter `CustomPainter`, zoomable world-coordinate canvas, SQLite notes |
| On-device recognition | Google ML Kit Digital Ink Recognition |
| Math | `math_expressions`, `fl_chart`, local OCR, optional authenticated SymPy/Mathpix proxies, optional Desmos WebView |
| Chemistry | PubChem PUG REST and Pro-only 3Dmol.js viewer |
| Backend | Optional FastAPI routes for Mathpix, AI study help, Stripe billing, and Pro CAD generation |
| Accounts and cloud notes | Optional Supabase Auth and RLS-protected `canvas_states` |

## Architecture

```
lib/
├── features/                    # Canvas/CAD presentation, data, AI, auth, math, chemistry, billing
├── services/model/              # Google ML Kit Digital Ink integration
├── services/api/                # Authenticated backend clients
├── providers/                   # Riverpod feature providers
└── ui/screens/                  # Home screen and compatibility exports
backend/                         # FastAPI AI, billing, Mathpix, and CAD routes
supabase/migrations/             # Canvas sync and AI query budget/refund schema
android/app/src/main/cpp/        # Experimental JNI bridge scaffold; not used by HTR
```

## Getting started

Account sign-in is optional. Public client settings can be passed at build time
with `--dart-define=SUPABASE_URL=...` and
`--dart-define=SUPABASE_PUBLISHABLE_KEY=...`. The publishable key is visible to
app users; never pass a service-role key or any server secret to Flutter. The
ignored `.env` file is not bundled or loaded. Without public settings, local
notes and canvas tools still work and account access stays disabled.

Before packaging, run the [source release preflight](docs/ux/RELEASE_PREFLIGHT.md).
It checks source and dependency readiness without packaging client config.

For Google sign-in, enable Google in Supabase Auth and add
`com.swordnote.swordnote://auth-callback` to the Supabase redirect allow list.

### Interactive Pro graphing

Pro users can open recognized functions in the Desmos Graphing Calculator. Pass
`--dart-define=DESMOS_API_KEY=...` to enable interactive editing and zoom
controls. The Desmos key is supplied to the embedded calculator as required by
its API; obtain one from [Desmos API keys](https://www.desmos.com/my-api).
Without a key, the app keeps showing its local `fl_chart` graph, which also
works offline.

For example, run with public Supabase settings:

```bash
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_public_key
```

## Design philosophy

1. **Contextual activation** — tools appear only when AI detects STEM context
2. **Handwriting-first** — canvas feels like paper; typing is secondary
3. **Offline by default** — core features work without internet
4. **Freemium** — free tier for basic, subscription for advanced

## References

- ADSKAILab/Zero-To-CAD-Qwen3-VL-2B — sketch-to-CAD model
- pen2step (research) — hand-drawn → STEP, not yet production-ready


### Cloud math recognition (Pro)

Set `SWORDNOTE_API_BASE_URL` with `--dart-define` to the HTTPS base URL for the
proxy in `backend/mathpix_app.py` (see `backend/README.md`). The app sends the
image as `image_base64` with the signed-in Supabase access token. The proxy
verifies the user through Supabase Auth and checks server-controlled Pro
entitlement before calling Mathpix. Keep Mathpix credentials in backend
environment variables; never pass them to a Flutter build.

### Pro billing

The Account screen opens Stripe-hosted monthly checkout for free accounts and
the customer portal for existing Stripe customers. Configure the server-side
Stripe Price ID, checkout/return URLs, webhook signing secret, and Supabase
service role key as described in `backend/README.md`. Subscription access is
updated only after signed Stripe subscription events reach `/billing/webhook`;
the app’s **Refresh plan status** button refreshes the Supabase session after
returning from Checkout or the portal.

Optional cloud CAD requires an explicitly configured HTTPS `SWORDNOTE_CAD_BASE_URL` (see backend README). Leave both service URLs blank for local-only use. Never place server secrets, privileged Supabase keys, model-provider credentials or billing keys in the Flutter asset.
