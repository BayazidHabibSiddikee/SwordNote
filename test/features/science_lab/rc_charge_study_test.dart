import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot saved() => ExperimentSnapshot.rc(
  source: RcChargeStudy.example,
  study: RcChargeStudy(voltage: 5, resistance: 2000, capacitanceUf: 1000),
  fraction: .2,
);
void main() {
  test('ideal RC reference values, KVL, current and energy across 5 tau', () {
    final s = RcChargeStudy.parse(RcChargeStudy.example);
    expect(s.tau, 1);
    expect(s.at(0).vc, 0);
    expect(s.at(0).currentMa, 5);
    expect(s.at(.2).time, 1);
    expect(s.at(.2).vc, closeTo(5 * (1 - math.exp(-1)), 1e-12));
    expect(s.at(.2).currentMa, closeTo(5 * math.exp(-1), 1e-12));
    expect(s.at(1).vc, closeTo(4.966310265, 1e-9));
    for (var i = 0; i <= 100; i++) {
      final state = s.at(i / 100);
      expect(state.vc + state.vr, closeTo(5, 1e-12));
      expect(state.currentMa, closeTo(state.vr, 1e-12));
      expect(state.energyMj, closeTo(.5 * state.vc * state.vc, 1e-12));
    }
    expect(
      RcChargeStudy(
        voltage: 0,
        resistance: 100,
        capacitanceUf: 10,
      ).at(.5).energyMj,
      0,
    );
    for (final raw in [
      'RC: V=5 V, R=0 ohm, C=1000 uF',
      'RC: V=50 V, R=1000 ohm, C=1000 uF',
      'RC: V=5 V, R=1000 ohm, C=1000 F',
      '${RcChargeStudy.example} with leakage',
    ]) {
      expect(() => RcChargeStudy.parse(raw), throwsFormatException);
    }
    expect(() => s.at(1.01), throwsFormatException);
  });
  test(
    'exact snapshot and corruption refusal; report and restored owner search',
    () async {
      final value = saved(),
          raw = jsonDecode(value.encode()) as Map<String, dynamic>;
      expect(
        ExperimentSnapshot.decode(value.encode()).encode(),
        value.encode(),
      );
      for (final change in [
        {'fraction': '-0.1'},
        {'voltage': 'Infinity'},
        {'resistance': '0.0'},
        {'capacitanceUf': '1e-999'},
        {'source': 'bad'},
        {'extra': 42},
        {'fraction': .2},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
          throwsFormatException,
        );
      }
      final repo = await openHost();
      await repo.save(makeNote('rc', 'Electronics', 'alice'));
      await repo.saveExperimentPin('rc', 'alice', value);
      await expectLater(
        repo.saveExperimentPin('rc', 'bob', value),
        throwsStateError,
      );
      expect(await repo.listFormulaPins('rc', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(pin.experimentSnapshot!.encode(), value.encode());
      expect(
        StudyReport.fromPin(pin)!.evidence,
        contains('Time constant: 2.0 s; simulated time: 2.0 s'),
      );
      final search = await StudySearch(repo).run(
        'R = 2000.0 ohm',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(search!.matches.single.noteId, note.id);
      expect(note.strokes.single.points.single.x, 15);
    },
  );
  testWidgets(
    'compact text route to RC, edit, scrub, play/pause and reopen saved state',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Electronics',
            initialText: RcChargeStudy.example,
            load: () async => pins,
            save: (_) async => throw StateError('not formula'),
            remove: (_) async {},
            saveExperiment: (value) async => pins.add(
              SavedFormulaPin(
                id: 'rc',
                payload: value.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('New visualization'));
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final tau = find.byKey(const ValueKey('rc-tau'));
      await reveal(t, tau);
      expect(find.text('Time constant: 1.000 s'), findsOneWidget);
      final r = find.byKey(const ValueKey('rc-resistance'));
      await reveal(t, r);
      t.widget<Slider>(r).onChanged!(2000);
      await t.pumpAndSettle();
      final fraction = find.byKey(const ValueKey('rc-fraction'));
      await reveal(t, fraction);
      t.widget<Slider>(fraction).onChanged!(.2);
      await t.pumpAndSettle();
      final vc = find.byKey(const ValueKey('rc-vc'));
      await reveal(t, vc);
      expect(find.text('Capacitor: 3.161 V'), findsOneWidget);
      final play = find.byKey(const ValueKey('rc-play'));
      await reveal(t, play);
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(play);
      await t.pumpAndSettle();
      await reveal(t, fraction);
      expect(t.widget<Slider>(fraction).value, greaterThan(.2));
      t.widget<Slider>(fraction).onChanged!(.2);
      await t.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final tile = find.text('RC charging experiment');
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await reveal(t, tau);
      expect(find.text('Time constant: 2.000 s'), findsOneWidget);
      await reveal(t, fraction);
      expect(t.widget<Slider>(fraction).value, .2);
      await reveal(t, play);
      expect(find.text('Play'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
