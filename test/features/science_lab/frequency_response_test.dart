import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/exact_control_coefficient.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';
import 'package:swordnote/features/science_lab/routh_stability_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

FrequencyResponseStudy parse(String request) =>
    FrequencyResponseStudy.parse(request);
void main() {
  test('Routh decimal precision is exact, fractions equivalent and legacy snapshot preserved', () {
    final below = RouthStabilityStudy.parse(
      'Routh: [1,2,3,5.9999999999999999]',
    );
    final above = RouthStabilityStudy.parse(
      'Routh: [1,2,3,6.0000000000000001e0]',
    );
    final boundary = RouthStabilityStudy.parse('Routh: [1,2,3,6]');
    expect(below.analysis.left, 3);
    expect(above.analysis.right, 2);
    expect(boundary.analysis.axis, 2);
    expect(
      below.request,
      RouthStabilityStudy.parse(
        'Routh: [1,2,3,59999999999999999/10000000000000000]',
      ).request,
    );
    expect(
      above.request,
      RouthStabilityStudy.parse(
        'Routh: [1,2,3,60000000000000001/10000000000000000]',
      ).request,
    );
    final old = ExperimentSnapshot.routhStability(
      source: 'Routh: [1,2,3,5.9999999999999999]',
      study: boundary,
    );
    expect(
      ExperimentSnapshot.decode(old.encode()).routhStability!.analysis.axis,
      2,
    );
    expect(parseExactControlCoefficient('1e-9').toString(), '1/1000000000');
    expect(
      () => parseExactControlCoefficient('0.999999999999999999e-9'),
      throwsFormatException,
    );
    expect(() => parseExactControlCoefficient('1e2000'), throwsFormatException);
    expect(
      () => parseExactControlCoefficient('1e-9223372036854775808'),
      throwsFormatException,
    );
  });
  test('RC complex exact response, dB and radians per second', () {
    final s = parse(FrequencyResponseStudy.rcExample), r = s.at(s.probe)!;
    expect(r.real.toString(), '1/2');
    expect(r.imaginary.toString(), '-1/2');
    expect(r.magnitude, closeTo(math.sqrt(.5), 1e-12));
    expect(r.decibels, closeTo(-3.01029995664, 1e-10));
    expect(r.phaseDegrees, closeTo(-45, 1e-10));
    expect(s.samples.length, 121);
    expect(s.samples.every((p) => !p.breakBefore), isTrue);
  });
  test('integrator, all-pass, exact cancellation and zero response', () {
    final i = parse(FrequencyResponseStudy.integratorExample);
    expect(i.at(i.probe)!.phaseDegrees, closeTo(-90, 1e-10));
    expect(i.at(parseExactControlCoefficient('0')), isNull);
    final a = parse(FrequencyResponseStudy.allPassExample);
    expect(a.at(a.probe)!.imaginary.toString(), '-1');
    expect(a.samples.every((p) => p.response!.decibels.abs() < 1e-10), isTrue);
    final c = parse(FrequencyResponseStudy.cancelExample);
    expect(c.canceled, isTrue);
    expect(c.originalDefinedAt(c.probe), isFalse);
    expect(c.at(c.probe)!.real.toString(), '1');
    expect(c.samples.every((p) => !p.breakBefore), isTrue);
    final z = parse('Bode: [0] / [1,0,1]; min=0.01; max=100; probe=1');
    expect(z.at(z.probe)!.isZero, isTrue);
    expect(z.at(z.probe)!.decibels, double.negativeInfinity);
    expect(z.at(z.probe)!.phaseDegrees, isNull);
  });
  test('exact Sturm intervals break unsampled irrational poles and repeated notches', () {
    final p = parse(FrequencyResponseStudy.poleExample);
    final gap = p.samples.indexWhere((v) => v.breakBefore);
    expect(gap, greaterThan(0));
    expect(p.samples[gap - 1].omega, lessThan(math.sqrt(2)));
    expect(p.samples[gap].omega, greaterThan(math.sqrt(2)));
    final n = parse('Bode: [1,0,4,0,4]/[1,4,6,4,1]; min=0.1; max=10; probe=1');
    final notch = n.samples.indexWhere((v) => v.breakBefore);
    expect(notch, greaterThan(0));
    expect(n.samples[notch - 1].omega, lessThan(math.sqrt(2)));
    expect(n.samples[notch].omega, greaterThan(math.sqrt(2)));
    final noGap = parse('Bode: [1]/[1,0,-2]; min=0.1; max=10; probe=1');
    expect(noGap.samples.every((p) => !p.breakBefore), isTrue);
    final exact = parse('Bode: [1]/[1,0,1]; min=0.01; max=100; probe=1');
    expect(exact.at(exact.probe), isNull);
  });
  test(
    'eighth order multiple imaginary-axis frequencies and proper behavior',
    () {
      final s = parse(
        'Bode: [1]/[1,0,10,0,37,0,60,0,36]; min=0.1; max=10; probe=1',
      );
      expect(s.at(s.probe)!.real.toString(), '1/4');
      final gaps = s.samples.where((p) => p.breakBefore).toList();
      expect(gaps.length, 2);
      expect(gaps.first.omega, greaterThan(math.sqrt(2)));
      expect(gaps.last.omega, greaterThan(math.sqrt(3)));
    },
  );
  test('bounded input grammar and exact coefficients', () {
    final precise = parse(
      'Bode: [1] / [1,6.0000000000000001]; min=.01; max=100; probe=0',
    );
    expect(
      precise.at(precise.probe)!.real.toString(),
      '10000000000000000/60000000000000001',
    );
    for (final s in [
      'Bode: [1]/[0,1]; min=1; max=10; probe=1',
      'Bode: [1,1]/[1]; min=1; max=10; probe=1',
      'Bode: [1]/[1,1]; min=0; max=10; probe=1',
      'Bode: [1]/[1,1]; min=10; max=1; probe=1',
      'Bode: [1]/[1,1]; min=1; max=10; probe=-1',
    ]) {
      expect(() => parse(s), throwsFormatException, reason: s);
    }
    expect(
      recognizedCandidates('Lesson\n${FrequencyResponseStudy.rcExample}')
          .single
          .text,
      FrequencyResponseStudy.rcExample,
    );
  });
  test('owner-scoped archive and exact snapshot reconstruction', () async {
    final s = parse(FrequencyResponseStudy.cancelExample);
    final snap = ExperimentSnapshot.frequencyResponse(
      source: s.request,
      study: s,
    );
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    expect(
      () => ExperimentSnapshot.decode(jsonEncode({...raw, 'db': 3})),
      throwsFormatException,
    );
    final repo = await openHost();
    await repo.save(makeNote('bode', 'Bode', 'alice'));
    await repo.saveExperimentPin('bode', 'alice', snap);
    expect(await repo.listFormulaPins('bode', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final decoded = SavedStudyEntry.fromPin(pin).experiment!.frequencyResponse!;
    expect(decoded.request, s.request);
    expect(decoded.originalDefinedAt(decoded.probe), isFalse);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('original defined: false'),
    );
    expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
  });
  testWidgets('actual notebook Bode route, plots, edit and saved reopen', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final pins = <SavedFormulaPin>[];
    await t.pumpWidget(
      MaterialApp(
        home: VisualStudyLibraryScreen(
          noteTitle: 'Frequency',
          initialText: FrequencyResponseStudy.rcExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 'b${pins.length}',
              payload: p.encode(),
              createdAt: DateTime.utc(2026),
            ),
          ),
          remove: (_) async => throw StateError('unexpected delete'),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('New visualization'));
    await tap(t, key('visualize-submit'));
    expect(find.byType(FrequencyResponseScreen), findsOneWidget);
    await reveal(t, key('bode-probe'));
    expect(
      t.widget<SelectableText>(key('bode-probe')).data,
      contains('real = 1/2; imaginary = -1/2'),
    );
    await reveal(t, key('bode-gain-chart'));
    await reveal(t, key('bode-phase-chart'));
    await enter(t, key('bode-input'), FrequencyResponseStudy.cancelExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('bode-calculate'));
    await reveal(t, key('bode-original'));
    expect(
      t.widget<SelectableText>(key('bode-original')).data,
      contains('undefined'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.experimentSnapshot!.frequencyResponse!.canceled, isTrue);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Bode frequency response').last);
    await reveal(t, key('bode-probe'));
    expect(
      t.widget<SelectableText>(key('bode-probe')).data,
      contains('real = 1; imaginary = 0'),
    );
    expect(t.takeException(), isNull);
  });
}
