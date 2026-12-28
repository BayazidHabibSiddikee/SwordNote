import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';

import '../integration/learning_workspace_test.dart'
    show openHost, makeNote, forceModel;

VectorSnapshot experiment() => VectorSnapshot.capture(
  source: 'Vectors (3, 4) + (-1, 2)',
  model: VectorStudy(StudyVector(3.123456789, 4), StudyVector(5, -4)),
);

void main() {
  test(
    'preserve original source and exact edited components; recompute results',
    () {
      final original = experiment();
      final restored = VectorSnapshot.decode(original.encode());
      expect(restored.source, original.source);
      expect(restored.model.a.x, 3.123456789);
      expect(restored.model.sumX, original.model.sumX);
      expect(restored.model.sumY, 0);
      expect(restored.encode(), original.encode());
    },
  );

  test('invalid, unknown or lossy payload is refused', () {
    final valid = jsonDecode(experiment().encode()) as Map<String, dynamic>;
    for (final change in [
      {'version': 2},
      {'version': 1.0},
      {'kind': 'formula'},
      {'source': 'unknown input'},
      {'source': 'vectors (NaN, 1) + (2, 3)'},
      {
        'components': ['1.0', '2.0', '3.0'],
      },
      {
        'components': ['1.0', '2.0', '3.0', '1e-400'],
      },
      {
        'components': ['1.0', '2.0', '3.0', '1.0000000000000000001'],
      },
      {
        'components': ['1.0', '2.0', '3.0', 'NaN'],
      },
      {
        'components': ['1.0', '2.0', '3.0', '1000001.0'],
      },
      {
        'components': [1, 2, 3, 4],
      },
      {'result': 'forged'},
    ]) {
      final payload = jsonEncode({...valid, ...change});
      expect(
        () => VectorSnapshot.decode(payload),
        throwsFormatException,
        reason: change.toString(),
      );
      expect(
        SavedFormulaPin(
          id: 'x',
          payload: payload,
          createdAt: DateTime(2026),
        ).vectorSnapshot,
        isNull,
      );
    }
  });

  test('real SQLite saves both pin families, isolates owners, archives and restores exact vector', () async {
    final repo = await openHost();
    await repo.save(makeNote('vector-note', 'Vectors', 'alice'));
    await repo.save(makeNote('other', 'Other', 'bob'));
    final original = experiment();
    await repo.saveFormulaPin('vector-note', 'alice', forceModel());
    await repo.saveVectorPin('vector-note', 'alice', original);
    await expectLater(
      repo.saveVectorPin('vector-note', 'bob', original),
      throwsStateError,
    );
    expect(await repo.listFormulaPins('vector-note', 'bob'), isEmpty);
    final pins = await repo.listFormulaPins('vector-note', 'alice');
    expect(pins.length, 2);
    expect(
      pins.where((p) => p.snapshot != null).single.snapshot!.values['m'],
      7.125,
    );
    final vector = pins.where((p) => p.vectorSnapshot != null).single;
    expect(vector.vectorSnapshot!.encode(), original.encode());
    final backup = await repo.archive.capture('alice');
    expect(backup.counts['note_formula_pins'], 2);
    final malformed =
        jsonDecode(utf8.decode(backup.bytes)) as Map<String, dynamic>;
    final rows = malformed['tables']['note_formula_pins'] as List;
    final vectorRow = rows.firstWhere(
      (row) => jsonDecode(row['payload'])['kind'] == 'vector2d',
    );
    vectorRow['payload'] = jsonEncode({
      ...jsonDecode(original.encode()),
      'version': 99,
    });
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(malformed))),
      throwsFormatException,
    );
    await repo.archive.restore(backup, 'bob');
    final restored = (await repo.listNotesForUser('bob'))
        .singleWhere((n) => n.title == 'Vectors');
    final restoredPins = await repo.listFormulaPins(restored.id, 'bob');
    expect(
      restoredPins
          .where((p) => p.vectorSnapshot != null)
          .single
          .vectorSnapshot!
          .encode(),
      original.encode(),
    );
    expect(restoredPins.where((p) => p.snapshot != null).length, 1);
    await repo.removeFormulaPin('other', 'bob', vector.id);
    expect((await repo.listFormulaPins('vector-note', 'alice')).length, 2);
    await repo.removeFormulaPin('vector-note', 'alice', vector.id);
    expect(
      (await repo.listFormulaPins('vector-note', 'alice')).single.snapshot,
      isNotNull,
    );
    expect(
      (await repo.getById('vector-note', ownerId: 'alice'))!.strokes.length,
      1,
    );
  });

  test(
    'guest vector pin follows explicit claim and mixed families share the cap',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('guest-vector', 'Guest vectors', null));
      await repo.saveVectorPin('guest-vector', null, experiment());
      await repo.saveFormulaPin('guest-vector', null, forceModel());
      await repo.save(
        makeNote('guest-vector', 'Claimed vectors', 'alice'),
        claimGuest: true,
      );
      expect(await repo.listFormulaPins('guest-vector', null), isEmpty);
      expect(
        (await repo.listFormulaPins(
          'guest-vector',
          'alice',
        )).where((p) => p.vectorSnapshot != null).length,
        1,
      );
      for (var i = 2; i < 100; i++) {
        await repo.saveVectorPin('guest-vector', 'alice', experiment());
      }
      await expectLater(
        repo.saveFormulaPin('guest-vector', 'alice', forceModel()),
        throwsStateError,
      );
      await expectLater(
        repo.saveVectorPin('guest-vector', 'alice', experiment()),
        throwsStateError,
      );
      expect((await repo.listFormulaPins('guest-vector', 'alice')).length, 100);
    },
  );
}
