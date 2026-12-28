import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

import 'math_ocr_synthetic_fixtures.dart' as fixtures;

/// A synthetic timing harness; never a device performance certification.
/// No raw handwriting or native model downloads. No flaky speed assertions.
void main() {
  test('actual local math OCR round trips preserve candidates and record timing', () async {
    final model = ModelService();
    final simple = fixtures.equation();
    final nearLimit = [
      for (final stroke in simple)
        [for (var i = 0; i < 400; i++) _interpolate(stroke, i / 399)],
    ];
    expect(
      nearLimit.fold<int>(0, (n, s) => n + s.length),
      lessThanOrEqualTo(MathSymbolOcr.maxPoints),
    );
    final scenarios = [
      (name: 'basic', strokes: simple, expanded: false),
      (name: 'expanded', strokes: simple, expanded: true),
      (name: 'ambiguous', strokes: fixtures.physicsEquation(), expanded: true),
      (name: 'near-limit', strokes: nearLimit, expanded: true),
    ];

    Future<RecognitionResult> scan(
      List<List<InkSample>> strokes,
      bool expanded,
    ) => model.recognizeMathSymbols(
      strokes,
      writingWidth: 100,
      writingHeight: 48,
      expanded: expanded,
    );

    // First service call before touching the direct classifier.
    final cold = Stopwatch()..start();
    final coldResult = await scan(simple, false);
    cold.stop();
    expect(coldResult.text, 'x=2+3');
    final elapsedClock = Stopwatch()..start();
    var lastTick = elapsedClock.elapsedMicroseconds;
    final gaps = <int>[];
    final timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final now = elapsedClock.elapsedMicroseconds;
      gaps.add(now - lastTick);
      lastTick = now;
    });
    final rows = <Map<String, Object?>>[];
    try {
      for (final scenario in scenarios) {
        final directTimes = <int>[];
        final serviceTimes = <int>[];
        final expected = const MathSymbolOcr().recognize(
          scenario.strokes,
          expanded: scenario.expanded,
        );
        for (var i = 0; i < 15; i++) {
          // Yield between requests so the loop can report timer delays.
          await Future<void>.delayed(Duration.zero);
          final direct = Stopwatch()..start();
          final result = const MathSymbolOcr().recognize(
            scenario.strokes,
            expanded: scenario.expanded,
          );
          direct.stop();
          directTimes.add(direct.elapsedMicroseconds);
          final roundTrip = Stopwatch()..start();
          final returned = await scan(scenario.strokes, scenario.expanded);
          roundTrip.stop();
          serviceTimes.add(roundTrip.elapsedMicroseconds);
          for (final actual in [result, returned]) {
            expect(actual.text, expected.text, reason: scenario.name);
            expect(
              actual.alternatives,
              expected.alternatives,
              reason: scenario.name,
            );
            expect(actual.error, expected.error, reason: scenario.name);
          }
        }
        rows.add({
          'case': scenario.name,
          'points': scenario.strokes.fold<int>(0, (n, s) => n + s.length),
          'runs': serviceTimes.length,
          'declined': expected.error != null,
          'direct_median_us': _median(directTimes),
          'direct_max_us': directTimes.reduce((a, b) => a > b ? a : b),
          'service_median_us': _median(serviceTimes),
          'service_max_us': serviceTimes.reduce((a, b) => a > b ? a : b),
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 32));
    } finally {
      timer.cancel();
    }
    debugPrint(
      'MATH_OCR_TIMING ${jsonEncode({'runtime': kIsWeb ? 'browser' : 'native test VM', 'mode': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug', 'first_service_us': cold.elapsedMicroseconds, 'timer_samples': gaps.length, 'max_timer_gap_us': gaps.isEmpty ? null : gaps.reduce((a, b) => a > b ? a : b), 'cases': rows})}',
    );
  });
}

InkSample _interpolate(List<InkSample> stroke, double progress) {
  final distance = progress * (stroke.length - 1);
  final a = distance.floor(), b = distance.ceil();
  final t = distance - a;
  return InkSample(
    stroke[a].x + (stroke[b].x - stroke[a].x) * t,
    stroke[a].y + (stroke[b].y - stroke[a].y) * t,
    (progress * 500).round(),
  );
}

int _median(List<int> values) {
  final ordered = [...values]..sort();
  return ordered[ordered.length ~/ 2];
}
