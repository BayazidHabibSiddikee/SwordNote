import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/data_analysis/data_diagnostics_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../../science_lab/chemical_composition_screen_test.dart' show reveal;
import '../../integration/learning_workspace_test.dart' show openHost, makeNote;

const noisy = 'Data: (1,2), (2,4), (3,3)';
ExperimentSnapshot snapshot(String pairs) => ExperimentSnapshot.data(
  source: noisy,
  pairs: pairs,
  xLabel: 'Time (s)',
  yLabel: 'Distance (m)',
  showFit: true,
);
SavedFormulaPin pin(String id, ExperimentSnapshot s) =>
    SavedFormulaPin(id: id, payload: s.encode(), createdAt: DateTime.utc(2026));
void main() {
  test('sample statistics and residuals agree with hand calculations', () {
    final d = DataStudy.parse(noisy).diagnostics;
    expect(d.x.mean, 2);
    expect(d.x.median, 2);
    expect(d.x.range, 2);
    expect(d.x.sampleVariance, 1);
    expect(d.x.sampleStandardDeviation, 1);
    expect(d.y.mean, 3);
    expect(d.y.median, 3);
    expect(d.y.sampleVariance, 1);
    expect(d.fit!.slope, .5);
    expect(d.fit!.correlation, closeTo(.5, 1e-12));
    expect(d.fit!.rSquared, closeTo(.25, 1e-12));
    expect(d.rows.map((p) => p.fittedY), [2.5, 3.0, 3.5]);
    expect(d.rows.map((p) => p.residual), [-.5, 1.0, -.5]);
    expect(d.sumSquaredErrors, 1.5);
    expect(d.rootMeanSquaredError, closeTo(math.sqrt(.5), 1e-12));
    expect(d.meanAbsoluteError, closeTo(2 / 3, 1e-12));
    expect(d.maxAbsoluteResidual, 1);
    final duplicates = DataStudy.parse('Data: (3,4),(1,2),(1,2),(2,3)')
        .diagnostics;
    expect(duplicates.x.median, 1.5);
    expect(duplicates.rows.map((p) => p.x), [3, 1, 1, 2]);
    final inverse = DataStudy.parse('Data: (0,3),(1,2),(2,1)').diagnostics;
    expect(inverse.fit!.correlation, -1);
    expect(inverse.rootMeanSquaredError, 0);
  });
  test('constant X has no fit or errors, constant Y has zero residuals and undefined correlation', () {
    final x = DataStudy.parse('Data: (1,2),(1,4)').diagnostics;
    expect(x.fit, isNull);
    expect(x.x.sampleStandardDeviation, 0);
    expect(x.y.sampleVariance, 2);
    expect(x.rows.every((r) => r.fittedY == null && r.residual == null), true);
    expect(x.rootMeanSquaredError, isNull);
    expect(x.maxAbsoluteResidual, isNull);
    expect(x.toCsv().split('\n')[1], '1,1.0,2.0,,');
    final y = DataStudy.parse('Data: (1,2),(3,2)').diagnostics;
    expect(y.fit!.correlation, isNull);
    expect(y.fit!.rSquared, isNull);
    expect(y.y.sampleStandardDeviation, 0);
    expect(y.rootMeanSquaredError, 0);
    expect(y.maxAbsoluteResidual, 0);
    expect(residualPlotLimit(y), 1);
  });
  test('centered residuals retain a small error at a large Y offset and sample spread', () {
    final d = DataStudy.parse(
      'Data: (1,999999999),(2,999999999.0000001),(3,999999999)',
    ).diagnostics;
    final ulp = d.rows[1].observedY - d.rows[0].observedY;
    expect(ulp, greaterThan(0));
    expect(d.rows[0].residual, closeTo(-ulp / 3, 1e-20));
    expect(d.rows[1].residual, closeTo(2 * ulp / 3, 1e-20));
    expect(d.y.sampleVariance, closeTo(ulp * ulp / 3, 1e-26));
    expect(d.rootMeanSquaredError, greaterThan(0));
    final wide = DataStudy.parse('Data: (-1e9,-1e9),(0,0),(1e9,1e9)')
        .diagnostics;
    expect(wide.x.sampleVariance, 1e18);
    expect(wide.rootMeanSquaredError, 0);
    final balanced = DataStudy.parse('Data: (1e9,1),(1e-9,2),(-1e9,3)')
        .diagnostics;
    expect(balanced.x.mean, closeTo(1e-9 / 3, 1e-24));
  });
  test('CSV separates observed and fitted fields, keeps order and leaves unavailable cells blank', () {
    final d = DataStudy.parse(noisy).diagnostics;
    expect(
      d.toCsv(),
      'row,x_observed,y_observed,y_fitted,residual_y_minus_fitted\n1,1.0,2.0,2.5,-0.5\n2,2.0,4.0,3.0,1.0\n3,3.0,3.0,3.5,-0.5',
    );
    expect(
      DataStudy.parse('Data: (1,2),(1,3)').diagnostics.toCsv().split('\n').last,
      '2,1.0,3.0,,',
    );
  });
  test('saved report and compatible comparison recompute diagnostics without fabricated differences', () {
    final a = pin('a', snapshot(noisy)),
        b = pin('b', snapshot('Data: (1,2),(2,4),(3,6)'));
    final report = StudyReport.fromPin(a)!;
    expect(report.evidence, contains('Y sample variance: 1.0'));
    expect(
      report.evidence,
      contains('RMSE (divide by n before square root): ${math.sqrt(.5)}'),
    );
    expect(report.evidence, contains('not causal or predictive'));
    final c = SavedStudyComparison.compare(
      SavedStudyEntry.fromPin(a),
      SavedStudyEntry.fromPin(b),
    );
    expect(
      c.rows.singleWhere((r) => r.a.key == 'rmse').delta,
      closeTo(-math.sqrt(.5), 1e-12),
    );
    final bad = pin('c', snapshot('Data: (1,2),(1,3)'));
    final c2 = SavedStudyComparison.compare(
      SavedStudyEntry.fromPin(a),
      SavedStudyEntry.fromPin(bad),
    );
    expect(c2.rows.singleWhere((r) => r.a.key == 'rmse').delta, isNull);
  });
  test('saved SQLite and backup recover exact data with independently recomputed diagnostics', () async {
    final repo = await openHost();
    await repo.save(makeNote('lab', 'Lab notebook', 'alice'));
    await repo.saveExperimentPin('lab', 'alice', snapshot(noisy));
    expect(await repo.listFormulaPins('lab', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(archive, 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final p = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(p.experimentSnapshot!.encode(), snapshot(noisy).encode());
    expect(
      DataStudy.parse(p.experimentSnapshot!.pairs!)
          .diagnostics
          .sumSquaredErrors,
      1.5,
    );
    expect(
      StudyReport.fromPin(p)!.evidence,
      contains('Mean absolute residual'),
    );
  });
  testWidgets(
    'compact saved analysis opens diagnostics, copies only after preview, retains original data',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final p = pin('data', snapshot(noisy));
      var writes = 0;
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Lab',
            load: () async => [p],
            save: (_) async {
              writes++;
            },
            saveExperiment: (_) async {
              writes++;
            },
            remove: (_) async {
              writes++;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('Data analysis experiment'));
      await tap(key('open-data-diagnostics'));
      expect(find.byType(DataDiagnosticsScreen), findsOneWidget);
      await reveal(t, key('diagnostics-rmse'));
      expect(find.text('RMSE: 0.70710678'), findsOneWidget);
      await reveal(t, key('diagnostics-residual-plot'));
      expect(key('diagnostics-residual-plot'), findsOneWidget);
      await reveal(t, key('diagnostics-row-1'));
      expect(
        find.textContaining('Fitted Y: 3.0\nResidual: 1.0'),
        findsOneWidget,
      );
      await tap(key('diagnostics-export'));
      expect(copied, isNull);
      expect(
        t.widget<SelectableText>(key('diagnostics-csv-preview')).data,
        DataStudy.parse(noisy).diagnostics.toCsv(),
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(copied, isNull);
      await tap(key('diagnostics-export'));
      await t.tap(key('diagnostics-copy-csv'));
      await t.pumpAndSettle();
      expect(copied, DataStudy.parse(noisy).diagnostics.toCsv());
      await t.pageBack();
      await t.pumpAndSettle();
      await reveal(t, key('data-pairs'));
      expect(t.widget<TextField>(key('data-pairs')).controller!.text, noisy);
      expect(writes, 0);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'constant-X diagnostics visibly omit residual plot and preserve observed rows',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: DataDiagnosticsScreen(
            study: DataStudy.parse('Data: (1,2),(1,3)'),
            xLabel: 'x',
            yLabel: 'y',
          ),
        ),
      );
      final noFit = find.byKey(const ValueKey('diagnostics-no-fit'));
      await reveal(t, noFit);
      expect(noFit, findsOneWidget);
      expect(
        find.byKey(const ValueKey('diagnostics-residual-plot')),
        findsNothing,
      );
      final row = find.byKey(const ValueKey('diagnostics-row-0'));
      await reveal(t, row);
      expect(find.textContaining('Fitted Y: Unavailable'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );
}
