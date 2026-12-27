import 'dart:convert';

import 'package:swordnote/services/model/math_symbol_ocr.dart';
import '../test/services/model/math_ocr_synthetic_fixtures.dart' as fixtures;

/// Pure Dart classifier check that can also be compiled to JS and run in Node.
/// This is not the Flutter service, browser frame pipeline, or device latency.
void main() {
  final cases = [
    (name: 'basic', ink: fixtures.equation(), expanded: false),
    (name: 'expanded', ink: fixtures.equation(), expanded: true),
    (name: 'ambiguous', ink: fixtures.physicsEquation(), expanded: true),
  ];
  final results = <Map<String, Object?>>[];
  for (final fixture in cases) {
    final timings = <int>[];
    final initial = Stopwatch()..start();
    final expected = const MathSymbolOcr().recognize(
      fixture.ink,
      expanded: fixture.expanded,
    );
    initial.stop();
    final signature = jsonEncode([
      expected.text,
      expected.alternatives,
      expected.error,
    ]);
    for (var i = 0; i < 25; i++) {
      final watch = Stopwatch()..start();
      final result = const MathSymbolOcr().recognize(
        fixture.ink,
        expanded: fixture.expanded,
      );
      watch.stop();
      if (jsonEncode([result.text, result.alternatives, result.error]) !=
          signature) {
        throw StateError('Non-repeatable candidate output: ${fixture.name}');
      }
      timings.add(watch.elapsedMicroseconds);
    }
    timings.sort();
    results.add({
      'case': fixture.name,
      'candidate': expected.text,
      'alternatives': expected.alternatives,
      'declined': expected.error != null,
      'first_us': initial.elapsedMicroseconds,
      'warm_runs': timings.length,
      'warm_median_us': timings[timings.length ~/ 2],
      'warm_max_us': timings.last,
    });
  }
  if (results.first['candidate'] != 'x=2+3' ||
      !(results[1]['alternatives']! as List).contains('x=2+3') &&
          results[1]['candidate'] != 'x=2+3' ||
      results.last['declined'] != true) {
    throw StateError('Synthetic fixture correctness failed');
  }
  print(jsonEncode(results));
}
