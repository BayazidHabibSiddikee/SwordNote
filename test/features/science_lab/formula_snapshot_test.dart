import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';

FormulaSnapshot capture(
  String source,
  Map<String, double> values,
  String axis,
  double min,
  double max,
) => FormulaSnapshot.capture(
  source: source,
  model: FormulaParser().parse(source).model!,
  values: values,
  axis: axis,
  domainMin: min,
  domainMax: max,
);

void main() {
  test(
    'snapshot restores exact handwritten source and experiment parameters',
    () {
      final original = capture('F = gm', {'m': 7.125, 'g': 8}, 'g', 5, 10);
      final restored = FormulaSnapshot.decode(original.encode());
      expect(restored.source, 'F = gm');
      expect(restored.model.equation, 'F = mg');
      expect(restored.values, {'m': 7.125, 'g': 8});
      expect(restored.axis, 'g');
      expect(restored.domainMin, 5);
      expect(restored.domainMax, 10);
      expect(restored.model.evaluate(restored.values), 57);
    },
  );

  test('conditional work and generic discontinuity survive saved state', () {
    final work = capture('W = 1/2 mv²', {'m': 3, 'v': 4}, 'v', 1, 10);
    final w = FormulaSnapshot.decode(work.encode());
    expect(w.model.evaluate(w.values), 24);
    expect(w.model.description, contains('initial speed is zero'));
    final graph = capture('y = 1/x', {'x': 0}, 'x', -4, 4);
    final g = FormulaSnapshot.decode(graph.encode());
    expect(g.model.evaluate(g.values), isNull);
    expect(
      g.model
          .plot(
            g.axis,
            g.values,
            domainMin: g.domainMin,
            domainMax: g.domainMax,
          )!
          .hasGaps,
      isTrue,
    );
  });

  test('a corrected zero-product source persists and legacy false work presets fail closed', () {
    const source = 'W = 0 × .5 × m × v²';
    final saved = capture(source, {'m': 2, 'v': 3}, 'v', 0, 10);
    final restored = FormulaSnapshot.decode(saved.encode());
    expect(restored.source, source);
    expect(restored.model.scene, FormulaScene.generic);
    expect(restored.model.evaluate(restored.values), 0);
    final legacy = jsonDecode(
      capture('W=0.5*m*v^2', {'m': 2, 'v': 3}, 'v', 0, 10).encode(),
    ) as Map<String, dynamic>;
    legacy['source'] = source;
    // Don't reopen an older corrupt interpretation as 9 J or silently rewrite it.
    final payload = jsonEncode(legacy);
    expect(() => FormulaSnapshot.decode(payload), throwsFormatException);
    expect(
      SavedFormulaPin(
        id: 'legacy',
        payload: payload,
        createdAt: DateTime(2026),
      ).snapshot,
      isNull,
    );
  });

  test('unsupported or malformed data cannot reopen as a different model', () {
    final valid = jsonDecode(
      capture('F=mg', {'m': 4, 'g': 9.81}, 'm', 1, 10).encode(),
    ) as Map<String, dynamic>;
    for (final change in <Map<String, Object?>>[
      {'version': 2},
      {'kind': 'script'},
      {'source': 'F=ma'},
      {'equation': 'F = ma'},
      {
        'values': {'m': -3, 'g': 9.81},
      },
      {
        'values': {'m': '4', 'g': 9.81},
      },
      {
        'values': {'m': 4, 'g': 9.81, 'a': 1},
      },
      {'axis': 'missing'},
      {'domainMin': 10, 'domainMax': 1},
      {'domainMin': -10},
      {'source': 'a' * 513},
    ]) {
      final payload = jsonEncode({...valid, ...change});
      expect(() => FormulaSnapshot.decode(payload), throwsFormatException);
      expect(
        SavedFormulaPin(
          id: 'x',
          payload: payload,
          createdAt: DateTime(2026),
        ).snapshot,
        isNull,
      );
    }
    expect(() => FormulaSnapshot.decode('not-json'), throwsFormatException);
  });
}
