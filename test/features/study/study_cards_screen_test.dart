import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/study/presentation/study_cards_screen.dart';

void main() {
  testWidgets('Manual cards validate, edit, save and remove locally', (
    tester,
  ) async {
    final writes = <List<CanvasFlashcard>>[];
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: StudyCardsScreen(
          noteTitle: 'Physics',
          cards: const [],
          onSave: (cards) async {
            writes.add(cards);
            return true;
          },
        ),
      ),
    );
    await tester.tap(find.text('New study card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(find.text('Write a question.'), findsOneWidget);
    expect(writes, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('study-card-question')),
      'What is weight?',
    );
    await tester.enterText(
      find.byKey(const ValueKey('study-card-answer')),
      'Gravitational force, F = mg',
    );
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(writes.single.single.back, 'Gravitational force, F = mg');
    expect(find.text('What is weight?'), findsOneWidget);
    await tester.tap(find.text('What is weight?'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('study-card-answer')),
      'Force due to gravity',
    );
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(writes.last.single.back, 'Force due to gravity');
    await tester.tap(find.byTooltip('Remove study card 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(writes.last, hasLength(1));
    await tester.tap(find.byTooltip('Remove study card 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(writes.last, isEmpty);
    expect(find.textContaining('No study cards yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Recall hides answers, retries missed cards and labels session results',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: StudyReviewScreen(
            cards: [
              CanvasFlashcard(front: 'Weight?', back: 'F = mg'),
              CanvasFlashcard(front: 'Kinetic energy?', back: 'K = ½mv²'),
            ],
          ),
        ),
      );
      expect(find.text('Weight?'), findsOneWidget);
      expect(find.text('F = mg'), findsNothing);
      expect(find.text('I recalled it'), findsNothing);
      await tester.tap(find.text('Reveal answer'));
      await tester.pumpAndSettle();
      expect(find.text('F = mg'), findsOneWidget);
      await tester.tap(find.text('Practice again'));
      await tester.pumpAndSettle();
      expect(find.text('Kinetic energy?'), findsOneWidget);
      expect(find.text('K = ½mv²'), findsNothing);
      await tester.tap(find.text('Reveal answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I recalled it'));
      await tester.pumpAndSettle();
      expect(find.text('Recalled: 1 · Practice again: 1'), findsOneWidget);
      await tester.tap(find.text('Review missed cards'));
      await tester.pumpAndSettle();
      expect(find.text('Weight?'), findsOneWidget);
      expect(find.text('F = mg'), findsNothing);
      expect(find.text('Card 1 of 1'), findsOneWidget);
    },
  );

  testWidgets('Failed local save retains card for retry', (tester) async {
    var attempts = 0;
    List<CanvasFlashcard> saved = [];
    await tester.pumpWidget(
      MaterialApp(
        home: StudyCardsScreen(
          noteTitle: 'Math',
          cards: const [],
          onSave: (cards) async {
            attempts++;
            if (attempts == 1) return false;
            saved = cards;
            return true;
          },
        ),
      ),
    );
    await tester.tap(find.text('New study card'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('study-card-question')),
      'What is the derivative of x²?',
    );
    await tester.enterText(
      find.byKey(const ValueKey('study-card-answer')),
      '2x',
    );
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(find.text('Cards are not saved yet'), findsOneWidget);
    expect(saved, isEmpty);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(saved.single.back, '2x');
    expect(find.text('Cards are not saved yet'), findsNothing);
  });
}
