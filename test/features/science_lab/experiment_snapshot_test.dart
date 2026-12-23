import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart'
    show openHost, makeNote, forceModel;

ExperimentSnapshot diffusion() => ExperimentSnapshot.diffusion(
  source: DiffusionStudy.example,
  study: DiffusionStudy(left: 83.123456789, right: 19.5, exchange: .125),
  step: 7,
);
ExperimentSnapshot data() => ExperimentSnapshot.data(
  source: DataStudy.example,
  pairs: 'Data: (1, 2), (2, 8), (3, 14)',
  xLabel: 'Time (s)',
  yLabel: 'Displacement (m)',
  showFit: false,
);
void main() {
  test(
    'Exact edited data and diffusion state round-trip with real results',
    () {
      final d = ExperimentSnapshot.decode(diffusion().encode());
      expect(d.encode(), diffusion().encode());
      expect(d.step, 7);
      expect(d.diffusion!.left, 83.123456789);
      expect(d.diffusion!.at(7), diffusion().diffusion!.at(7));
      final p = ExperimentSnapshot.decode(data().encode());
      expect(p.encode(), data().encode());
      expect(p.source, DataStudy.example);
      expect(p.xLabel, 'Time (s)');
      expect(p.yLabel, 'Displacement (m)');
      expect(p.showFit, false);
      expect(DataStudy.parse(p.pairs!).fit!.slope, 6);
    },
  );

  test('Reject malformed versions, values, extra keys, controls and invalid edited data', () {
    final d = jsonDecode(diffusion().encode()) as Map<String, dynamic>;
    for (final changed in [
      {'version': 1.0},
      {'version': 2},
      {'source': 'other'},
      {'left': 'NaN'},
      {'left': '1e-999'},
      {'right': '1001.0'},
      {'step': -1},
      {'step': 21},
      {'step': 7.0},
      {'exchange': '0.51'},
      {'result': 42},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...d, ...changed})),
        throwsFormatException,
      );
    }
    final p = jsonDecode(data().encode()) as Map<String, dynamic>;
    for (final changed in [
      {'pairs': 'Data: (1, 2)'},
      {'showFit': 'false'},
      {'xLabel': 'bad\nlabel'},
      {'source': 'Diffusion: left 1, right 2 mmol/L'},
      {'worksheet': 'unknown'},
      {'yLabel': 'a' * 161},
      {'extra': 1},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...p, ...changed})),
        throwsFormatException,
      );
    }
  });

  test('Actual local SQLite, ownership, larger payload archive and search survive restoration', () async {
    final repo = await openHost();
    await repo.save(makeNote('experiment', 'Engineering study', 'alice'));
    await repo.save(makeNote('foreign', 'Other note', 'bob'));
    final large = ExperimentSnapshot.data(
      source: DataStudy.example,
      pairs: 'Data: ${List.filled(40, '(1,${'\t' * 80}2)').join(', ')}',
      xLabel: 'Frequency (Hz)',
      yLabel: 'Current (A)',
      showFit: false,
    );
    expect(large.encode().length, greaterThan(4096));
    await repo.saveFormulaPin('experiment', 'alice', forceModel());
    await repo.saveExperimentPin('experiment', 'alice', diffusion());
    await repo.saveExperimentPin('experiment', 'alice', large);
    await expectLater(
      repo.saveExperimentPin('experiment', 'bob', data()),
      throwsStateError,
    );
    expect(await repo.listFormulaPins('experiment', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    expect(archive.counts['note_formula_pins'], 3);
    final revised = jsonDecode(utf8.decode(archive.bytes));
    final row = (revised['tables']['note_formula_pins'] as List).firstWhere(
      (r) => jsonDecode(r['payload'])['kind'] == 'experiment',
    );
    row['payload'] = jsonEncode({...jsonDecode(row['payload']), 'version': 2});
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(revised))),
      throwsFormatException,
    );
    await repo.archive.restore(archive, 'bob');
    final restored = (await repo.listNotesForUser('bob'))
        .singleWhere((n) => n.title == 'Engineering study');
    final pins = await repo.listFormulaPins(restored.id, 'bob');
    expect(
      pins
          .where((p) => p.experimentSnapshot != null)
          .map((p) => p.experimentSnapshot!.encode())
          .toSet(),
      {diffusion().encode(), large.encode()},
    );
    final results = await StudySearch(
      repo,
    ).run('Frequency', 'bob', current: () => true, kind: StudyMatchKind.visual);
    expect(results!.matches.single.noteId, restored.id);
    expect(
      (await repo.getById(restored.id, ownerId: 'bob'))!.strokes.length,
      1,
    );
    await repo.removeFormulaPin(
      restored.id,
      'bob',
      pins.firstWhere((p) => p.experimentSnapshot != null).id,
    );
    expect((await repo.listFormulaPins(restored.id, 'bob')).length, 2);
    expect(
      (await repo.getById(restored.id, ownerId: 'bob'))!.strokes.length,
      1,
    );
  });
}
