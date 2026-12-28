import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/science_lab_screen.dart';

void main() {
  testWidgets('compact science lab switches demos and runs animation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: ScienceLabScreen()));
    expect(find.text('Projectile motion'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('play-pause')),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('play-pause')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('play-pause')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('play-pause')));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Chemistry'),
      -240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Pendulum'));
    await tester.pump();
    expect(find.text('Simple pendulum'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Period'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2.01 s'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Chemistry'),
      -240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Chemistry'));
    await tester.pump();
    expect(find.text('Molecular geometry'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('CO₂'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('CO₂'));
    await tester.pump();
    expect(find.text('180°'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Reaction'),
      -240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Reaction'));
    await tester.tap(find.text('Reaction'));
    await tester.pump();
    expect(find.text('Conservation of atoms'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('2H₂ + O₂ → 2H₂O'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2H₂ + O₂ → 2H₂O'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'custom molar mass checks the formula before opening the worksheet',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: ScienceLabScreen.chemistry()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Molar mass'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('chemical-formula'));
      await tester.enterText(field, 'Xx2');
      await tester.tap(find.text('Calculate'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Unknown element'), findsOneWidget);
      await tester.enterText(field, 'Ca(OH)2');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calculate'));
      await tester.pumpAndSettle();
      expect(find.text('Ca(OH)2'), findsOneWidget);
      expect(find.textContaining('5 atoms per formula unit'), findsOneWidget);
    },
  );

  testWidgets(
    'dragging a molecule stops playback and changes its orientation',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: ScienceLabScreen.chemistry()),
      );
      await tester.pumpAndSettle();
      final model = find.byKey(const ValueKey('science-model'));
      await tester.ensureVisible(find.text('Play'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Pause'), findsOneWidget);
      await tester.drag(model, const Offset(85, 0));
      await tester.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      final timeline = find.byKey(const ValueKey('timeline'));
      expect(tester.widget<Slider>(timeline).value, greaterThan(.1));
      expect(find.text('Hydrogen'), findsOneWidget);
      expect(find.text('Oxygen'), findsOneWidget);
      await tester.ensureVisible(find.text('NH₃'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NH₃'));
      await tester.pumpAndSettle();
      expect(find.text('Nitrogen'), findsOneWidget);
      expect(find.text('Oxygen'), findsNothing);
    },
  );

  testWidgets('reduced-motion chemistry model remains manually explorable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: TextScaler.linear(1.2),
          ),
          child: child!,
        ),
        home: const ScienceLabScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chemistry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reaction'));
    await tester.pumpAndSettle();
    final manual = find.byKey(const ValueKey('manual-science-phase'));
    await tester.scrollUntilVisible(
      manual,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final play = tester.widget<FilledButton>(
      find.byKey(const ValueKey('play-pause')),
    );
    expect(play.onPressed, isNull);
    tester.widget<Slider>(manual).onChanged!(1);
    await tester.pumpAndSettle();
    expect(find.text('Products'), findsOneWidget);
    expect(tester.widget<Slider>(manual).value, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.widget<Slider>(manual).value, 1);
    expect(tester.takeException(), isNull);
  });
}
