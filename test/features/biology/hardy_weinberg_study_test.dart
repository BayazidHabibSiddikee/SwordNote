import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/hardy_weinberg_study.dart';
import 'package:swordnote/features/biology/hardy_weinberg_study_screen.dart';

void main() {
  test('computes the three Hardy–Weinberg genotype proportions', () {
    final study = HardyWeinbergStudy(p: .70);

    expect(study.q, closeTo(.30, 1e-12));
    expect(study.aa, closeTo(.49, 1e-12));
    expect(study.heterozygous, closeTo(.42, 1e-12));
    expect(study.smallAlleleHomozygous, closeTo(.09, 1e-12));
    expect(
      study.aa + study.heterozygous + study.smallAlleleHomozygous,
      closeTo(1, 1e-12),
    );
  });

  test('parses explicit allele frequency and rejects values outside 0–1', () {
    expect(HardyWeinbergStudy.parse(HardyWeinbergStudy.example).p, .70);
    expect(
      () => HardyWeinbergStudy.parse('Hardy-Weinberg: p=1.2'),
      throwsFormatException,
    );
    expect(
      () => HardyWeinbergStudy.parse('Hardy-Weinberg: q=0.30'),
      throwsFormatException,
    );
  });

  testWidgets('shows genotype proportions and the model assumptions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HardyWeinbergStudyScreen(
          initial: HardyWeinbergStudy(p: .70),
        ),
      ),
    );

    expect(find.text('AA (p²): 49.0%'), findsOneWidget);
    expect(find.text('Aa (2pq): 42.0%'), findsOneWidget);
    expect(find.text('aa (q²): 9.0%'), findsOneWidget);
    expect(find.text('Total: 100.0%'), findsOneWidget);
    expect(find.byKey(const ValueKey('hardy-weinberg-p')), findsOneWidget);
    expect(find.textContaining('random mating'), findsOneWidget);
  });
}
