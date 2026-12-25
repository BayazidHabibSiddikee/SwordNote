import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/geometry_study.dart';
import 'package:swordnote/features/science_lab/geometry_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('real Euclidean geometry calculations and angle categories', () {
    final r = GeometryStudy.parse(GeometryStudy.rectangleExample);
    expect(r.area, 28);
    expect(r.perimeter, 22);
    final t = GeometryStudy.parse(GeometryStudy.triangleExample);
    expect(t.hypotenuse, 10);
    expect(t.area, 24);
    expect(t.perimeter, 24);
    final c = GeometryStudy.parse(GeometryStudy.circleExample);
    expect(c.area, closeTo(16 * math.pi, 1e-12));
    expect(c.perimeter, closeTo(8 * math.pi, 1e-12));
    for (final x in {
      0: 'Zero',
      45: 'Acute',
      90: 'Right',
      120: 'Obtuse',
      180: 'Straight',
      300: 'Reflex',
      360: 'Full turn',
    }.entries) {
      expect(
        GeometryStudy.parse('Geometry: angle ${x.key} degrees').angleType,
        x.value,
      );
    }
  });
  test('malformed, out-of-range and ambiguous inputs rejected', () {
    expect(GeometryStudy.looksLikeRequest('molecular geometry of NH3'), false);
    for (final input in [
      'Geometry: rectangle 0 cm by 4 cm',
      'Geometry: circle radius 1001 cm',
      'Geometry: angle 361 degrees',
      'Geometry: rectangle 7 by 4',
      'Geometry: triangle 6 cm by 8 cm',
      'Geometry: angle -10 degrees',
    ]) {
      expect(
        () => GeometryStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
    }
  });
  test(
    'snapshot keeps exact edited values, rejects unknown and invalid data',
    () {
      final p = ExperimentSnapshot.geometry(
        source: GeometryStudy.rectangleExample,
        study: GeometryStudy.parse(GeometryStudy.angleExample),
      );
      expect(
        ExperimentSnapshot.decode(p.encode()).geometry!.angleType,
        'Obtuse',
      );
      for (final change in [
        {'a': '361.0'},
        {'a': 120},
        {'b': '5.0'},
        {'shape': 'triangle'},
        {'area': 22},
      ]) {
        final m = jsonDecode(p.encode()) as Map<String, dynamic>;
        m.addAll(change);
        expect(
          () => ExperimentSnapshot.decode(jsonEncode(m)),
          throwsFormatException,
          reason: change.toString(),
        );
      }
    },
  );
  testWidgets(
    'rectangle actual composer edits, saves and rejects invalid measurement',
    (t) async {
      final captured = <ExperimentSnapshot>[];
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: GeometryStudy.rectangleExample,
            onSaveExperiment: (s) async {
              captured.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(GeometryStudyScreen), findsOneWidget);
      expect(find.text('Area ≈ 28 cm²'), findsOneWidget);
      final field = find.byKey(const ValueKey('geometry-a'));
      await reveal(t, field);
      await t.enterText(field, '6');
      await t.pumpAndSettle();
      expect(find.text('Area ≈ 24 cm²'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await t.tap(save);
      await t.pumpAndSettle();
      expect(captured.single.geometry!.a, 6);
      await t.enterText(field, '0');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(find.byKey(const ValueKey('geometry-area')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('angle heading never rounds across a category boundary', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: GeometryStudyScreen(
          initial: GeometryStudy.parse('Geometry: angle 90 degrees'),
        ),
      ),
    );
    await t.pumpAndSettle();
    final field = find.byKey(const ValueKey('geometry-a'));
    final result = find.byKey(const ValueKey('geometry-angle-result'));
    for (final e in {
      '89.999999': 'Acute',
      '90': 'Right',
      '90.000001': 'Obtuse',
      '179.999999': 'Obtuse',
      '359.999999': 'Reflex',
      '360': 'Full turn',
    }.entries) {
      await reveal(t, field);
      await t.enterText(field, e.key);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(t.widget<Text>(result).data, '${e.key}° · ${e.value}');
    }
  });
}
