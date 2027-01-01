# Sword Hall account trial (source-only)

This is a deliberately separate, owner-only step toward shared accounts. It
does not replace SwordNote authentication or implement account linking.

## Try a local development build

The default build has no trial button and sends no pilot requests. To expose
the optional entry locally, run:

```sh
flutter run -d chrome --dart-define=SWORDHALL_ACCOUNT_TRIAL=true
```

On a supported native device use its usual Flutter device ID instead of
`chrome`. In **Settings → Notes / Account access**, select **Open private
account trial**. The button exists only in explicitly opted-in builds and
opens the fixed HTTPS staging page in the external browser, or a new tab on
web. Cloudflare Access still decides whether the user may enter the pilot;
the build flag is not an authorization mechanism.

The existing Account access controls remain the actual SwordNote authentication
flow, and core study tools remain offline. The trial does not send a legacy
account token, email, owner identifier, notebook ID, return URL, or local
record. It does not consume browser messages, a login result, or an
entitlement, and nothing is written to local persistence. A browser launch
is not proof of successful authentication. If the browser cannot open or a
pop-up is blocked, retry without changing sign-in or notebook ownership.

Web launches use the existing locked `url_launcher_web` 2.4.3 dependency
and its new-tab `noopener,noreferrer` behavior. Native launches use the
external application mode; no embedded sign-in frame is added.

## Verification gate

The branch extends the latest pre-research app source Stage 334
(`5fa84249743697f40d66b360f673d32783104180`) rather than the Stage 348
OCR experiment. Stage 334 itself was source-only, not a new runtime
verification; this trial is likewise unbuilt until tested with Flutter.
No research model, legacy auth adapter, note storage, subscription provider,
SDK dependency, build workflow, APK, deployment, or production backend
configuration is modified.

In a checkout with the repository's matching Flutter/Dart SDK and packages,
run:

```sh
flutter pub get
flutter analyze
flutter test test/features/settings/swordhall_account_trial_test.dart
flutter test test/features/auth test/features/integration/notebook_profile_test.dart
```

The added regressions target the production Settings screen: default hidden
state and unchanged legacy account route, exact URL with no query or
fragment, no launch before a user tap, disabled repeated tap while opening,
retry after a launch failure, 390×844 and 844×390 viewports, and reopening an
existing privately owned notebook after the launch while retaining the
legacy profile. They also recheck that changing the legacy profile hides
that private notebook. The test launcher is mocked so it never calls the
private service. These tests require actual Flutter execution before release.

On mobile and desktop, manually verify the external launch, orientation,
keyboard/touch navigation and return to existing local notes. The pilot's
successful Google login is verified by the backend; this app does not yet
consume that identity. Confirm the production account/entitlement contract
and independent re-authenticated linking before ever trusting a server
receipt, mapping a legacy owner, or enabling paid features. Never merge
accounts by email.
