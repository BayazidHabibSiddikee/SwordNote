import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/solve_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;

FormulaSolveResult solve(WrittenSolveProblem q) => FormulaSolver.solve(
  model: q.model,
  axis: q.unknown,
  values: q.values,
  target: q.target,
  lower: q.lower,
  upper: q.upper,
);
ExperimentSnapshot snapshot(WrittenSolveProblem q, {double? target}) =>
    ExperimentSnapshot.solve(
      study: SolveStudySnapshot.capture(
        formula: FormulaSnapshot.capture(
          source: q.formulaSource,
          model: q.model,
          values: q.values,
          axis: q.unknown,
          domainMin: q.lower,
          domainMax: q.upper,
        ),
        unknown: q.unknown,
        target: target ?? q.target,
        lower: q.lower,
        upper: q.upper,
        question: q.source,
      ),
    );
Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('plain equations support exact steps, Bengali digits and saved studies', () {
    for (final source in ['2x + 3 = 11', '১১ = ২x + ৩', '2x + 3 = x + 7']) {
      final problem = WrittenSolveProblem.tryParse(source)!;
      expect(problem.isBalance, isTrue, reason: source);
      expect(solve(problem).solutions.single.value, 4);
      final study = snapshot(problem).solve!;
      expect(study.question, source);
      expect(study.result.solutions.single.value, 4);
    }
    for (final axis in ['y', 'z']) {
      final q = WrittenSolveProblem.tryParse('2$axis = 6')!;
      expect(q.isBalance, isTrue);
      expect(solve(q).solutions.single.value, 3);
    }
    final quadratic = WrittenSolveProblem.tryParse('x² = 9')!;
    expect(solve(quadratic).solutions.map((s) => s.value), [-3, 3]);
    for (final invalid in ['y = 2x + 1', 'x + y = 0', '3=3', 'x=4 kg']) {
      expect(WrittenSolveProblem.tryParse(invalid), isNull, reason: invalid);
    }
  });

  testWidgets('exact algebra shows a solution beyond the graph range', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(mathSolver: true, initialText: '2x = 40'),
      ),
    );
    await tap(t, key('open-written-solver'));
    expect(t.widget<SelectableText>(key('solve-exact-answer')).data, 'x = 20');
    expect(find.textContaining('graph only checks'), findsOneWidget);
    expect(key('solve-root-0'), findsNothing);
  });

  testWidgets('the general composer keeps graph assignments and accepts algebra', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: TextVisualizationScreen()));
    final input = key('visualization-input');
    for (final graph in ['y = 3', 'y = 2x + 1']) {
      await t.enterText(input, graph);
      await t.pumpAndSettle();
      expect(key('open-written-solver'), findsNothing);
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNotNull);
    }
    await t.enterText(input, '2x + 3 = 11');
    await t.pumpAndSettle();
    await tap(t, key('open-written-solver'));
    expect(t.widget<SelectableText>(key('solve-root-0')).data, 'x ≈ 4.0');
  });


  test('written source survives owner-scoped archive and search', () async {
    const source = 'Find the speed of a 3 kg mass with kinetic energy 24 J';
    final saved = snapshot(WrittenSolveProblem.tryParse(source)!, target: 54);
    final repo = await openHost();
    await repo.save(makeNote('inverse', 'Physics notebook', 'alice'));
    await repo.saveExperimentPin('inverse', 'alice', saved);
    expect(await repo.listFormulaPins('inverse', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(restored.id, 'bob')).single;
    final study = pin.experimentSnapshot!.solve!;
    expect(study.question, source);
    expect(study.target, 54);
    expect(study.result.solutions.single.value, 6);
    expect(study.formula.values['m'], 3);
    final search = await StudySearch(repo).run(
      'kinetic energy 24 J',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(search!.matches.single.noteId, restored.id);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Original input: $source'),
    );
  });

  testWidgets('written physics review uses given mass and energy with units', (
    t,
  ) async {
    const source = 'Find the speed of a 3 kg mass with kinetic energy 24 J';
    final saved = <ExperimentSnapshot>[];
    await t.pumpWidget(
      MaterialApp(
        home: TextVisualizationScreen(
          initialText: source,
          onSaveExperiment: (s) async => saved.add(s),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-written-solver'));
    expect(t.widget<TextField>(key('solve-target')).controller!.text, '24.0');
    expect(
      t.widget<DropdownButton<String>>(key('solve-unknown')).onChanged,
      isNull,
    );
    await reveal(t, key('solve-root-0'));
    expect(t.widget<SelectableText>(key('solve-root-0')).data, 'v ≈ 4.0 m/s');
    await tap(t, key('save-experiment-study'));
    expect(saved.single.source, source);
    expect(saved.single.solve!.formula.values['m'], 3);
    expect(t.takeException(), isNull);
  });

  test(
    'written math preserves operands, signed targets, direction, Bangla digits',
    () {
      for (final (source, roots) in [
        ('solve x² = 4', [-2.0, 2.0]),
        ('Solve 2x+3 = 7', [2.0]),
        ('solve ৪ = y²', [-2.0, 2.0]),
        ('solve z = -3', [-3.0]),
        ('solve (x-1)^2=0', [1.0]),
        ('solve 1/x = 2', [0.5]),
        ('solve x² = -1', <double>[]),
        ('solve x²-1 = 1e0', [-1.4142135623730951, 1.4142135623730951]),
      ]) {
        final q = WrittenSolveProblem.tryParse(source)!;
        expect(q.source, source);
        final result = solve(q);
        expect(result.solutions.length, roots.length, reason: source);
        for (var i = 0; i < roots.length; i++) {
          expect(
            result.solutions[i].value,
            closeTo(roots[i], 1e-10),
            reason: source,
          );
        }
        if (roots.isEmpty) expect(result.status, FormulaSolveStatus.none);
      }
      final i = WrittenSolveProblem.tryParse('solve x-x=0')!;
      expect(solve(i).status, FormulaSolveStatus.identity);
    },
  );

  test('two-sided balances preserve both expressions and solve bounded integer polynomials', () {
    for (final (source, roots, status) in [
      ('solve 2x+3=x+7', [4.0], FormulaSolveStatus.unique),
      ('solve x²=2x+3', [-1.0, 3.0], FormulaSolveStatus.multiple),
      ('solve ৩x²=৬x-৩', [1.0], FormulaSolveStatus.unique),
      ('solve x+1=x+2', <double>[], FormulaSolveStatus.none),
      ('solve 2(x+1)=2x+2', <double>[], FormulaSolveStatus.identity),
      ('solve 2x/2=x', <double>[], FormulaSolveStatus.identity),
      ('solve y²+y=y+4', [-2.0, 2.0], FormulaSolveStatus.multiple),
      ('solve x²+x=x-1', <double>[], FormulaSolveStatus.none),
      ('solve 2x=x+11', <double>[], FormulaSolveStatus.none),
    ]) {
      final q = WrittenSolveProblem.tryParse(source)!;
      expect(q.isBalance, isTrue, reason: source);
      expect(q.source, source);
      expect(q.target, 0);
      expect(q.model.output, 'difference');
      final outcome = solve(q);
      expect(outcome.status, status, reason: source);
      expect(outcome.solutions.map((r) => r.value).length, roots.length);
      for (var i = 0; i < roots.length; i++) {
        expect(outcome.solutions[i].value, closeTo(roots[i], 1e-10));
        expect(outcome.solutions[i].output, closeTo(0, 1e-10));
      }
      expect(ExperimentSnapshot.decode(snapshot(q).encode()).source, source);
    }
  });

  test('two-sided balances reject ambiguous, rounded, nonlinear or forbidden expressions', () {
    for (final source in [
      'solve x+10000000000000000+1=x+10000000000000000',
      'solve x+999999*999999+1=x+999999*999999',
      'solve x/x=x',
      'solve x/(0.1+0.2-0.3)=x',
      'solve x/0=x',
      'solve x/1000000=x',
      'solve x/999999/999999=x',
      'solve 0.0000001x=x',
      'solve 0.10000000000000000000001x=0.1x',
      'solve x^0.5=x',
      'solve 999999x+0.1=x',
      'solve x+2½=x',

      'solve 2x/(x-x+2)=x',
      'solve x^0=x',
      'solve x^3=x^3',
      'solve x^2=x^2+(x^3-x^3)',
      'solve x+y=x',
      'solve x+1=y+1',
      'solve x+1=x+2 kg',
      'solve x+1=x+2 and x>0',
      'solve 1 2x=x',
      'solve x+3=x+7=6',
      'solve (x+3=x+7',
      'solve x)+1=(x+1',
    ]) {
      expect(WrittenSolveProblem.tryParse(source), isNull, reason: source);
    }
  });

  test('fractional and decimal balances use exact normalized coefficients', () {
    for (final (source, roots, status, scale, coefficients) in [
      (
        'solve x/2=(x+1)/3',
        [2.0],
        FormulaSolveStatus.unique,
        6,
        [-2.0, 1.0, 0.0],
      ),
      (
        'solve .25x=.5x-1',
        [4.0],
        FormulaSolveStatus.unique,
        4,
        [4.0, -1.0, 0.0],
      ),
      (
        'solve ০.১x²=০.২x-০.১',
        [1.0],
        FormulaSolveStatus.unique,
        10,
        [1.0, -2.0, 1.0],
      ),
      ('solve ½x= x-2', [4.0], FormulaSolveStatus.unique, 2, [4.0, -1.0, 0.0]),
      (
        'solve .1x+.2x=.3x',
        <double>[],
        FormulaSolveStatus.identity,
        1,
        [0.0, 0.0, 0.0],
      ),
      (
        'solve .1x+.2x=.3x+.000001',
        <double>[],
        FormulaSolveStatus.none,
        1000000,
        [-1.0, 0.0, 0.0],
      ),
      (
        'solve x/(1/3)=3x',
        <double>[],
        FormulaSolveStatus.identity,
        1,
        [0.0, 0.0, 0.0],
      ),
      (
        'solve x+0.1=x',
        <double>[],
        FormulaSolveStatus.none,
        10,
        [1.0, 0.0, 0.0],
      ),
      (
        'solve x²/3+x=x+1/3',
        [-1.0, 1.0],
        FormulaSolveStatus.multiple,
        3,
        [-1.0, 0.0, 1.0],
      ),
    ]) {
      final q = WrittenSolveProblem.tryParse(source);
      expect(q, isNotNull, reason: source);
      final result = solve(q!);
      expect(result.status, status, reason: source);
      expect(result.balanceDenominator, scale, reason: source);
      expect(result.coefficients, coefficients, reason: source);
      expect(result.solutions.length, roots.length);
      for (var i = 0; i < roots.length; i++) {
        expect(result.solutions[i].value, closeTo(roots[i], 1e-10));
        expect(result.solutions[i].output, closeTo(0, 1e-10));
      }
      final restored = ExperimentSnapshot.decode(snapshot(q).encode());
      expect(restored.source, source);
      expect(restored.solve!.result.status, status);
      expect(restored.solve!.result.coefficients, coefficients);
    }
  });

  test('rational balance endpoints use exact scaled coefficients rather than rounded equality', () {
    final q = WrittenSolveProblem.tryParse('solve .1x+.2x=.3+x*0')!;
    FormulaSolveResult bounded(double lo, double hi) => FormulaSolver.solve(
      model: q.model,
      axis: q.unknown,
      values: q.values,
      target: 0,
      lower: lo,
      upper: hi,
    );
    final endpoint = bounded(1, 3);
    expect(endpoint.status, FormulaSolveStatus.unique);
    expect(endpoint.solutions.single.value, 1);
    expect(bounded(1.000000000000001, 3).status, FormulaSolveStatus.uncertain);
    final third = WrittenSolveProblem.tryParse('solve x/2=x/3+1/18')!;
    final ambiguous = FormulaSolver.solve(
      model: third.model,
      axis: third.unknown,
      values: third.values,
      target: 0,
      lower: 1 / 3,
      upper: 2,
    );
    expect(ambiguous.status, FormulaSolveStatus.uncertain);
  });

  testWidgets(
    'fractional written solver explains cleared denominators and preserves exact question',
    (t) async {
      const source = 'solve x/2=(x+1)/3';
      final saved = <ExperimentSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: source,
            onSaveExperiment: (s) async => saved.add(s),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await tap(t, key('solve-coefficient-details'));
      await reveal(t, key('solve-coefficients'));
      expect(
        find.text(
          'Exact integer coefficients after multiplying the difference by 6:',
        ),
        findsOneWidget,
      );
      expect(
        t.widget<Text>(key('solve-coefficients')).data,
        'c₀ = -2.0 · c₁ = 1.0 · c₂ = 0',
      );
      await reveal(t, key('solve-root-0'));
      expect(t.widget<SelectableText>(key('solve-root-0')).data, 'x ≈ 2.0');
      await tap(t, key('save-experiment-study'));
      expect(saved.single.source, source);
      expect(saved.single.solve!.result.balanceDenominator, 6);
      expect(t.takeException(), isNull);
    },
  );

  test('balance target is locked across capture and archive decode', () async {
    const source = 'solve x²=2x+3';
    final q = WrittenSolveProblem.tryParse(source)!;
    expect(() => snapshot(q, target: 1), throwsFormatException);
    final saved = snapshot(q);
    final raw = jsonDecode(saved.encode()) as Map<String, dynamic>;
    for (final edit in [
      {'target': '1.0'},
      {'source': 'solve x²=2x+4'},
      {'unknown': 'y'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...edit})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('balance', 'Algebra notebook', 'alice'));
    await repo.saveExperimentPin('balance', 'alice', saved);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(restored.id, 'bob')).single;
    expect(pin.experimentSnapshot!.solve!.isBalance, isTrue);
    expect(
      pin.experimentSnapshot!.solve!.result.solutions.map((r) => r.value),
      [-1, 3],
    );
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Original input: $source'),
    );
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Balance condition: left side − right side = 0 (fixed)'),
    );
    final result = await StudySearch(repo)
        .run(source, 'bob', current: () => true, kind: StudyMatchKind.visual);
    expect(result!.matches.single.noteId, restored.id);
  });

  testWidgets(
    'written balance review, bounded solving, save and reopen preserve equality',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const source = 'solve x²=2x+3';
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Algebra',
            initialText: source,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: 'balance',
                payload: s.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await reveal(t, key('written-solve-preview'));
      expect(
        t.widget<SelectableText>(key('written-solve-request')).data,
        contains('left − right = 0 (fixed)'),
      );
      await tap(t, key('open-written-solver'));
      expect(t.widget<TextField>(key('solve-target')).readOnly, isTrue);
      expect(t.widget<TextField>(key('solve-target')).controller!.text, '0.0');
      await reveal(t, key('solve-root-1'));
      expect(t.widget<SelectableText>(key('solve-root-1')).data, 'x ≈ 3.0');
      await reveal(t, key('solve-lower'));
      await t.enterText(key('solve-lower'), '0');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('solve-root-0'));
      expect(t.widget<SelectableText>(key('solve-root-0')).data, 'x ≈ 3.0');
      await tap(t, key('save-experiment-study'));
      expect(pins.single.experimentSnapshot!.solve!.target, 0);
      expect(pins.single.experimentSnapshot!.solve!.lower, 0);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Equation solving study'));
      expect(t.widget<TextField>(key('solve-target')).readOnly, isTrue);
      await tap(t, key('solve-reset-question'));
      await reveal(t, key('solve-root-1'));
      expect(t.widget<SelectableText>(key('solve-root-1')).data, 'x ≈ 3.0');
      expect(pins.single.experimentSnapshot!.solve!.lower, 0);
      expect(t.takeException(), isNull);
    },
  );

  test('physics quantities retain actual fixed inputs and SI output, no guessed defaults', () {
    for (final (source, unknown, unit, value) in [
      (
        'Find the mass of an object with weight 98.1 N at gravitational acceleration 9.81 m/s²',
        'm',
        'kg',
        10.0,
      ),
      (
        'Find the acceleration of a 3 kg mass under a net force of 12 N',
        'a',
        'm/s²',
        4.0,
      ),
      (
        'Find the speed of a 3 kg mass with kinetic energy 24 J',
        'v',
        'm/s',
        4.0,
      ),
      (
        'Find the resistance of a resistor with voltage 10 V and current 2 A',
        'R',
        'Ω',
        5.0,
      ),
    ]) {
      final q = WrittenSolveProblem.tryParse(source)!;
      expect(q.unknown, unknown);
      expect(q.variable.unit, unit);
      expect(solve(q).solutions.single.value, closeTo(value, 1e-10));
      expect(snapshot(q).source, source);
    }
  });

  test('unsupported equations and ambiguous or incomplete questions never get a default answer', () {
    for (final source in [
      'solve 4=4',
      'solve x+y=4',
      'solve x^3=8',
      'solve sin(x)=0',
      'solve x²=4 and x>0',
      'solve x² = 4 kg',
      'solve x² = 4 = 5',
      'solve x = 2\nx = 3',
      'solve x=1e-99',
      'solve x=NaN',
      'solve xy=4',
      'solve 1 2x=4',
      'solve x* = 4',
      'Find the mass of an object with weight 98.1 N',
      'Find the resistance of a resistor with voltage 10 V and current 2 mA',
      'Find the resistance of a resistor with voltage 10 V and current 200 A',
      'Find the speed of a 3 kg mass with kinetic energy -24 J',
    ]) {
      expect(WrittenSolveProblem.tryParse(source), isNull, reason: source);
    }
    expect(
      recognizedCandidates(
        'Notes\nFind the speed of a 3 kg mass with kinetic energy 24 J\nsolve x² = 4',
      ).map((c) => c.lineNumber),
      [2, 3],
    );
  });

  test('snapshot preserves original question and independently recomputes edited target; rejects mismatch', () {
    final q = WrittenSolveProblem.tryParse('solve x² = 4')!;
    final s = snapshot(q, target: 9);
    final decoded = ExperimentSnapshot.decode(s.encode());
    expect(decoded.source, q.source);
    expect(decoded.solve!.formula.source, q.formulaSource);
    expect(decoded.solve!.question, q.source);
    expect(decoded.solve!.result.solutions.map((r) => r.value), [-3, 3]);
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 'saved',
        payload: s.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Target: 9.0'));
    final raw = jsonDecode(s.encode()) as Map<String, dynamic>;
    for (final edits in [
      {'source': 'solve z² = 4'},
      {'source': 'solve x+3 = 4'},
      {'source': 'unrelated note'},
      {'unknown': 'z'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...edits})),
        throwsFormatException,
      );
    }
    final physical = WrittenSolveProblem.tryParse(
      'Find the speed of a 3 kg mass with kinetic energy 24 J',
    )!;
    final rawPhysical =
        jsonDecode(snapshot(physical).encode()) as Map<String, dynamic>;
    expect(
      () => ExperimentSnapshot.decode(
        jsonEncode({
          ...rawPhysical,
          'source': 'Find the speed of a 4 kg mass with kinetic energy 24 J',
        }),
      ),
      throwsFormatException,
    );
  });

  testWidgets(
    'written question review opens actual target, save reopen and reset do not change draft',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const source = 'solve x² = ৪';
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Solving',
            initialText: source,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: 's',
                payload: s.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await reveal(t, key('written-solve-preview'));
      expect(
        t.widget<SelectableText>(key('written-solve-request')).data,
        contains('4.0'),
      );
      await tap(t, key('open-written-solver'));
      expect(t.widget<TextField>(key('solve-target')).controller!.text, '4.0');
      expect(
        t.widget<SelectableText>(key('solve-original-question')).data,
        source,
      );
      await reveal(t, key('solve-root-1'));
      expect(t.widget<SelectableText>(key('solve-root-1')).data, 'x ≈ 2.0');
      await reveal(t, key('solve-target'));
      await t.enterText(key('solve-target'), '9');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.solve!.result.solutions.map(
          (r) => r.value,
        ),
        [-3, 3],
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Equation solving study'));
      expect(t.widget<TextField>(key('solve-target')).controller!.text, '9.0');
      await tap(t, key('solve-reset-question'));
      expect(t.widget<TextField>(key('solve-target')).controller!.text, '4.0');
      expect(pins.single.experimentSnapshot!.solve!.target, 9);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'editing unsupported written question clears review instead of plotting as a formula',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'solve x²=4'),
        ),
      );
      await t.pumpAndSettle();
      expect(key('open-written-solver'), findsOneWidget);
      await reveal(t, key('visualization-input'));
      await t.enterText(key('visualization-input'), 'solve x+y=4');
      await t.pumpAndSettle();
      expect(key('open-written-solver'), findsNothing);
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
    },
  );
}
