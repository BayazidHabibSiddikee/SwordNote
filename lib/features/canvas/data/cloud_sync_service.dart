import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/canvas_note.dart';
import 'canvas_repository.dart';

class CloudSyncNotConfiguredException implements Exception {
  const CloudSyncNotConfiguredException();

  @override
  String toString() =>
      'Sign in to a configured Supabase project to sync notes.';
}

class CloudSyncProRequiredException implements Exception {
  const CloudSyncProRequiredException();

  @override
  String toString() => 'Cloud sync requires a Pro subscription.';
}

class CloudSyncResult {
  const CloudSyncResult({
    required this.uploaded,
    required this.downloaded,
    required this.unchanged,
    this.guestSkipped = 0,
    this.conflicts = 0,
  });

  final int guestSkipped, conflicts;
  final int uploaded;
  final int downloaded;
  final int unchanged;
}

class CloudSyncPlan {
  const CloudSyncPlan({
    required this.toUpload,
    required this.toDownload,
    required this.unchanged,
    this.conflicts = 0,
  });

  final int conflicts;
  final List<CanvasNote> toUpload;
  final List<CanvasNote> toDownload;
  final int unchanged;

  factory CloudSyncPlan.resolve(
    List<CanvasNote> localNotes,
    List<CanvasNote> cloudNotes,
  ) {
    final localById = {for (final note in localNotes) note.id: note};
    final cloudById = {for (final note in cloudNotes) note.id: note};
    final uploads = <CanvasNote>[];
    final downloads = <CanvasNote>[];
    var equal = 0, conflicts = 0;

    for (final local in localNotes) {
      final cloud = cloudById[local.id];
      final localTime = local.updatedAt.millisecondsSinceEpoch;
      final cloudTime = cloud?.updatedAt.millisecondsSinceEpoch;
      if (cloud == null || localTime > cloudTime!) {
        uploads.add(local);
      } else if (cloudTime > localTime) {
        downloads.add(cloud);
      } else {
        if (_contentKey(local) == _contentKey(cloud)) {
          equal++;
        } else {
          // Unequal content on the same millisecond is ambiguous. Preserve
          // both copies instead of deciding that either one is latest.
          conflicts++;
        }
      }
    }
    for (final cloud in cloudNotes) {
      if (!localById.containsKey(cloud.id)) downloads.add(cloud);
    }
    return CloudSyncPlan(
      toUpload: List.unmodifiable(uploads),
      toDownload: List.unmodifiable(downloads),
      unchanged: equal,
      conflicts: conflicts,
    );
  }

  static String _contentKey(CanvasNote note) => jsonEncode({
    'title': note.title,
    'strokes': note.strokes.map((stroke) => stroke.toJson()).toList(),
    'diagrams': note.diagrams.map((diagram) => diagram.toJson()).toList(),
    'flashcards': note.flashcards.map((card) => card.toJson()).toList(),
    'recognizedText': note.recognizedText,
  });
}

/// A narrow transport boundary; tests use a deterministic in-memory remote.
/// The production adapter is always scoped by current SDK account and RLS.
abstract interface class CloudSyncRemote {
  String? get currentUserId;
  Future<List<Map<String, dynamic>>> listRows(String owner);

  /// Insert only absent rows, or update only the exact observed revision.
  Future<bool> write(String owner, CanvasNote note, String? expectedRevision);
}

class SupabaseCloudSyncRemote implements CloudSyncRemote {
  SupabaseCloudSyncRemote(this.client);
  final SupabaseClient client;
  static const _pageSize = 500;

  @override
  String? get currentUserId => client.auth.currentUser?.id;

  void _requireOwner(String owner) {
    if (currentUserId != owner)
      throw StateError('Account changed during sync.');
  }

