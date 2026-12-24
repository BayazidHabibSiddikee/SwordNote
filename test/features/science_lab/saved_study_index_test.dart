import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/enzyme_study.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/kinetics_study.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

SavedFormulaPin pin(String id, String payload, int day) => SavedFormulaPin(
  id: id,
  payload: payload,
  createdAt: DateTime.utc(2026, 12, day),
);
FormulaSnapshot weight() {
  final model = FormulaParser().parse('F=mg').model!;
  return FormulaSnapshot.capture(
    source: 'F=mg',
    model: model,
    values: {'m': 7.125, 'g': 8},
    axis: 'g',
    domainMin: 5,
    domainMax: 10,
  );
}

ExperimentSnapshot enzyme() => ExperimentSnapshot.enzyme(
  source: EnzymeStudy.example,
  study: EnzymeStudy(substrate: 6, km: 3, vmax: 12, range: 30),
);
ExperimentSnapshot kinetics() => ExperimentSnapshot.kinetics(
  source: KineticsStudy.example,
  study: KineticsStudy(
    order: KineticsOrder.second,
    initialConcentration: 2,
    rateConstant: .25,
    duration: 8,
  ),
  fraction: .25,
);
List<SavedFormulaPin> fixture() => [
  pin('weight', weight().encode(), 1),
  pin('enzyme', enzyme().encode(), 3),
  pin('kinetics', kinetics().encode(), 2),
  pin(
    'bad',
    '{"version":3,"kind":"unknown","source":"private unvalidated string"}',
    3,
  ),
];

void main() {
  test('saved study index categorizes validated types and searches edited data, not raw payloads', () {
    final entries = fixture().map(SavedStudyEntry.fromPin).toList();
    expect(entries.map((e) => e.subject).toList(), [
      SavedStudySubject.physics,
      SavedStudySubject.biology,
      SavedStudySubject.chemistry,
      SavedStudySubject.unavailable,
    ]);
    expect(
      filterSavedStudies(entries, query: 'enzyme Km 3.0').single.pin.id,
      'enzyme',
    );
    expect(
      filterSavedStudies(entries, query: '7.125 kg').single.pin.id,
      'weight',
    );
    expect(
      filterSavedStudies(entries, query: 'private unvalidated string'),
      isEmpty,
    );
    expect(
      filterSavedStudies(
        entries,
        subject: SavedStudySubject.unavailable,
      ).single.pin.id,
      'bad',
    );
    expect(
      filterSavedStudies(
        entries,
        subject: SavedStudySubject.chemistry,
        query: 'enzyme',
      ),
      isEmpty,
    );
    expect(
      filterSavedStudies(
        entries,
        sort: SavedStudySort.newest,
      ).map((e) => e.pin.id),
      ['bad', 'enzyme', 'kinetics', 'weight'],
    );
    expect(
      filterSavedStudies(
        entries,
        sort: SavedStudySort.oldest,
      ).map((e) => e.pin.id),
      ['weight', 'kinetics', 'bad', 'enzyme'],
    );
    expect(
      filterSavedStudies(
        entries,
        sort: SavedStudySort.title,
      ).map((e) => e.pin.id),
      ['enzyme', 'weight', 'kinetics', 'bad'],
    );
    final dilution = ChemistrySnapshot.dilution(
      source: 'Dilution of NaCl',
      amount: 1,
      amountUnit: AmountUnit.moles,
      initialVolume: 1,
      initialUnit: SolutionVolumeUnit.litres,
      finalVolume: 2,
      finalUnit: SolutionVolumeUnit.litres,
    );
    final chemistry = SavedStudyEntry.fromPin(pin('d', dilution.encode(), 1));
    expect(chemistry.subject, SavedStudySubject.chemistry);
    expect(chemistry.searchable, contains('Final volume 2.0 litres'));
  });

  test('actual Home study search includes edited formula inputs and respects notebook owners', () async {
    final repo = await openHost();
    await repo.save(makeNote('physics', 'Physics notebook', 'alice'));
    await repo.saveFormulaPin('physics', 'alice', weight());
    final found = await StudySearch(repo).run(
      '7.125 kg',
      'alice',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(found!.matches.single.noteId, 'physics');
    final other = await StudySearch(
      repo,
    ).run('7.125 kg', 'bob', current: () => true, kind: StudyMatchKind.visual);
    expect(other!.matches, isEmpty);
  });

  testWidgets(
    'compact library searches, filters, sorts, opens and removes without changing other studies',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final rows = fixture();
      final removed = <String>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Mixed studies',
            load: () async => List.of(rows),
            save: (_) async {},
            remove: (id) async {
              removed.add(id);
              rows.removeWhere((p) => p.id == id);
            },
            onAddReport: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      final query = find.byKey(const ValueKey('saved-study-search'));
      expect(find.text('4 of 4 saved studies'), findsOneWidget);
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.enterText(query, '7.125 kg');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.text('1 of 4 saved studies'), findsOneWidget);
      expect(find.text('F = mg'), findsOneWidget);
      expect(find.text('Enzyme saturation experiment'), findsNothing);
      await tap(find.text('F = mg'));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      expect(find.text('57 N'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(query).controller!.text, '7.125 kg');
      expect(find.text('1 of 4 saved studies'), findsOneWidget);
      await tap(find.text('Clear filters'));
      final subject = find.byKey(const ValueKey('saved-study-subject'));
      await tap(subject);
      await t.tap(find.text('Biology').last);
      await t.pumpAndSettle();
      expect(find.text('1 of 4 saved studies'), findsOneWidget);
      expect(find.text('Enzyme saturation experiment'), findsOneWidget);
      await t.enterText(query, 'no match');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.text('0 of 4 saved studies'), findsOneWidget);
      expect(find.textContaining('No saved studies match'), findsOneWidget);
      await tap(find.text('Clear filters'));
      final sort = find.byKey(const ValueKey('saved-study-sort'));
      await tap(sort);
      await t.tap(find.text('Oldest first').last);
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.byKey(const ValueKey('saved-study-weight'))).dy,
        lessThan(
          t.getTopLeft(find.byKey(const ValueKey('saved-study-kinetics'))).dy,
        ),
      );
      await tap(subject);
      await t.tap(find.text('Unavailable').last);
      await t.pumpAndSettle();
      expect(find.text('1 of 4 saved studies'), findsOneWidget);
      expect(find.text('Unavailable saved visualization'), findsOneWidget);
      expect(find.byKey(const ValueKey('study-report-bad')), findsNothing);
      final remove = find.byTooltip('Remove saved visualization');
      await tap(remove);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(removed, isEmpty);
      await tap(remove);
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(removed, ['bad']);
      expect(rows, hasLength(3));
      expect(find.text('0 of 3 saved studies'), findsOneWidget);
      await tap(find.text('Clear filters'));
      expect(find.text('3 of 3 saved studies'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'failed load retries and a valid report stays accessible after filtering',
    (t) async {
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Study',
            load: () async {
              if (++attempts == 1) throw StateError('load failed');
              return [pin('enzyme', enzyme().encode(), 3)];
            },
            save: (_) async {},
            remove: (_) async {},
            onAddReport: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      final retry = find.text('Could not load saved visualizations. Retry');
      await t.tap(retry);
      await t.pumpAndSettle();
      expect(find.text('1 of 1 saved studies'), findsOneWidget);
      final report = find.byKey(const ValueKey('study-report-enzyme'));
      await reveal(t, report);
      await t.tap(report);
      await t.pumpAndSettle();
      expect(find.textContaining('Enzyme saturation study'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );
}
