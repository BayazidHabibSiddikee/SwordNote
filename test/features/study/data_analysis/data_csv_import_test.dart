import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_csv_import.dart';
import 'package:swordnote/features/study/data_analysis/data_csv_import_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/data_analysis/data_study_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../../integration/learning_workspace_test.dart' show openHost, makeNote;
import '../../science_lab/chemical_composition_screen_test.dart' show reveal;

const csv = '"Elapsed, seconds","Distance (m)"\n0,0\n1,2\n2,4\n2,4';
ExperimentSnapshot saved({
  String raw = csv,
  bool header = true,
  String? pairs,
}) {
  final r = DataCsvImport.parse(raw, hasHeader: header);
  return ExperimentSnapshot.data(
    source: raw,
    pairs: pairs ?? r.pairs,
    xLabel: r.xLabel,
    yLabel: r.yLabel,
    showFit: true,
    csvHeader: header,
  );
}

SavedFormulaPin pin(String id, ExperimentSnapshot s) =>
    SavedFormulaPin(id: id, payload: s.encode(), createdAt: DateTime.utc(2026));
void main() {
  test('explicit headers, quoted commas/doubled quotes, BOM, CRLF, duplicates and exact order', () {
    const raw =
        '\ufeff"Time, s","Height ""m"""\r\n"1e0",2\r\n.5,-1e1\r\n1,2\r\n';
    final r = DataCsvImport.parse(raw, hasHeader: true);
    expect(r.raw, raw);
    expect(r.xLabel, 'Time, s');
    expect(r.yLabel, 'Height "m"');
    expect(r.study.points, [
      (x: 1.0, y: 2.0),
      (x: .5, y: -10.0),
      (x: 1.0, y: 2.0),
    ]);
    expect(DataStudy.parse(r.pairs).points, r.study.points);
    final without = DataCsvImport.parse('2,4\n0,0\n1,2', hasHeader: false);
    expect(without.xLabel, '');
    expect(without.yLabel, '');
    expect(without.study.fit!.slope, 2);
    expect(
      () => DataCsvImport.parse(csv, hasHeader: false),
      throwsFormatException,
    );
    // Numeric first row is never guessed as a header.
    expect(
      DataCsvImport.parse(
        '1,2\n2,4\n3,6',
        hasHeader: false,
      ).study.points.length,
      3,
    );
    expect(
      DataCsvImport.parse('1,2\n2,4\n3,6', hasHeader: true).study.points.length,
      2,
    );
  });
  test('invalid row, missing cell, quote, formula, out-of-range and oversized input reject the entire import', () {
    for (final bad in [
      '1,2\n3',
      '1,2\n3,4,5',
      '1,2\n3,',
      '1,2\n,3',
      '1,2\n\n3,4',
      '1,2\n3,4\n\n',
      '1,2\n"3,4',
      '1,2\n"3"junk,4',
      '1,2\n"3\n4",5',
      '1,2\n=1+2,4',
      '1,2\n1e-999,4',
      '1,2\nNaN,4',
      '1,2\n1000000001,4',
      '1,2\n1e-10,4',
      '1,2\n"1,000",4',
      '1,2\r3,4',
      '1,2\n3,4${' ' * 4096}',
    ]) {
      expect(
        () => DataCsvImport.parse(bad, hasHeader: false),
        throwsFormatException,
        reason: bad,
      );
    }
    expect(
      () => DataCsvImport.parse('x,,y\n1,2\n3,4', hasHeader: true),
      throwsFormatException,
    );
    expect(
      () => DataCsvImport.parse('${'x' * 41},y\n1,2\n3,4', hasHeader: true),
      throwsFormatException,
    );
    expect(
      () => DataCsvImport.parse(
        List.generate(81, (i) => '$i,$i').join('\n'),
        hasHeader: false,
      ),
      throwsFormatException,
    );
    expect(
      DataCsvImport.parse(
        List.generate(80, (i) => '$i,$i').join('\n'),
        hasHeader: false,
      ).study.points.length,
      80,
    );
  });
  test('strict optional CSV source preserves raw input and editable pairs, legacy snapshots still decode', () {
    final a = saved(pairs: 'Data: (0,0), (1,3), (2,6)');
    final b = ExperimentSnapshot.decode(a.encode());
    expect(b.encode(), a.encode());
    expect(b.source, csv);
    expect(b.csvHeader, true);
    expect(DataStudy.parse(b.pairs!).fit!.slope, 3);
    final report = StudyReport.fromPin(pin('a', b))!;
    expect(report.evidence, contains(csv));
    expect(report.evidence, contains('first row interpreted as column labels'));
    expect(report.evidence, contains('Computed least-squares slope: 3.0'));
    final legacy = ExperimentSnapshot.data(
      source: DataStudy.example,
      pairs: DataStudy.example,
      xLabel: 'x',
      yLabel: 'y',
      showFit: true,
    );
    expect(ExperimentSnapshot.decode(legacy.encode()).csvHeader, isNull);
    expect(jsonDecode(legacy.encode()).containsKey('csvHeader'), false);
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final bad in [
      {'csvHeader': false},
      {'csvHeader': null},
      {'csvHeader': 'true'},
      {'source': 'x,y\n1,2\n3,=SUM(4)'},
      {'pairs': 'Data: (1,2)'},
      {'extra': 'fake output'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...bad})),
        throwsFormatException,
      );
    }
    final noHeader = saved(raw: '0,0\n1,2', header: false);
    expect(noHeader.csvHeader, false);
    expect(noHeader.xLabel, '');
    expect(
      SavedStudyComparison.compare(
        SavedStudyEntry.fromPin(pin('a', noHeader)),
        SavedStudyEntry.fromPin(pin('b', noHeader)),
      ).comparable,
      false,
    );
  });
  test('CSV data over 512 characters persists, archive rejects corruption, restores exact source and indexes it', () async {
    final raw =
        'Time (s),Distance (m)\n${List.generate(70, (i) => '$i,${i * 2}.00000000').join('\n')}';
    expect(raw.length, greaterThan(512));
    final snapshot = saved(raw: raw);
    final repo = await openHost();
    await repo.save(makeNote('lab', 'Lab notebook', 'alice'));
    await repo.saveExperimentPin('lab', 'alice', snapshot);
    expect(await repo.listFormulaPins('lab', 'bob'), isEmpty);
    await expectLater(
      repo.saveExperimentPin('lab', 'bob', snapshot),
      throwsStateError,
    );
    final archive = await repo.archive.capture('alice');
    final corrupt = jsonDecode(utf8.decode(archive.bytes));
    final row = (corrupt['tables']['note_formula_pins'] as List).single;
    row['payload'] = jsonEncode({
      ...jsonDecode(row['payload']),
      'csvHeader': null,
    });
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
      throwsFormatException,
    );
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final restored = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(restored.experimentSnapshot!.encode(), snapshot.encode());
    expect(note.strokes.single.points.single.x, 15);
    final result = await StudySearch(repo).run(
      'reviewed CSV',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(result!.matches.single.noteId, note.id);
  });
  testWidgets(
    'review must be current, long paste not truncated, header explicitly chosen',
    (t) async {
      await t.pumpWidget(const MaterialApp(home: DataCsvImportScreen()));
      final input = find.byKey(const ValueKey('csv-input')),
          review = find.byKey(const ValueKey('csv-review')),
          use = find.byKey(const ValueKey('csv-use'));
      expect(t.widget<FilledButton>(use).onPressed, isNull);
      await t.enterText(input, 'x,y\n1,2\n3,4');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, review);
      await t.tap(review);
      await t.pumpAndSettle();
      expect(find.textContaining('Row 1:'), findsOneWidget);
      final header = find.byKey(const ValueKey('csv-header'));
      await reveal(t, header);
      await t.tap(header);
      await t.pumpAndSettle();
      await reveal(t, review);
      await t.tap(review);
      await t.pumpAndSettle();
      expect(find.text('2 valid pairs'), findsOneWidget);
      expect(t.widget<FilledButton>(use).onPressed, isNotNull);
      await reveal(t, input);
      await t.enterText(input, 'x,y\n1,2\n3,4\n5,');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(use).onPressed, isNull);
      final long = 'x,y\n1,2\n3,4${' ' * 4096}';
      await t.enterText(input, long);
      expect(t.widget<TextField>(input).controller!.text, long);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, review);
      await t.tap(review);
      await t.pumpAndSettle();
      expect(find.textContaining('at most 4096 characters'), findsOneWidget);
      expect(t.widget<FilledButton>(use).onPressed, isNull);
    },
  );
  testWidgets(
    'compact notebook imports reviewed CSV directly, edits, saves, reopens and resets to exact original',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Lab',
            initialText: 'F=mg',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong callback'),
            saveExperiment: (s) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin('csv', s));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('New visualization'));
      await tap(key('visualize-import-csv'));
      await t.enterText(key('csv-input'), csv);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(key('csv-header'));
      await tap(key('csv-review'));
      expect(find.text('4 valid pairs'), findsOneWidget);
      await reveal(t, key('csv-point-3'));
      expect(find.text('(2.0, 4.0)'), findsNWidgets(2));
      await tap(key('csv-use'));
      expect(find.byType(DataStudyScreen), findsOneWidget);
      final pairs = key('data-pairs'), x = key('data-x-label');
      expect(
        t.widget<TextField>(pairs).controller!.text,
        DataCsvImport.parse(csv, hasHeader: true).pairs,
      );
      expect(t.widget<TextField>(x).controller!.text, 'Elapsed, seconds');
      await reveal(t, key('data-slope'));
      expect(find.text('Slope: 2'), findsOneWidget);
      await reveal(t, pairs);
      await t.enterText(pairs, 'Data: (0,0), (1,3), (2,6)');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('data-slope'));
      expect(find.text('Slope: 3'), findsOneWidget);
      final save = key('save-experiment-study');
      await tap(save);
      expect(pins, isEmpty);
      await tap(save);
      expect(pins.single.experimentSnapshot!.source, csv);
      expect(
        pins.single.experimentSnapshot!.pairs,
        'Data: (0,0), (1,3), (2,6)',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        'F=mg',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Data analysis experiment'));
      expect(
        t.widget<TextField>(pairs).controller!.text,
        'Data: (0,0), (1,3), (2,6)',
      );
      await tap(key('data-csv-source'));
      expect(find.text(csv), findsOneWidget);
      await tap(find.text('Reset to original data'));
      await reveal(t, pairs);
      expect(
        t.widget<TextField>(pairs).controller!.text,
        DataCsvImport.parse(csv, hasHeader: true).pairs,
      );
      expect(
        pins.single.experimentSnapshot!.pairs,
        'Data: (0,0), (1,3), (2,6)',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'importing into a current data study creates separate draft and back keeps original edits',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(home: DataStudyScreen(source: DataStudy.example)),
      );
      final pairs = find.byKey(const ValueKey('data-pairs'));
      await t.enterText(pairs, 'Data: (1,5), (2,7)');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final import = find.byKey(const ValueKey('data-import-csv'));
      await reveal(t, import);
      await t.tap(import);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('csv-input')), '1,2\n3,4');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final review = find.byKey(const ValueKey('csv-review'));
      await reveal(t, review);
      await t.tap(review);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('csv-use')));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(pairs).controller!.text,
        'Data: (1.0,2.0),(3.0,4.0)',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(pairs).controller!.text, 'Data: (1,5), (2,7)');
    },
  );
}