  @override
  Future<List<Map<String, dynamic>>> listRows(String owner) async {
    final rows = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      _requireOwner(owner);
      final page = await client
          .from('canvas_states')
          .select(
            'user_id,note_id,title,state_json,created_at,updated_at,sync_revision',
          )
          .eq('user_id', owner)
          .order('note_id', ascending: true)
          .range(offset, offset + _pageSize - 1);
      _requireOwner(owner);
      rows.addAll(page.cast<Map<String, dynamic>>());
      if (page.length < _pageSize) return rows;
      offset += _pageSize;
    }
  }

  @override
  Future<bool> write(
    String owner,
    CanvasNote note,
    String? expectedRevision,
  ) async {
    _requireOwner(owner);
    if (note.ownerUserId != owner || note.summaryOnly) {
      throw StateError(
        'Refusing to upload a notebook outside the current account.',
      );
    }
    final payload = note.toCloudRow(owner);
    try {
      final rows = expectedRevision == null
          ? await client.from('canvas_states').insert(payload).select('note_id')
          : await client
                .from('canvas_states')
                .update(payload)
                .eq('user_id', owner)
                .eq('note_id', note.id)
                .eq('sync_revision', expectedRevision)
                .select('note_id');
      _requireOwner(owner);
      return rows.length == 1 && rows.single['note_id'] == note.id;
    } on PostgrestException catch (error) {
      // A new row was written after our list operation. Do not upsert over it.
      if (expectedRevision == null && error.code == '23505') return false;
      rethrow;
    }
  }
}

class CloudSyncService {
  static final _revisionPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
  CloudSyncService({
    required SupabaseClient? client,
    required this.localRepository,
  }) : remote = client == null ? null : SupabaseCloudSyncRemote(client);
  CloudSyncService.withRemote({
    required this.remote,
    required this.localRepository,
  });

  final CloudSyncRemote? remote;
  final CanvasRepository localRepository;
  bool _running = false;

  Future<CloudSyncResult> sync({required bool isPro}) async {
    if (!isPro) throw const CloudSyncProRequiredException();
    final target = remote;
    final userId = target?.currentUserId;
    if (target == null || userId == null)
      throw const CloudSyncNotConfiguredException();
    if (_running) throw StateError('Sync is already running.');
    _running = true;
    bool current() => target.currentUserId == userId;
    void requireSameAccount() {
      if (!current())
        throw StateError(
          'Account changed during sync. Stop and sign in again.',
        );
    }

    try {
      // Never read, upload or move guest drafts as part of sync.
      final guestCount = await localRepository.countGuestNotes();
      requireSameAccount();
      final owned = await localRepository.listNotesForUser(userId);
      requireSameAccount();
      if (owned.any((n) => n.ownerUserId != userId || n.summaryOnly)) {
        throw StateError('Unexpected local notebook owner or summary.');
      }
      final remoteRows = await target.listRows(userId);
      requireSameAccount();
      final revisions = <String, String>{};
      final cloudNotes = <CanvasNote>[];
      // Validate every row before writing anything, including the revision
      // required by the additive server migration.
      for (final row in remoteRows) {
        final note = CanvasNote.fromCloudRow(row);
        final revision = row['sync_revision'];
        if (note.ownerUserId != userId ||
            revision is! String ||
            !_revisionPattern.hasMatch(revision) ||
            revisions.containsKey(note.id)) {
          throw StateError(
            'Unexpected cloud notebook owner, duplicate or sync revision.',
          );
        }
        revisions[note.id] = revision;
        cloudNotes.add(note);
      }
      final plan = CloudSyncPlan.resolve(owned, cloudNotes);
      final originalById = {for (final n in owned) n.id: n};
      var conflicts = plan.conflicts, uploaded = 0;

      // Finish network writes first; a network or authorization error must
      // not apply any local downloads. Remote partial success is retryable.
      for (final note in plan.toUpload) {
        requireSameAccount();
        final latest = await localRepository.getById(note.id, ownerId: userId);
        requireSameAccount();
        if (latest == null ||
            latest.ownerUserId != userId ||
            jsonEncode(latest.toRow()) != jsonEncode(note.toRow())) {
          conflicts++;
          continue;
        }
        final written = await target.write(userId, note, revisions[note.id]);
        requireSameAccount();
        if (written) {
          uploaded++;
        } else {
          conflicts++;
        }
      }
      requireSameAccount();
      final downloads = await localRepository.applyCloudDownloads(
        ownerId: userId,
        changes: [
          for (final n in plan.toDownload)
            (incoming: n, expected: originalById[n.id]),
        ],
        current: current,
      );
      requireSameAccount();
      return CloudSyncResult(
        uploaded: uploaded,
        downloaded: downloads.applied,
        unchanged: plan.unchanged,
        guestSkipped: guestCount,
        conflicts: conflicts + downloads.skipped,
      );
    } finally {
      _running = false;
    }
  }
}
