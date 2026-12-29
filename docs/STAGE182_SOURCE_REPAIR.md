# Stage 182: Stage 181 source regression repair

Base: Stage 181, commit `409ff53a67788c728fcbe619077e93a56634b7b3`.
The preceding source-only CI run reported 1,381 passes and eight failures.
This branch retains Stage 181's offline printed-formula review integration.

## Repairs

- Match the Punnett command keyword regardless of case, while preserving
  the case-sensitive AA, Aa and aa alleles. The regression exercises all
  nine parent combinations across four command casings and invalid alleles.
- Verify that the twelve selected undergraduate chemistry examples contain
  exactly the intentional titration model, and check its actual stated
  concentrations, volume and calculated equivalence result.
- Check the actual titration result key and complete particle-count
  equations instead of ambiguous or incomplete text selectors.
- Scroll the Home study tools into view before activating them and verify
  the real Science Lab route, rather than tapping an off-screen tile.

## Verified locally

Flutter stable 3.50.4, Dart 3.14.4 (the same Flutter release as Stage 181 CI);
locked dependencies unchanged. Linux native PDFium assets were built with
Clang 19.1.7 from Debian's signed repository.

- `flutter pub get --enforce-lockfile`: passed.
- Targeted curriculum and app widget tests: 111 passed, zero failed.
- `flutter analyze --no-fatal-infos --no-fatal-warnings`: exit 0, no errors.
  Two existing unused imports and informational lints remain.
- Full `flutter test --no-pub --concurrency=6`: 1,390 passed, zero failed.
  This includes the test that verifies every actual curriculum model link
  and the existing PDF raster crop and editable-review widget tests.

No APK was built, no remote services were changed, and no OCR model accuracy
claim is made. Stage 181's documented PDFium crop misread and unverified
physical Android inference still require separate accuracy/device tests.
