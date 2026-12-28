# SwordNote: integrated learning-workspace review

This is a source-level quality gate, not a final app release. The student can
capture, clarify, visualize a supported relationship, save an experiment,
explain, recall, connect disciplines, cite an original source, and preserve
the result in a portable backup.

## Real learning loop checks

- Actual CanvasRepository functions execute against host SQLite, not a mocked
  collection: create handwritten physics and engineering notes, pin an exact
  F = mg model at m=7.125 kg, g=8 m/s² (57 N), import a local text excerpt,
  persist an exact two-line citation and a written explanation, self-rate a
  review card and preserve its next-day due time; connect the project and link
  two notebooks. Save the same base ink row again, export and restore into a
  second profile. Reopen the new copies through the repository and check
  every saved learning artifact, exact numerical model, review history, source
  digest, links and original notes. No cloud requests or payment.
- Scope base-note reads in SQLite itself to guest drafts and the selected
  account, not just a UI filter. Block cross-account ID collisions, accidental
  downgrade to guest and implicit guest-to-account owner changes. Explicit
  manual sync may claim a guest draft; side-table ownership updates abort
  instead of dropping older data on a conflicting destination row. Exact host
  SQLite tests check a failed claim rolls back all writes, and valid claim
  retains pins, typed text, reviews, and annotations. Guest projects remain in
  the guest profile. Old cloud base row writes cannot erase local side tables.
- An already-open owned notebook is covered if its active profile changes,
  preserving unsaved content for its original notebook rather than assigning
  it to the new user. Owner scope is rechecked before sending AI context;
  cloud sync checks account continuity and rejects unexpected row owners.
  No paid or live sync calls were made. This is an app-level access boundary,
  not encryption or an OS security boundary; previously opened secondary
  dialogs may still hold cached text until closed, and native sign-out/restart
  behavior needs device acceptance.
- Physics/chemistry diagrams follow the system reduced-motion preference.
  Manual phase inspection remains possible without playing an animation.
  Real compact and mixed-width widget journeys cover manual interaction.

## Coverage and remaining work

- The student writes with pen/keyboard; typed study sections, searchable local
  notes, subject labels, ink autosave, saved formulas, local cards/review
  scheduling, projects with backlinks, text/Markdown source reader and
  explicit portable restore are real features, not seeded demo records.
- Supported local formulas and bounded generic plots calculate actual values;
  chemistry includes basic molecule geometry, balanced atom schematics and
  stoichiometry. Unsupported equations or diagrams are not universal science
  simulation. Further high-value additions include calculus/graph comparisons,
  unit-aware quantities, circuits and broader chemistry/biology study models.
- PDF rendering/page anchors, OCR, native file pickers, physical handwriting
  model download/accuracy, touch/stylus performance and actual Android/iOS
  device databases still require separate acceptance. Source-level iOS project
  deployment target is now 15.0 to match existing MLKit and file_selector_ios
  minimums; an Xcode native build was not run. Android APK deliberately not
  rebuilt or released. Actual memory/performance on a student phone unknown.
- Backup/restore is local plain JSON, not encrypted backups or multi-device
  sync. Existing optional account services have separate configuration and
  costs; core local study does not need them. Review ratings are student
  self-reports, not mastery or a grade.
- No credentials were added. Do not publish local .env files, signing files,
  student archives or private study data.

## Release boundary

Keep all work on the sequential source branches. No new APK, no main merge,
no GitHub Actions, no billing changes. Verify the full Flutter suite, host
SQLite checks, analyzer and package lock. Real platform tests and release
decisions remain explicitly separate.

Verified on the source branch: **144 Flutter tests, 11 additional host SQLite
checks**, no analyzer errors (lint and deprecation notices remain), and the
unchanged dependency lock resolved offline with checksum enforcement.
