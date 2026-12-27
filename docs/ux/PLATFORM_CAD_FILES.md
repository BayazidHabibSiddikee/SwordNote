# Stage 166: cross-platform drawing files

This integration combines Stage 165 (304d10c10d938e3b4daacb426abea9106c7fec87)
with Codex's Linux student-workflow source
(9653d326c11c8882e8aa6dee22d07548c41f7167), retaining both parents and
the offline web renderer guard. The upstream branch documents actual Linux
note persistence, graph/PDF use, and one imperfect math OCR sample. Those
results are from the original Linux branch, not this merged revision.

The upstream CAD import adapter removed unused dependencies. This stage
completes the local file boundary: both image selection and STEP save use
the shared platform adapter rather than an Android-only method channel.
Selection is serialized, canceled/failed selections preserve the old sketch,
and leaving the screen cannot write new state. Images are restricted to
5 MiB and 20 megapixels, still images only, with PNG/JPEG/WebP metadata
checked via the already locked image package. Flutter's encoded
ImageDescriptor width/height are unsupported on web in the pinned SDK;
the portable decoder avoids that native-only feature. Thumbnail display
handles decoding errors. Clearing a view invalidates its generated code.
Cloud CAD remains unavailable without the configured HTTPS backend and
appropriate subscription. No service was contacted.

Verified locked offline package resolution (image stays at 4.14.0; no upgrade).
Seven CAD tests passed, including valid and malformed images, cancellation,
oversize, failed chooser, disposal, STEP save and stale-code invalidation,
plus the existing API client checks. Five offline worker tests passed.
The picker and backend used test adapters; these tests do not certify
physical chooser or cloud CAD availability. No APK or deployment.
