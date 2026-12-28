import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/scan_formula_draft.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';

import '../science_lab/written_solve_problem_test.dart' show solve;

void main() {
  test('ten actual oracle-selected printed formula outputs preserve exact solving semantics', () {
    final cases = <(String, List<double>)>[
      (r'$$\mathrm{x}^{2}=4$$', [-2, 2]),
      (r'$$\text{x}^{2}=4$$', [-2, 2]),
      (r'$$0.25x=0.5x-1$$', [4]),
      (r'$$0.25\text{x}=0.5\text{x}-1$$', [4]),
      (r'$$3x-8=-2$$', [2]),
      (r'$$3x-8=-2$$', [2]),
      (r'$$x/2=(x+1)/3$$', [2]),
      (r'$$x/2=(x+1)/3$$', [2]),
      (r'$$\frac{x+1}{3}=5$$', [14]),
      (r'$$\frac{x+1}{3}=5$$', [14]),
    ];
    for (final (raw, roots) in cases) {
      final candidate = ScanFormulaDraft.tryFromOcr(raw);
      expect(candidate, isNotNull, reason: raw);
      expect(candidate!.raw, raw);
      final checked = WrittenSolveProblem.tryParse(candidate.reviewText);
      final result = solve(checked!);
      if (roots.singleOrNull == 14) {
        // The existing checked solver is bounded to [-10, 10]. Do not
        // invent an in-range answer to an out-of-range mathematical root.
        expect(result.status, FormulaSolveStatus.none, reason: raw);
        expect(result.message, contains('bounded interval'));
        final form = checked.model.rationalQuadratic(
          checked.unknown,
          checked.values,
        )!;
        double poly(List<double> c, double x) => c[0] + c[1] * x + c[2] * x * x;
        expect(
          poly(form.numerator, 14),
          closeTo(checked.target * poly(form.denominator, 14), 1e-9),
        );
        expect(
          (poly(form.numerator, 14 / 3) -
                  checked.target * poly(form.denominator, 14 / 3))
              .abs(),
          greaterThan(.1),
        );
        continue;
      }
      final values = result.solutions.map((r) => r.value).toList()..sort();
      expect(values.length, roots.length);
      for (int i = 0; i < roots.length; i++) {
        expect(values[i], closeTo(roots[i], 1e-9), reason: raw);
      }
    }
    final f = ScanFormulaDraft.tryFromOcr(r'\frac{x+1}{3}=5')!;
    expect(f.reviewText, 'solve ((x+1)/3)=5');
    final within = ScanFormulaDraft.tryFromOcr(r'\frac{x+1}{3}=3')!;
    expect(
      solve(WrittenSolveProblem.tryParse(within.reviewText)!)
          .solutions
          .single
          .value,
      closeTo(8, 1e-9),
    );
    final flattened = WrittenSolveProblem.tryParse('solve x+1/3=5')!;
    expect(solve(flattened).solutions.single.value, closeTo(14 / 3, 1e-9));
  });

  test(
    'actual specialist diagnostic rejects all six out-of-domain prose crops',
    () {
      final rows = (jsonDecode(
        File('docs/recognition/scan-formula-specialist-evaluation.json')
            .readAsStringSync(),
      ) as List);
      final negative = rows
          .where(
            (r) =>
                (r['id'] as String).startsWith('linear') ||
                (r['id'] as String).startsWith('bangla'),
          )
          .toList();
      expect(negative, hasLength(6));
      for (final row in negative) {
        expect(
          ScanFormulaDraft.tryFromOcr(row['text'] as String),
          isNull,
          reason: row['id'] as String,
        );
      }
    },
  );

  test('independent archival formula OCR drafts preserve fractional coefficients and original unknowns', () {
    final report = jsonDecode(
      File('docs/recognition/independent-printed-scan-evaluation.json')
          .readAsStringSync(),
    ) as Map;
    final rows = report['results'] as List;
    final targets = <String, (String, double)>{
      'x_stacked': ('x', 48 / 17),
      'b_linear': ('b', 7),
      'c_linear': ('c', 4),
    };
    for (final row in rows) {
      final raw = row['specialist']['text'] as String;
      final draft = ScanFormulaDraft.tryFromOcr(raw);
      final expected = targets[row['id']];
      if (expected == null) {
        expect(draft, isNull, reason: row['id'] as String);
        continue;
      }
      expect(draft, isNotNull, reason: raw);
      expect(draft!.raw, raw);
      final problem = WrittenSolveProblem.tryParse(draft.reviewText)!;
      expect(problem.unknown, expected.$1);
      final result = solve(problem);
      expect(result.status, FormulaSolveStatus.unique);
      expect(result.solutions.single.value, closeTo(expected.$2, 1e-9));
    }
    final coefficient = ScanFormulaDraft.tryFromOcr(r'\frac{1}{3}x=2')!;
    expect(coefficient.reviewText, 'solve ((1)/3)*x=2');
    expect(
      solve(WrittenSolveProblem.tryParse(coefficient.reviewText)!)
          .solutions
          .single
          .value,
      closeTo(6, 1e-9),
    );
  });

  test('decline unknown commands, extra equations, scope ambiguity and unsupported domains', () {
    for (final invalid in [
      r'\sqrt{x}=4',
      r'\frac{x+1}{3}=5; x=8',
      r'\text{force}=9',
      r'\frac{x+1}{0}=5',
      r'\frac{x+1}{3',
      r'\frac{x+1}{y}=5',
      r'x^{3}=4',
      r'x^{2+1}=4',
      r'x=1 2',
      r'x2=4',
      r'2\frac{1}{3}=x',
      r'\frac{1}{3}2=x',
      r'\frac{1}{3}xy=2',
      r'1\,2x=4',
      r'1\,b2=4',
      r'\frac{1}{3}\frac{2}{3}=x',
      r'x x=4',
      r'x+y=4',
      r'x=4=5',
      r'$$x=4$$ $$x=5$$',
      'x—1=2',
      'x=4\nx=5',
      r'\mathrm{Xx}=4',
      r'\unknown x=4',
      '1=1',
      'x=□',
    ]) {
      expect(ScanFormulaDraft.tryFromOcr(invalid), isNull, reason: invalid);
    }
  });
}
