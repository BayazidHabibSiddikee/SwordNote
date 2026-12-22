import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/data/cloud_sync_service.dart';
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

  test('last-write-wins when local and cloud copies have different times', () {
    final olderLocal = _note('same', DateTime.utc(2026, 12, 22));
    final newerRemote = _note('same', DateTime.utc(2026, 12, 23));
    final newerLocal = _note('same', DateTime.utc(2026, 12, 24));

    final download = CloudSyncPlan.resolve([olderLocal], [newerRemote]);
    final upload = CloudSyncPlan.resolve([newerLocal], [newerRemote]);

    expect(download.toDownload.single.updatedAt, newerRemote.updatedAt);
    expect(upload.toUpload.single.updatedAt, newerLocal.updatedAt);
  });

  test('keeps local content on a timestamp tie and skips identical notes', () {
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

    expect(CloudSyncPlan.resolve([local], [changedRemote]).toUpload, [local]);
    final identical = CloudSyncPlan.resolve([local], [sameRemote]);
    expect(identical.toUpload, isEmpty);
    expect(identical.toDownload, isEmpty);
    expect(identical.unchanged, 1);
  });
}

CanvasNote _note(String id, DateTime updatedAt, {String title = 'Note'}) =>
    CanvasNote(
      id: id,
      ownerUserId: 'student-1',
      title: title,
      strokes: const [],
      createdAt: DateTime.utc(2026, 12, 22),
      updatedAt: updatedAt,
    );
