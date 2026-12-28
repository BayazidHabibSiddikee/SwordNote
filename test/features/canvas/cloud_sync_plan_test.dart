import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/data/cloud_sync_service.dart';
import 'package:swordnote/features/canvas/domain/cloud_sync_review.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

void main() {
  test('uploads local-only notes and downloads remote-only notes', () {
    final local = _note('local', DateTime.utc(2026, 12, 22));
    final remote = _note('remote', DateTime.utc(2026, 12, 22));

    final plan = CloudSyncPlan.resolve([local], [remote]);

    expect(plan.toUpload.map((note) => note.id), ['local']);
    expect(plan.toDownload.map((note) => note.id), ['remote']);
    expect(plan.unchanged, 0);
  });

  test('one changed side follows the known content baseline regardless of clock order', () {
    final original = _note(
      'same',
      DateTime.utc(2026, 12, 22),
      title: 'Original',
    );
    final local = _note(
      'same',
      DateTime.utc(2026, 12, 21),
      title: 'Local edit',
    );
    final remote = _note(
      'same',
      DateTime.utc(2026, 12, 23),
      title: 'Remote edit',
    );
    final baseline = {'same': cloudContentDigest(original)};
    final download = CloudSyncPlan.resolve(
      [original],
      [remote],
      baselines: baseline,
    );
    final upload = CloudSyncPlan.resolve(
      [local],
      [original],
      baselines: baseline,
    );
    expect(download.toDownload.single.title, 'Remote edit');
    expect(upload.toUpload.single.title, 'Local edit');
    final conflict = CloudSyncPlan.resolve(
      [local],
      [remote],
      baselines: baseline,
    );
    expect(conflict.issues.single.reason, CloudSyncIssueReason.bothEdited);
    expect(conflict.toUpload, isEmpty);
    expect(conflict.toDownload, isEmpty);
  });

  test(
    'missing previously synced side is deferred, never recreated automatically',
    () {
      final n = _note('same', DateTime.utc(2026));
      final baseline = {'same': cloudContentDigest(n)};
      expect(
        CloudSyncPlan.resolve(
          [n],
          [],
          baselines: baseline,
        ).issues.single.reason,
        CloudSyncIssueReason.cloudMissing,
      );
      expect(
        CloudSyncPlan.resolve([], [
          n,
        ], baselines: baseline).issues.single.reason,
        CloudSyncIssueReason.localMissing,
      );
    },
  );

  test(
    'reports different content on a timestamp tie and skips identical notes',
    () {
      final local = _note('same', DateTime.utc(2026, 12, 22), title: 'Local');
      final changedRemote = _note(
        'same',
        DateTime.utc(2026, 12, 22),
        title: 'Remote',
      );
      final sameRemote = _note(
        'same',
        DateTime.utc(2026, 12, 22),
        title: 'Local',
      );

      final conflict = CloudSyncPlan.resolve([local], [changedRemote]);
      expect(conflict.toUpload, isEmpty);
      expect(conflict.toDownload, isEmpty);
      expect(conflict.conflicts, 1);
      expect(
        conflict.issues.single.reason,
        CloudSyncIssueReason.unknownHistory,
      );
      final identical = CloudSyncPlan.resolve([local], [sameRemote]);
      expect(identical.toUpload, isEmpty);
      expect(identical.toDownload, isEmpty);
      expect(identical.unchanged, 1);
    },
  );

  test('treats study flashcards as part of synced note content', () {
    final local = _note(
      'same',
      DateTime.utc(2026, 12, 22),
      flashcards: const [CanvasFlashcard(front: 'Question', back: 'Answer')],
    );
    final remote = _note('same', DateTime.utc(2026, 12, 22));

    final plan = CloudSyncPlan.resolve([local], [remote]);

    expect(plan.toUpload, isEmpty);
    expect(plan.toDownload, isEmpty);
    expect(plan.conflicts, 1);
  });
}

CanvasNote _note(
  String id,
  DateTime updatedAt, {
  String title = 'Note',
  List<CanvasFlashcard> flashcards = const [],
}) => CanvasNote(
  id: id,
  ownerUserId: 'student-1',
  title: title,
  strokes: const [],
  flashcards: flashcards,
  createdAt: DateTime.utc(2026, 12, 22),
  updatedAt: updatedAt,
);
