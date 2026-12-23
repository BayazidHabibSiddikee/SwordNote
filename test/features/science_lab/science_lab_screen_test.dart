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
}
