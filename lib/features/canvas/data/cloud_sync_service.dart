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
  });

  final int uploaded;
  final int downloaded;
  final int unchanged;
}

class CloudSyncPlan {
  const CloudSyncPlan({
    required this.toUpload,
    required this.toDownload,
    required this.unchanged,
  });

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
    var equal = 0;

    for (final local in localNotes) {
      final cloud = cloudById[local.id];
      if (cloud == null || local.updatedAt.isAfter(cloud.updatedAt)) {
        uploads.add(local);
      } else if (cloud.updatedAt.isAfter(local.updatedAt)) {
        downloads.add(cloud);
      } else {
        if (_contentKey(local) == _contentKey(cloud)) {
          equal++;
        } else {
          // SQLite stores millisecond timestamps; retain local edits on ties.
          uploads.add(local);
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

class CloudSyncService {
  const CloudSyncService({required this.client, required this.localRepository});

  static const _pageSize = 500;
  final SupabaseClient? client;
  final CanvasRepository localRepository;

  Future<CloudSyncResult> sync({required bool isPro}) async {
    if (!isPro) throw const CloudSyncProRequiredException();
    final supabase = client;
    final userId = supabase?.auth.currentUser?.id;
    if (supabase == null || userId == null) {
      throw const CloudSyncNotConfiguredException();
    }

    void requireSameAccount() {
      if (supabase.auth.currentUser?.id != userId) {
        throw StateError(
          'Account changed during sync. Stop and sign in again.',
        );
      }
    }

    final allLocal = await localRepository.listNotes(ownerId: userId);
    requireSameAccount();
    final owned = <CanvasNote>[];
    for (final note in allLocal) {
      if (note.ownerUserId == userId) {
        owned.add(note);
      } else if (note.ownerUserId == null) {
        final claimed = _withOwner(note, userId);
        requireSameAccount();
        await localRepository.save(claimed, claimGuest: true);
        owned.add(claimed);
      }
    }

    requireSameAccount();
    final cloudRows = await _getAllRows(supabase, userId);
    requireSameAccount();
    final cloudNotes = cloudRows
        .map((row) => CanvasNote.fromCloudRow(row))
        .toList(growable: false);
    if (cloudNotes.any((note) => note.ownerUserId != userId)) {
      throw StateError('Unexpected cloud notebook owner.');
    }
    final plan = CloudSyncPlan.resolve(owned, cloudNotes);

    for (final note in plan.toDownload) {
      requireSameAccount();
      if (note.ownerUserId != userId)
        throw StateError('Unexpected cloud notebook owner.');
      await localRepository.save(note);
    }
    if (plan.toUpload.isNotEmpty) {
      requireSameAccount();
      await supabase
          .from('canvas_states')
          .upsert(
            plan.toUpload.map((note) => note.toCloudRow(userId)).toList(),
            onConflict: 'user_id,note_id',
          );
    }
    return CloudSyncResult(
      uploaded: plan.toUpload.length,
      downloaded: plan.toDownload.length,
      unchanged: plan.unchanged,
    );
  }

  Future<List<Map<String, dynamic>>> _getAllRows(
    SupabaseClient supabase,
    String userId,
  ) async {
    final rows = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      if (supabase.auth.currentUser?.id != userId)
        throw StateError('Account changed during sync.');
      final page = await supabase
          .from('canvas_states')
          .select('user_id,note_id,title,state_json,created_at,updated_at')
          .eq('user_id', userId)
          .order('note_id', ascending: true)
          .range(offset, offset + _pageSize - 1);
      rows.addAll(page.cast<Map<String, dynamic>>());
      if (page.length < _pageSize) return rows;
      offset += _pageSize;
    }
  }

  CanvasNote _withOwner(CanvasNote note, String userId) => CanvasNote(
    id: note.id,
    ownerUserId: userId,
    title: note.title,
    strokes: note.strokes,
    diagrams: note.diagrams,
    flashcards: note.flashcards,
    recognizedText: note.recognizedText,
    createdAt: note.createdAt,
    updatedAt: note.updatedAt,
  );
}
