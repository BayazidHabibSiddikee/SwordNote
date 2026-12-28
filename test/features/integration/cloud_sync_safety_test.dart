import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/data/cloud_sync_service.dart';
import 'package:swordnote/features/canvas/domain/cloud_sync_review.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';

import 'learning_workspace_test.dart' show openHost, makeNote, forceModel, at;

CanvasNote version(String id, String title, String owner, int days) =>
    CanvasNote(
      id: id,
      ownerUserId: owner,
      title: title,
      strokes: makeNote(id, title, owner).strokes,
      createdAt: at,
      updatedAt: at.add(Duration(days: days)),
    );

String revision(int i) =>
    '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}';
Map<String, dynamic> remoteRow(CanvasNote note, int rev) => {
  ...note.toCloudRow(note.ownerUserId!),
  'sync_revision': revision(rev),
};

class FakeRemote implements CloudSyncRemote {
  @override
  String? currentUserId = 'alice';
  final rows = <Map<String, dynamic>>[];
  final writes = <({String id, String? revision})>[];
  Future<void> Function()? duringRead;
  Future<void> Function(CanvasNote)? beforeWrite;
  bool failRead = false, failWrite = false;
  @override
  Future<List<Map<String, dynamic>>> listRows(String owner) async {
    if (owner != currentUserId) throw StateError('wrong account');
    final snapshot = rows.map((r) => Map<String, dynamic>.of(r)).toList();
    await duringRead?.call();
    if (failRead) throw StateError('network offline');
    return snapshot;
  }

  @override
  Future<Map<String, dynamic>?> readVersion(
    String owner,
    String noteId,
    String revision,
  ) async {
    expect(owner, currentUserId);
    final candidates = rows
        .where(
          (r) =>
              r['user_id'] == owner &&
              r['note_id'] == noteId &&
              r['sync_revision'] == revision,
        )
        .toList();
    await duringRead?.call();
    if (failRead) throw StateError('network offline');
    return candidates.isEmpty
        ? null
        : Map<String, dynamic>.of(candidates.single);
  }

  @override
  Future<bool> write(
    String owner,
    CanvasNote note,
    String? expectedRevision,
  ) async {
    expect(owner, currentUserId);
    expect(note.ownerUserId, owner);
    writes.add((id: note.id, revision: expectedRevision));
    await beforeWrite?.call(note);
    if (failWrite) throw StateError('network dropped');
    final index = rows.indexWhere(
      (r) => r['note_id'] == note.id && r['user_id'] == owner,
    );
    if (expectedRevision == null) {
      if (index >= 0) return false;
      rows.add(remoteRow(note, 0));
      return true;
    }
    if (index < 0 || rows[index]['sync_revision'] != expectedRevision)
      return false;
    rows[index] = remoteRow(note, 100 + writes.length);
    return true;
  }
}

Future<void> baseline(CanvasRepository repo, List<CanvasNote> agreed) async {
  await repo.applyCloudDownloads(
    ownerId: 'alice',
    changes: [],
    acknowledged: {
      for (final note in agreed) note.id: cloudContentDigest(note),
    },
    current: () => true,
  );
}

