import 'dart:convert';

import '../domain/cloud_sync_review.dart';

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
    required this.ownerId,
    required this.uploaded,
    required this.downloaded,
    required this.unchanged,
    this.guestSkipped = 0,
    this.issues = const [],
  });

  final String ownerId;
  final int guestSkipped, uploaded, downloaded, unchanged;
  final List<CloudSyncIssue> issues;
  int get conflicts => issues.length;
}

class CloudSyncPlan {
  const CloudSyncPlan({
    required this.toUpload,
    required this.toDownload,
    required this.agreed,
    required this.issues,
  });

  final List<CloudSyncIssue> issues;
  final List<CanvasNote> toUpload, toDownload, agreed;
  int get unchanged => agreed.length;
  int get conflicts => issues.length;

  factory CloudSyncPlan.resolve(
    List<CanvasNote> localNotes,
    List<CanvasNote> cloudNotes, {
    Map<String, String> baselines = const {},
  }) {
    final localById = {for (final note in localNotes) note.id: note};
    final cloudById = {for (final note in cloudNotes) note.id: note};
    final uploads = <CanvasNote>[],
        downloads = <CanvasNote>[],
        agreed = <CanvasNote>[];
    final issues = <CloudSyncIssue>[];
    for (final local in localNotes) {
      final cloud = cloudById[local.id], baseline = baselines[local.id];
      if (cloud == null) {
        if (baseline == null) {
          uploads.add(local);
        } else {
          issues.add(
            CloudSyncIssue.copies(
              CloudSyncIssueReason.cloudMissing,
              local: local,
            ),
          );
        }
        continue;
      }
      final localDigest = cloudContentDigest(local),
          remoteDigest = cloudContentDigest(cloud);
      if (localDigest == remoteDigest) {
        agreed.add(local);
      } else if (baseline == null) {
        issues.add(
          CloudSyncIssue.copies(
            CloudSyncIssueReason.unknownHistory,
            local: local,
            cloud: cloud,
          ),
        );
      } else if (localDigest == baseline) {
        downloads.add(cloud);
      } else if (remoteDigest == baseline) {
        uploads.add(local);
      } else {
        issues.add(
          CloudSyncIssue.copies(
            CloudSyncIssueReason.bothEdited,
            local: local,
            cloud: cloud,
          ),
        );
      }
    }
    for (final cloud in cloudNotes) {
      if (!localById.containsKey(cloud.id)) {
        if (baselines[cloud.id] == null) {
          downloads.add(cloud);
        } else {
          issues.add(
            CloudSyncIssue.copies(
              CloudSyncIssueReason.localMissing,
              cloud: cloud,
            ),
          );
        }
      }
    }
    return CloudSyncPlan(
      toUpload: List.unmodifiable(uploads),
      toDownload: List.unmodifiable(downloads),
      agreed: List.unmodifiable(agreed),
      issues: List.unmodifiable(issues),
    );
  }
}

/// A narrow transport boundary; tests use a deterministic in-memory remote.
/// The production adapter is always scoped by current SDK account and RLS.
abstract interface class CloudSyncRemote {
  String? get currentUserId;
  Future<List<Map<String, dynamic>>> listRows(String owner);

  /// Read only the exact reviewed account/note/revision, never a newer copy.
  Future<Map<String, dynamic>?> readVersion(
    String owner,
    String noteId,
    String revision,
  );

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
  Future<Map<String, dynamic>?> readVersion(
    String owner,
    String noteId,
    String revision,
  ) async {
    _requireOwner(owner);
    final result = await client
        .from('canvas_states')
        .select(
          'user_id,note_id,title,state_json,created_at,updated_at,sync_revision',
        )
        .eq('user_id', owner)
        .eq('note_id', noteId)
        .eq('sync_revision', revision)
        .maybeSingle();
    _requireOwner(owner);
    return result;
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

  /// Explicit recovery is read-only on the server, and insert-only locally.
  /// It preserves the old conflict and leaves the new copy eligible for a
  /// later separately confirmed account sync.
  Future<CanvasNote> recoverCloudCopy({
    required CloudSyncResult report,
    required CloudSyncIssue issue,
    required bool isPro,
    required bool Function() current,
  }) async {
    if (!isPro) throw const CloudSyncProRequiredException();
    final target = remote;
    final owner = report.ownerId;
    final revision = issue.cloudRevision;
    if (target == null) throw const CloudSyncNotConfiguredException();
    if (_running) throw StateError('Sync or recovery is already running.');
    if (!report.issues.contains(issue) ||
        issue.cloudTitle == null ||
        revision == null ||
        !_revisionPattern.hasMatch(revision)) {
      throw StateError('No reviewed cloud version is available.');
    }
    bool sameAccount() => current() && target.currentUserId == owner;
    void requireCurrent() {
      if (!sameAccount()) throw StateError('Account changed during recovery.');
    }

    requireCurrent();
    _running = true;
    try {
      final row = await target.readVersion(owner, issue.noteId, revision);
      requireCurrent();
      if (row == null ||
          row['user_id'] != owner ||
          row['note_id'] != issue.noteId ||
          row['sync_revision'] != revision) {
        throw StateError('Cloud edition no longer matches the reviewed copy.');
      }
      final source = CanvasNote.fromCloudRow(row);
      return await localRepository.recoverCloudCopy(
        source: source,
        ownerId: owner,
        current: sameAccount,
      );
    } finally {
      _running = false;
    }
  }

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
      final baselines = await localRepository.listCloudSyncBaselines(userId);
      requireSameAccount();
      final plan = CloudSyncPlan.resolve(
        owned,
        cloudNotes,
        baselines: baselines,
      );
      final originalById = {for (final n in owned) n.id: n};
      final cloudById = {for (final n in cloudNotes) n.id: n};
      final issues = [...plan.issues];
      final agreed = <String, String>{
        for (final n in plan.agreed) n.id: cloudContentDigest(n),
      };
      var uploaded = 0;

      // Finish network writes first; a network or authorization error must
      // not apply any local downloads. Remote partial success is retryable.
      for (final note in plan.toUpload) {
        requireSameAccount();
        final latest = await localRepository.getById(note.id, ownerId: userId);
        requireSameAccount();
        if (latest == null ||
            latest.ownerUserId != userId ||
            jsonEncode(latest.toRow()) != jsonEncode(note.toRow())) {
          issues.add(
            CloudSyncIssue.copies(
              CloudSyncIssueReason.localChanged,
              local: note,
              cloud: cloudById[note.id],
            ),
          );
          continue;
        }
        final written = await target.write(userId, note, revisions[note.id]);
        requireSameAccount();
        if (written) {
          uploaded++;
          agreed[note.id] = cloudContentDigest(note);
        } else {
          issues.add(
            CloudSyncIssue.copies(
              CloudSyncIssueReason.cloudChanged,
              local: note,
              cloud: cloudById[note.id],
            ),
          );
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
        acknowledged: agreed,
      );
      requireSameAccount();
      return CloudSyncResult(
        ownerId: userId,
        uploaded: uploaded,
        downloaded: downloads.applied,
        unchanged: plan.unchanged,
        guestSkipped: guestCount,
        issues: List.unmodifiable([
          for (final issue in [...issues, ...downloads.issues])
            issue.withCloudRevision(
              issue.cloudTitle != null &&
                      issue.reason != CloudSyncIssueReason.cloudChanged
                  ? revisions[issue.noteId]
                  : null,
            ),
        ]),
      );
    } finally {
      _running = false;
    }
  }
}
