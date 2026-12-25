import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:swordnote/features/science_lab/balance_derivation.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';

import 'chemical_composition_screen_test.dart' show reveal;
import 'written_solve_problem_test.dart' show snapshot;

BalanceDerivation derive(
  String source, {
  double lower = -10,
  double upper = 10,
}) {
  final q = WrittenSolveProblem.tryParse(source)!;
  final r = FormulaSolver.solve(
    model: q.model,
    axis: q.unknown,
    values: q.values,
    target: q.target,
    lower: lower,
    upper: upper,
  );
  return BalanceDerivation.tryBuild(
    problem: q,
    result: r,
    lower: lower,
    upper: upper,
  )!;
}

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test(
    'fractional balance explains each exact equality and denominator clearing',
    () {
      final d = derive('solve x/2=(x+1)/3');
      expect(d.steps.map((s) => s.expression), [
        'x/2 = (x+1)/3',
        '(1/2)x = (1/3)x + 1/3',
        '((1/2)x) − ((1/3)x + 1/3) = 0',
        '(1/6)x − 1/3 = 0',
        'x − 2 = 0',
        'x = 2',
        'x = 2',
        '[-10.0, 10.0]',
      ]);
      expect(d.steps[4].explanation, contains('6'));
      expect(d.exactRoots, ['2']);
      expect(d.steps.last.explanation, contains('x ≈ 2.0'));
      expect(derive('solve 3y=y+1').exactRoots, ['1/2']);
      expect(derive('solve .25z=.5z-1').exactRoots, ['4']);
      expect(derive('solve x=x+1.25').steps[3].expression, '−5/4 = 0');
    },
  );

  test('quadratic discriminant is exact, including rational roots, tangency and radicals', () {
    final d = derive('solve x²=2x+3');
    expect(d.exactRoots, ['−1', '3']);
    expect(
      d.steps
          .singleWhere((s) => s.title == 'Calculate the discriminant')
          .expression,
      'Δ = (−2)² − 4(1)(−3) = 16',
    );
    expect(derive('solve -x²=-2x-3').exactRoots, ['−1', '3']);
    expect(derive('solve .1x²=.2x-.1').exactRoots, ['1']);
    expect(derive('solve 9x²-6x+x=x-1').exactRoots, ['1/3']);
    final irrational = derive('solve x²+x=x+2');
    expect(irrational.exactRoots, ['(0 − √8)/2', '(0 + √8)/2']);
    expect(
      irrational.steps.any(
        (s) => s.explanation.contains('Keep the radical exact'),
      ),
      isTrue,
    );
    final neg = derive('solve -x²+x=x-2');
    expect(neg.exactRoots, irrational.exactRoots);
    expect(derive('solve x²+x=x-1').exactRoots, isEmpty);
  });

  test(
    'identity and contradiction distinguish exact algebra from rounded samples',
    () {
      final id = derive('solve .1x+.2x=.3x');
      expect(
        id.steps.any((s) => s.title == 'Identity' && s.expression == '0 = 0'),
        isTrue,
      );
      expect(id.exactRoots, isEmpty);
      expect(id.steps.last.explanation, contains('no isolated root'));
      final contradiction = derive('solve .1x+.2x=.3x+.000001');
      expect(
        contradiction.steps.any(
          (s) => s.title == 'Contradiction' && s.expression == '−1 = 0',
        ),
        isTrue,
      );
      expect(
        contradiction.steps.last.explanation,
        contains('no admissible root'),
      );
    },
  );

  test('global exact roots never turn into bounded verified roots or stale explanations', () {
    final a = derive('solve x²=2x+3', lower: 0, upper: 4);
    expect(a.exactRoots, ['−1', '3']);
    expect(a.steps.last.explanation, contains('x ≈ 3.0'));
    expect(a.steps.last.explanation, isNot(contains('x ≈ -1.0')));
    final b = derive('solve 2x+3=x+7', lower: 5, upper: 6);
    expect(b.exactRoots, ['4']);
    expect(b.steps.last.explanation, contains('no admissible root'));
    final uncertain = derive('solve 3x=2x+1/3', lower: 1 / 3, upper: 2);
    expect(uncertain.exactRoots, ['1/3']);
    expect(
      uncertain.steps.last.explanation,
      contains('could not reliably resolve'),
    );
    final q = WrittenSolveProblem.tryParse('solve 2x+3=x+7')!;
    expect(
      BalanceDerivation.tryBuild(
        problem: q,
        result: FormulaSolveResult(FormulaSolveStatus.invalid, 'invalid'),
        lower: -10,
        upper: 10,
      ),
      isNull,
    );
    expect(
      BalanceDerivation.tryBuild(
        problem: q,
        result: FormulaSolveResult(
          FormulaSolveStatus.unique,
          'mismatch',
          coefficients: [1, 2, 3],
          balanceDenominator: 1,
        ),
        lower: -10,
        upper: 10,
      ),
      isNull,
    );
    final one = WrittenSolveProblem.tryParse('solve x²=4')!;
    final result = FormulaSolver.solve(
      model: one.model,
      axis: one.unknown,
      values: one.values,
      target: one.target,
      lower: -10,
      upper: 10,
    );
    expect(
      BalanceDerivation.tryBuild(
        problem: one,
        result: result,
        lower: -10,
        upper: 10,
      ),
      isNull,
    );
  });

  test('saved report recomputes worked algebra from original question', () {
    final q = WrittenSolveProblem.tryParse('solve x/2=(x+1)/3')!;
    final data = ExperimentSnapshot.decode(snapshot(q).encode());
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 's',
        payload: data.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Original input: solve x/2=(x+1)/3'));
    expect(report.evidence, contains('Clear constant denominators: x − 2 = 0'));
    expect(
      report.evidence,
      contains('Divide by the linear coefficient: x = 2'),
    );
    expect(
      report.evidence,
      contains('Verified numerically in this interval: x ≈ 2.0'),
    );
  });

  testWidgets(
    'actual compact notebook expands steps, updates interval, saves and reopens without applying',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const source = 'solve x/2=(x+1)/3';
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: VisualStudyLibraryScreen(
            noteTitle: 'Algebra',
            initialText: source,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: 'b',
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
      await tap(t, key('open-written-solver'));
      final tile = key('solve-algebra-steps');
      await reveal(t, tile);
      expect(key('solve-algebra-expression-4'), findsNothing);
      await tap(t, tile);
      await reveal(t, key('solve-algebra-expression-4'));
      expect(
        t.widget<SelectableText>(key('solve-algebra-expression-4')).data,
        'x − 2 = 0',
      );
      await reveal(t, key('solve-algebra-expression-7'));
      expect(
        t.widget<SelectableText>(key('solve-algebra-expression-7')).data,
        '[-10.0, 10.0]',
      );
      await reveal(t, key('solve-lower'));
      await t.enterText(key('solve-lower'), '3');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, tile);
      if (key('solve-algebra-expression-4').evaluate().isEmpty)
        await tap(t, tile);
      await reveal(t, key('solve-algebra-expression-7'));
      expect(
        t.widget<SelectableText>(key('solve-algebra-expression-7')).data,
        '[3.0, 10.0]',
      );
      expect(
        find.text(
          'The bounded numerical solver found no admissible root in this interval.',
        ),
        findsOneWidget,
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.experimentSnapshot!.source, source);
      expect(
        pins.single.experimentSnapshot!.solve!.result.status,
        FormulaSolveStatus.none,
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
      await reveal(t, tile);
      if (key('solve-algebra-expression-4').evaluate().isEmpty)
        await tap(t, tile);
      await reveal(t, key('solve-algebra-expression-7'));
      expect(
        t.widget<SelectableText>(key('solve-algebra-expression-7')).data,
        '[3.0, 10.0]',
      );
      expect(
        StudyReport.fromPin(pins.single)!.evidence,
        contains('No admissible root in the selected bounded interval'),
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'unsupported one-sided derivation not offered and invalid interval clears steps',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'solve x²=4'),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      expect(key('solve-algebra-steps'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      await reveal(t, key('visualization-input'));
      await t.enterText(key('visualization-input'), 'solve 2x+3=x+7');
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await reveal(t, key('solve-lower'));
      await t.enterText(key('solve-lower'), '11');
      await t.pumpAndSettle();
      expect(key('solve-algebra-steps'), findsNothing);
    },
  );
}