void main() {
  test('recover exact reviewed cloud edition as separate account-owned notebook, preserving both originals and local studies', () async {
    final repo = await openHost();
    final local = version('same', 'Local mechanics', 'alice', 0);
    await repo.save(local);
    await repo.saveFormulaPin('same', 'alice', forceModel());
    final cloud = CanvasNote(
      id: 'same',
      ownerUserId: 'alice',
      title: 'Cloud mechanics',
      strokes: local.strokes,
      flashcards: const [CanvasFlashcard(front: 'Force?', back: 'F=ma')],
      recognizedText: 'F=ma',
      createdAt: at,
      updatedAt: at,
      diagrams: const [
        CanvasDiagram(
          title: 'Figure',
          assetPath: 'diagram',
          x: 0,
          y: 0,
          width: 20,
          height: 20,
        ),
      ],
    );
    final remote = FakeRemote()..rows.add(remoteRow(cloud, 1));
    final service = CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    );
    final report = await service.sync(isPro: true);
    final issue = report.issues.single;
    expect(issue.cloudRevision, revision(1));
    final copy = await service.recoverCloudCopy(
      report: report,
      issue: issue,
      isPro: true,
      current: () => true,
    );
    expect(copy.id, isNot('same'));
    expect(copy.ownerUserId, 'alice');
    final saved = (await repo.getById(copy.id, ownerId: 'alice'))!;
    expect(saved.title, 'Cloud mechanics (Cloud recovery)');
    expect(saved.recognizedText, 'F=ma');
    expect(saved.flashcards.single.back, 'F=ma');
    expect(saved.diagrams.single.title, 'Figure');
    expect(
      saved.strokes.map((s) => s.toJson()),
      cloud.strokes.map((s) => s.toJson()),
    );
    expect(await repo.getById(copy.id, ownerId: 'bob'), isNull);
    expect(await repo.getById(copy.id), isNull);
    expect((await repo.getById('same', ownerId: 'alice'))!.title, local.title);
    expect(await repo.listFormulaPins('same', 'alice'), hasLength(1));
    expect(await repo.listFormulaPins(copy.id, 'alice'), isEmpty);
    expect(remote.rows.single['title'], cloud.title);
    expect(remote.writes, isEmpty);
    expect(await repo.listCloudSyncBaselines('alice'), isEmpty);
    final next = await service.sync(isPro: true);
    expect(next.uploaded, 1);
    expect(remote.writes.single.id, copy.id);
    expect(next.issues.single.noteId, 'same');
  });

  test('changed or missing remote revision, offline, expired Pro and account change never insert recovery', () async {
    final repo = await openHost();
    await repo.save(version('same', 'Local', 'alice', 0));
    final cloud = version('same', 'Cloud', 'alice', 1);
    final remote = FakeRemote()..rows.add(remoteRow(cloud, 1));
    final service = CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    );
    final report = await service.sync(isPro: true);
    final issue = report.issues.single;
    Future<CanvasNote> recover({bool pro = true, bool Function()? current}) =>
        service.recoverCloudCopy(
          report: report,
          issue: issue,
          isPro: pro,
          current: current ?? () => true,
        );
    remote.rows[0] = remoteRow(cloud, 2);
    await expectLater(recover(), throwsStateError);
    remote.rows.clear();
    await expectLater(recover(), throwsStateError);
    remote.rows.add(remoteRow(cloud, 1));
    remote.failRead = true;
    await expectLater(recover(), throwsStateError);
    remote.failRead = false;
    await expectLater(
      recover(pro: false),
      throwsA(isA<CloudSyncProRequiredException>()),
    );
    await expectLater(recover(current: () => false), throwsStateError);
    remote.duringRead = () async {
      remote.currentUserId = 'bob';
    };
    await expectLater(recover(), throwsStateError);
    expect((await repo.listNotesForUser('alice')).single.id, 'same');
    expect(await repo.listNotesForUser('bob'), isEmpty);
    expect(remote.writes, isEmpty);
  });

  test('recovery insert rolls back if active account changes during SQLite transaction', () async {
    final repo = await openHost();
    final source = version('source', 'Cloud', 'alice', 0);
    var checks = 0;
    await expectLater(
      repo.recoverCloudCopy(
        source: source,
        ownerId: 'alice',
        current: () => ++checks < 3,
      ),
      throwsStateError,
    );
    expect(await repo.listNotesForUser('alice'), isEmpty);
    await expectLater(
      repo.recoverCloudCopy(
        source: source,
        ownerId: 'bob',
        current: () => true,
      ),
      throwsStateError,
    );
    expect(await repo.listNotesForUser('bob'), isEmpty);
  });

  test('actual SQLite remembers agreed content, syncs one-sided edits, then preserves both divergent copies', () async {
    final repo = await openHost();
    final original = version('same', 'Original', 'alice', 0);
    await repo.save(original);
    final remote = FakeRemote()..rows.add(remoteRow(original, 1));
    final service = CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    );
    expect((await service.sync(isPro: true)).unchanged, 1);
    expect(
      (await repo.listCloudSyncBaselines('alice'))['same'],
      cloudContentDigest(original),
    );
    expect(await repo.listCloudSyncBaselines('bob'), isEmpty);
    final local = version('same', 'Local edit', 'alice', 1);
    await repo.save(local);
    expect((await service.sync(isPro: true)).uploaded, 1);
    expect(
      (await repo.listCloudSyncBaselines('alice'))['same'],
      cloudContentDigest(local),
    );
    await repo.save(version('same', 'Another local edit', 'alice', 2));
    remote.rows[0] = remoteRow(version('same', 'Cloud edit', 'alice', 3), 5);
    final result = await service.sync(isPro: true);
    expect(result.issues.single.reason, CloudSyncIssueReason.bothEdited);
    expect(result.issues.single.localTitle, 'Another local edit');
    expect(result.issues.single.cloudTitle, 'Cloud edit');
    expect(
      (await repo.getById('same', ownerId: 'alice'))!.title,
      'Another local edit',
    );
    expect(remote.rows.single['title'], 'Cloud edit');
    expect(remote.writes.length, 1);
    expect(
      (await repo.listCloudSyncBaselines('alice'))['same'],
      cloudContentDigest(local),
    );
    final archive = await repo.archive.capture('alice');
    expect(archive.counts, isNot(contains('note_sync_baselines')));
    remote.rows.clear();
    expect(
      (await service.sync(isPro: true)).issues.single.reason,
      CloudSyncIssueReason.cloudMissing,
    );
    expect(remote.rows, isEmpty);
  });

  test('different preexisting copies with no common history do not sync by timestamp', () async {
    final repo = await openHost();
    await repo.save(version('same', 'Old local', 'alice', 0));
    final remote = FakeRemote()
      ..rows.add(remoteRow(version('same', 'New remote', 'alice', 9), 1));
    final result = await CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    ).sync(isPro: true);
    expect(result.issues.single.reason, CloudSyncIssueReason.unknownHistory);
    expect(result.downloaded, 0);
    expect(result.uploaded, 0);
    expect(remote.writes, isEmpty);
    expect((await repo.getById('same', ownerId: 'alice'))!.title, 'Old local');
    expect(await repo.listCloudSyncBaselines('alice'), isEmpty);
  });

  test('atomic download transaction rolls back when the local account changes mid-apply', () async {
    final repo = await openHost();
    final baseline = version('a', 'Original A', 'alice', 0);
    await repo.save(baseline);
    await repo.save(version('b', 'Original B', 'alice', 0));
    var checks = 0;
    await expectLater(
      repo.applyCloudDownloads(
        ownerId: 'alice',
        changes: [
          (
            incoming: version('a', 'Downloaded A', 'alice', 1),
            expected: baseline,
          ),
          (
            incoming: version('b', 'Downloaded B', 'alice', 1),
            expected: version('b', 'Original B', 'alice', 0),
          ),
        ],
        current: () => ++checks < 6,
      ),
      throwsStateError,
    );
    expect((await repo.getById('a', ownerId: 'alice'))!.title, 'Original A');
    expect((await repo.getById('b', ownerId: 'alice'))!.title, 'Original B');
  });

  test('failed remote read never claims guest drafts, writes, or touches private study data', () async {
    final repo = await openHost();
    await repo.save(makeNote('guest', 'Guest draft', null));
    await repo.saveFormulaPin('guest', null, forceModel());
    await repo.save(makeNote('owned', 'Account note', 'alice'));
    await repo.save(makeNote('foreign', 'Other owner', 'bob'));
    final remote = FakeRemote()..failRead = true;
    final service = CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    );
    await expectLater(service.sync(isPro: true), throwsStateError);
    expect((await repo.getById('guest'))!.ownerUserId, isNull);
    expect(await repo.listFormulaPins('guest', null), hasLength(1));
    expect(
      (await repo.getById('owned', ownerId: 'alice'))!.title,
      'Account note',
    );
    expect(
      (await repo.getById('foreign', ownerId: 'bob'))!.title,
      'Other owner',
    );
    expect(remote.writes, isEmpty);
  });

  test('successful sync uploads only owned notes and skips guest or foreign ID collisions, preserving local side data', () async {
    final repo = await openHost();
    await repo.save(makeNote('guest', 'Guest draft', null));
    await repo.save(makeNote('foreign', 'Other private notebook', 'bob'));
    await repo.save(version('upload', 'New local', 'alice', 2));
    await repo.save(version('download', 'Old local', 'alice', 0));
    await baseline(repo, [version('download', 'Old local', 'alice', 0)]);
    await repo.saveFormulaPin('download', 'alice', forceModel());
    await repo.saveStudyContent(
      'download',
      'alice',
      StudyContent.create(
        [const StudySection(title: 'Evidence', text: 'Keep this locally')],
        ['Physics'],
      ),
      expected: const StudyContent.empty(),
    );
    final remote = FakeRemote()
      ..rows.addAll([
        remoteRow(version('download', 'New remote', 'alice', 1), 4),
        remoteRow(version('guest', 'Remote collision', 'alice', 1), 2),
        remoteRow(version('foreign', 'Other collision', 'alice', 1), 2),
        remoteRow(version('new', 'Cloud only', 'alice', 1), 1),
      ]);
    final result = await CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    ).sync(isPro: true);
    expect(result.uploaded, 1);
    expect(result.downloaded, 2);
    expect(result.guestSkipped, 1);
    expect(result.conflicts, 2);
    expect(
      result.issues.every(
        (i) =>
            i.localTitle == null &&
            i.reason == CloudSyncIssueReason.localIdentityCollision,
      ),
      isTrue,
    );
    expect(remote.writes, [(id: 'upload', revision: null)]);
    expect((await repo.getById('guest'))!.title, 'Guest draft');
    expect(
      (await repo.getById('foreign', ownerId: 'bob'))!.title,
      'Other private notebook',
    );
    final downloaded = await repo.getById('download', ownerId: 'alice');
    expect(downloaded!.title, 'New remote');
    expect(downloaded.studyContent.sections.single.text, 'Keep this locally');
    expect(await repo.listFormulaPins('download', 'alice'), hasLength(1));
    expect((await repo.getById('new', ownerId: 'alice'))!.title, 'Cloud only');
    expect(await repo.getById('new', ownerId: 'bob'), isNull);
  });

  test('concurrent local changes and remote revision changes are skipped rather than overwritten', () async {
    final repo = await openHost();
    await repo.save(version('local-edit', 'Before sync', 'alice', 0));
    await repo.save(version('remote-edit', 'Local update', 'alice', 2));
    await repo.save(version('upload-edit', 'Upload snapshot', 'alice', 0));
    await baseline(repo, [
      version('local-edit', 'Before sync', 'alice', 0),
      version('remote-edit', 'Remote older', 'alice', 0),
    ]);
    final remote = FakeRemote()
      ..rows.addAll([
        remoteRow(version('local-edit', 'Remote newer', 'alice', 1), 5),
        remoteRow(version('remote-edit', 'Remote older', 'alice', 0), 9),
      ]);
    remote.duringRead = () async {
      await repo.save(
        version('local-edit', 'Concurrent local edit', 'alice', 3),
      );
      await repo.save(version('upload-edit', 'New local upload', 'alice', 3));
    };
    remote.beforeWrite = (note) async {
      final i = remote.rows.indexWhere((r) => r['note_id'] == note.id);
      remote.rows[i] = remoteRow(
        version(note.id, 'Concurrent remote edit', 'alice', 4),
        10,
      );
    };
    final result = await CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    ).sync(isPro: true);
    expect(result.uploaded, 0);
    expect(result.downloaded, 0);
    expect(result.conflicts, 3);
    expect(remote.writes, [(id: 'remote-edit', revision: revision(9))]);
    expect(
      remote.rows.singleWhere((r) => r['note_id'] == 'remote-edit')['title'],
      'Concurrent remote edit',
    );
    expect(
      (await repo.getById('local-edit', ownerId: 'alice'))!.title,
      'Concurrent local edit',
    );
    expect(
      (await repo.getById('upload-edit', ownerId: 'alice'))!.title,
      'New local upload',
    );
  });

  test(
    'network failure on upload leaves planned local downloads unchanged',
    () async {
      final repo = await openHost();
      await repo.save(
        version('down', 'Keep local until sync succeeds', 'alice', 0),
      );
      await repo.save(version('up', 'Local upload', 'alice', 0));
      await baseline(repo, [
        version('down', 'Keep local until sync succeeds', 'alice', 0),
      ]);
      final remote = FakeRemote()
        ..failWrite = true
        ..rows.add(remoteRow(version('down', 'Remote newer', 'alice', 1), 1));
      await expectLater(
        CloudSyncService.withRemote(
          remote: remote,
          localRepository: repo,
        ).sync(isPro: true),
        throwsStateError,
      );
      expect(
        (await repo.getById('down', ownerId: 'alice'))!.title,
        'Keep local until sync succeeds',
      );
      expect(remote.writes, [(id: 'up', revision: null)]);
    },
  );

  test('unexpected remote ownership or absent revision rejects whole plan, account change aborts', () async {
    final repo = await openHost();
    await repo.save(version('owned', 'Original', 'alice', 0));
    final remote = FakeRemote()
      ..rows.add(remoteRow(version('foreign', 'Foreign', 'bob', 1), 0));
    final service = CloudSyncService.withRemote(
      remote: remote,
      localRepository: repo,
    );
    await expectLater(service.sync(isPro: true), throwsStateError);
    remote.rows.clear();
    remote.rows.add(
      version('owned', 'Missing revision', 'alice', 1).toCloudRow('alice'),
    );
    await expectLater(service.sync(isPro: true), throwsStateError);
    remote.rows.clear();
    remote.duringRead = () async {
      remote.currentUserId = 'bob';
    };
    await expectLater(service.sync(isPro: true), throwsStateError);
    expect(remote.writes, isEmpty);
    expect((await repo.getById('owned', ownerId: 'alice'))!.title, 'Original');
  });
}
