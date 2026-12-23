import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/study/domain/recall_excerpt.dart';
import 'package:swordnote/features/study/presentation/recall_excerpt_screen.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

void main() {
  test('exact passage and Unicode, no AI, no truncation and bounds', () {
    const source = 'abc বাংলা 49.05 N xyz';
    final e = RecallExcerpt.fromSelection(source, 4, source.length - 4);
    expect(e.card(' What is force? ').front, 'What is force?');
    expect(e.card('What is force?').back, 'বাংলা 49.05 N');
    expect(RecallExcerpt.fromSelection('  x  ', -1, -1).text, '  x  ');
    expect(
      () => RecallExcerpt.fromSelection('a' * 1501, -1, -1),
      throwsFormatException,
    );
    expect(
      () => RecallExcerpt.fromSelection('abc', 1, 4),
      throwsFormatException,
    );
    expect(
      () => RecallExcerpt.fromSelection('   ', -1, -1),
      throwsFormatException,
    );
    expect(() => e.card(' '), throwsFormatException);
    expect(() => e.card('q' * 301), throwsFormatException);
  });

  testWidgets(
    'compact screen keeps failed question and exact answer, retries once',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final attempts = <CanvasFlashcard>[];
      String? result;
      await t.pumpWidget(
        ProviderScope(
          overrides: [authUserProvider.overrideWith((_) => Stream.value(null))],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => RecallExcerptScreen(
                        excerpt: RecallExcerpt.fromSelection(
                          '  49.05 N  ',
                          -1,
                          -1,
                        ),
                        sectionTitle: 'Force',
                        owner: null,
                        onSave: (card) async {
                          attempts.add(card);
                          if (attempts.length == 1)
                            throw StateError('disk full');
                          return true;
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Open recall'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open recall'));
      await t.pumpAndSettle();
      final question = find.byKey(const ValueKey('excerpt-question'));
      await t.enterText(question, 'What is force?');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-excerpt-card'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.textContaining('Could not save card'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Discard unsaved question?'), findsOneWidget);
      await t.tap(find.text('Keep editing'));
      await t.pumpAndSettle();
      await reveal(t, question);
      expect(t.widget<TextField>(question).controller!.text, 'What is force?');
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(result, 'Study card saved.');
      expect(attempts.map((c) => c.back), everyElement('  49.05 N  '));
      expect(attempts, hasLength(2));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('profile change permanently clears the draft and blocks save', (
    t,
  ) async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    const alice = User(
      id: 'alice',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-12-24',
    );
    const bob = User(
      id: 'bob',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-12-24',
    );
    int writes = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [authUserProvider.overrideWith((_) => users.stream)],
        child: MaterialApp(
          home: RecallExcerptScreen(
            excerpt: RecallExcerpt.fromSelection('private passage', -1, -1),
            sectionTitle: 'Private',
            owner: 'alice',
            onSave: (_) async {
              writes++;
              return true;
            },
          ),
        ),
      ),
    );
    users.add(alice);
    await t.pumpAndSettle();
    await t.enterText(
      find.byKey(const ValueKey('excerpt-question')),
      'Private question',
    );
    await t.pumpAndSettle();
    users.add(bob);
    await t.pumpAndSettle();
    expect(find.textContaining('Profile unavailable'), findsOneWidget);
    expect(find.text('Private question'), findsNothing);
    users.add(alice);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('save-excerpt-card')), findsNothing);
    expect(writes, 0);
  });
}
