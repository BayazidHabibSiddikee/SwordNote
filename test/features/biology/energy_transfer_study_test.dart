import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/energy_transfer_study.dart';
import 'package:swordnote/features/biology/energy_transfer_study_screen.dart';

void main() {
  test('calculates passed-on and not-passed-on energy', () {
    final study = EnergyTransferStudy(energyKj: 8000, transferPercent: 10);

    expect(study.passedOnKj, 800);
    expect(study.notPassedOnKj, 7200);
  });

  test('parses only the explicit classroom model and checks its bounds', () {
    final study = EnergyTransferStudy.parse(EnergyTransferStudy.example);

    expect(study.energyKj, 8000);
    expect(study.transferPercent, 10);
    expect(
      () => EnergyTransferStudy.parse(
        'Food chain energy: 8000 kJ, transfer 120%',
      ),
      throwsFormatException,
    );
    expect(
      () => EnergyTransferStudy.parse('Food chain energy: 8000'),
      throwsFormatException,
    );
  });

  testWidgets('shows adjustable estimate and its assumptions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EnergyTransferStudyScreen(
          initial: EnergyTransferStudy(energyKj: 1200, transferPercent: 25),
        ),
      ),
    );

    expect(find.text('300 kJ estimated for the next level'), findsOneWidget);
    expect(find.textContaining('not counted as transfer'), findsOneWidget);
    expect(find.textContaining('rough classroom approximation'), findsOneWidget);
    expect(find.byKey(const ValueKey('energy-transfer-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('energy-transfer-percent')), findsOneWidget);
  });
}
