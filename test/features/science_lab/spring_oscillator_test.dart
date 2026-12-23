import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test(
    'analytic mass spring solution conserves energy, reference phase values',
    () {
      final s = SpringOscillator.parse(SpringOscillator.example);
      expect(s.omega, 2);
      expect(s.period, closeTo(math.pi, 1e-12));
      expect(s.totalEnergy, 1);
      expect(s.at(0).position, .5);
      expect(s.at(0).acceleration, -2);
      expect(s.at(.25).position, closeTo(0, 1e-12));
      expect(s.at(.25).velocity, closeTo(-1, 1e-12));
      expect(s.at(.5).position, closeTo(-.5, 1e-12));
      expect(s.at(1).position, closeTo(.5, 1e-12));
      for (var i = 0; i <= 100; i++) {
        final p = s.at(i / 100);
        expect(p.kinetic + p.potential, closeTo(s.totalEnergy, 1e-12));
      }
      expect(
        SpringOscillator(mass: 2, stiffness: 8, amplitude: 0).at(.25).kinetic,
        0,
      );
      expect(() => s.at(double.nan), throwsFormatException);
      for (final invalid in [
        'Spring: m=0 kg, k=8 N/m, A=0.5 m',
        'Spring: m=2 kg, k=8 N, A=0.5 m',
        'Spring: m=2 kg, k=8 N/m, A=2 m',
        'Spring: m=2 kg, k=8 N/m, A=0.5 m with damping',
        'Spring: m=2 kg, k=8 N/m',
      ]) {
        expect(() => SpringOscillator.parse(invalid), throwsFormatException);
      }
    },
  );

  testWidgets(
    'compact recognized text opens oscillator; scrub, play, edit and reset',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: SpringOscillator.example),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Ideal spring oscillator'), findsOneWidget);
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.text('Period: 3.142 s'), findsOneWidget);
      expect(find.text('Position: 0.500 m'), findsOneWidget);
      final phase = find.byKey(const ValueKey('spring-phase'));
      await reveal(t, phase);
      t.widget<Slider>(phase).onChanged!(.25);
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('spring-velocity')));
      expect(find.text('Velocity: -1.000 m/s'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('spring-kinetic')));
      expect(find.text('Kinetic: 1.000 J'), findsOneWidget);
      final play = find.byKey(const ValueKey('spring-play'));
      await reveal(t, play);
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(play);
      await t.pumpAndSettle();
      await reveal(t, phase);
      expect(t.widget<Slider>(phase).value, greaterThan(.25));
      final mass = find.byKey(const ValueKey('spring-mass'));
      await reveal(t, mass);
      t.widget<Slider>(mass).onChanged!(8);
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('spring-period')));
      expect(find.text('Period: 6.283 s'), findsOneWidget);
      expect(find.text('Position: 0.500 m'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('visualization-input'));
      expect(
        t.widget<TextField>(field).controller!.text,
        SpringOscillator.example,
      );
      await t.enterText(field, 'Spring: m=0 kg, k=8 N/m, A=0.5 m');
      await t.pumpAndSettle();
      await reveal(t, submit);
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      expect(t.takeException(), isNull);
    },
  );
}
