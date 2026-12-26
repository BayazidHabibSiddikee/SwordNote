import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/canvas_note.dart';

/// Hash only the base content the cloud actually syncs. Timestamp and local
/// study side tables are not evidence of a content edit.
String cloudContentDigest(CanvasNote note) {
  if (note.summaryOnly) throw StateError('Cannot sync a notebook summary.');
  return sha256
      .convert(
        utf8.encode(
          jsonEncode({
            'title': note.title,
            'strokes': note.strokes.map((stroke) => stroke.toJson()).toList(),
            'diagrams': note.diagrams
                .map((diagram) => diagram.toJson())
                .toList(),
            'flashcards': note.flashcards.map((card) => card.toJson()).toList(),
            'recognizedText': note.recognizedText,
          }),
        ),
      )
      .toString();
}

enum CloudSyncIssueReason {
  unknownHistory(
    'Different copies, no shared sync history',
    'Both versions are preserved. A timestamp alone cannot identify the correct copy.',
  ),
  bothEdited(
    'Both copies changed',
    'Both copies differ from the last agreed content. Neither was overwritten.',
  ),
  cloudMissing(
    'Cloud copy missing',
    'The local notebook is preserved. Sync will not recreate a possibly deleted cloud copy automatically.',
  ),
  localMissing(
    'Local copy missing',
    'The cloud notebook is preserved. Sync will not recreate a possibly deleted local copy automatically.',
  ),
  localChanged(
    'Local notebook changed during sync',
    'Sync skipped the old snapshot. Review the latest local version before retrying.',
  ),
  cloudChanged(
    'Cloud notebook changed during sync',
    'The observed cloud revision no longer matches. No replacement was made.',
  ),
  localIdentityCollision(
    'Local notebook identity unavailable',
    'A local ID is already occupied or became unavailable. No ownership was changed.',
  );

  const CloudSyncIssueReason(this.label, this.explanation);
  final String label, explanation;
}

/// Metadata only, scoped to the active account. Never contains ink, card
/// answers, raw IDs in the visible label, or titles belonging to other users.
class CloudSyncIssue {
  const CloudSyncIssue({
    required this.noteId,
    required this.reason,
    this.localTitle,
    this.cloudTitle,
    this.localUpdatedAt,
    this.cloudUpdatedAt,
    this.cloudRevision,
  });
  factory CloudSyncIssue.copies(
    CloudSyncIssueReason reason, {
    CanvasNote? local,
    CanvasNote? cloud,
  }) => CloudSyncIssue(
    noteId: (local ?? cloud)!.id,
    reason: reason,
    localTitle: local?.title,
    cloudTitle: cloud?.title,
    localUpdatedAt: local?.updatedAt,
    cloudUpdatedAt: cloud?.updatedAt,
  );
  final String noteId;
  final CloudSyncIssueReason reason;
  final String? localTitle, cloudTitle;
  final DateTime? localUpdatedAt, cloudUpdatedAt;
  // Opaque server revision, never rendered. Only populated by a completed sync.
  final String? cloudRevision;

  CloudSyncIssue withCloudRevision(String? revision) => CloudSyncIssue(
    noteId: noteId,
    reason: reason,
    localTitle: localTitle,
    cloudTitle: cloudTitle,
    localUpdatedAt: localUpdatedAt,
    cloudUpdatedAt: cloudUpdatedAt,
    cloudRevision: revision,
  );
}
