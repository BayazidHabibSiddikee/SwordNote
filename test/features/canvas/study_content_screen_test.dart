import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/canvas/presentation/study_content_screen.dart';

void main() {
  testWidgets(
    'slow typed save drains newest revision before returning to note',
    (tester) async {
      final first = Completer<void>();
      final writes = <StudyContent>[];
      final expected = <StudyContent>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StudyContentScreen(
                      noteTitle: 'Revision',
                      initial: StudyContent.create([
                        const StudySection(title: 'A', text: 'before'),
                      ], []),
                      onSave: (content, baseline) async {
                        writes.add(content);
                        expected.add(baseline);
                        if (writes.length == 1) await first.future;
                      },
                      onVisualize: (_) async {},
                    ),
                  ),
                ),
                child: const Text('Open study'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open study'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('study-section-text-0'));
      await tester.scrollUntilVisible(
        field,
        170,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'first edit');
      await tester.pump();
      await tester.tap(find.byTooltip('Save study content'));
      await tester.pump();
      expect(writes, hasLength(1));
      await tester.enterText(field, 'newer edit');
      tester.testTextInput.hide();
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(StudyContentScreen), findsOneWidget);
      first.complete();
      await tester.pumpAndSettle();
      expect(writes, hasLength(2));
      expect(writes.last.sections.single.text, 'newer edit');
      expect(expected.first.sections.single.text, 'before');
      expect(expected.last.sections.single.text, 'first edit');
      expect(find.text('Open study'), findsOneWidget);
    },
  );

  testWidgets('failed save keeps typed draft and retry succeeds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var attempts = 0;
    StudyContent? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: StudyContentScreen(
          noteTitle: 'Mixed notebook',
          initial: StudyContent.create(
            [const StudySection(title: 'Initial', text: 'Old explanation')],
            ['Chemistry'],
          ),
          onSave: (content, _) async {
            attempts++;
            if (attempts == 1) throw StateError('disk failure');
            saved = content;
          },
          onVisualize: (_) async {},
        ),
      ),
    );
    final field = find.byKey(const ValueKey('study-section-text-0'));
    await tester.scrollUntilVisible(
      field,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, 'New explanation');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save study content'));
    await tester.pumpAndSettle();
    expect(find.text('Save failed'), findsOneWidget);
    expect(saved, isNull);
    expect(tester.widget<TextField>(field).controller!.text, 'New explanation');
    await tester.tap(find.byTooltip('Save study content'));
    await tester.pumpAndSettle();
    expect(saved?.sections.single.text, 'New explanation');
    expect(find.text('Save failed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'conflict blocks stale retries, preserves draft, and reloads only after explicit copy',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final before = StudyContent.create([
        const StudySection(title: 'A', text: 'Old'),
      ], []);
      final newer = StudyContent.create(
        [
          const StudySection(title: 'A', text: 'Old'),
          const StudySection(title: 'New question', text: 'Newer saved text'),
        ],
        ['Physics'],
      );
      var current = newer;
      var attempts = 0;
      String? clipboard;
      var failCopy = true;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (failCopy) throw PlatformException(code: 'blocked');
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StudyContentScreen(
            noteTitle: 'Algebra',
            initial: before,
            onSave: (draft, expected) async {
              attempts++;
              if (current.encode() != expected.encode())
                throw StudyContentConflict(current);
              current = draft;
            },
            onVisualize: (_) async {},
          ),
        ),
      );
      final field = find.byKey(const ValueKey('study-section-text-0'));
      await tester.scrollUntilVisible(
        field,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'My unsaved edit');
      await tester.pump();
      await tester.tap(find.byTooltip('Save study content'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(find.text('Review conflict'), findsOneWidget);
      expect(
        tester.widget<TextField>(field).controller!.text,
        'My unsaved edit',
      );
      expect(current.encode(), newer.encode());
      await tester.enterText(field, 'My newer unsaved edit');
      await tester.pump(const Duration(seconds: 2));
      expect(attempts, 1);
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final button = find.byTooltip('Review save conflict');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Newer saved text'), findsWidgets);
      expect(find.textContaining('My newer unsaved edit'), findsWidgets);
      await tester.tap(find.text('Keep draft'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy draft and load saved version'));
      await tester.pumpAndSettle();
      final copyError = find.textContaining('Could not copy your draft');
      await tester.scrollUntilVisible(
        copyError,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(copyError);
      await tester.pumpAndSettle();
      expect(copyError, findsOneWidget);
      expect(clipboard, isNull);
      expect(current.encode(), newer.encode());
      failCopy = false;
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy draft and load saved version'));
      await tester.pumpAndSettle();
      expect(clipboard, contains('My newer unsaved edit'));
      expect(current.encode(), newer.encode());
      expect(find.text('Review conflict'), findsNothing);
      await tester.scrollUntilVisible(
        field,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<TextField>(field).controller!.text, 'Old');
      await tester.enterText(field, 'My manually restored edit');
      await tester.pump();
      await tester.tap(find.byTooltip('Save study content'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(current.sections.first.text, 'My manually restored edit');
      expect(current.sections.last.text, 'Newer saved text');
      expect(current.subjects, ['Physics']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'discard requires a second confirmation and never writes over saved text',
    (tester) async {
      final opening = StudyContent.create([
        const StudySection(title: 'A', text: 'Old'),
      ], []);
      final latest = StudyContent.create([
        const StudySection(title: 'A', text: 'Newer'),
      ], []);
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StudyContentScreen(
            noteTitle: 'Lecture',
            initial: opening,
            onSave: (_, __) async {
              calls++;
              throw StudyContentConflict(latest);
            },
            onVisualize: (_) async {},
          ),
        ),
      );
      final field = find.byKey(const ValueKey('study-section-text-0'));
      await tester.scrollUntilVisible(
        field,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'My draft');
      await tester.pump();
      await tester.tap(find.byTooltip('Save study content'));
      await tester.pumpAndSettle();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final review = find.byTooltip('Review save conflict');
      await tester.tap(review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard draft…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'My draft');
      expect(calls, 1);
      await tester.tap(review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard draft…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard draft'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Review save conflict'), findsNothing);
      await tester.scrollUntilVisible(
        field,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<TextField>(field).controller!.text, 'Newer');
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'typed sections and subject labels edit independently on tablet',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      StudyContent? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: StudyContentScreen(
            noteTitle: 'Lecture',
            initial: StudyContent.create([
              const StudySection(title: 'A', text: 'F=mg'),
            ], []),
            onSave: (value, _) async => saved = value,
            onVisualize: (_) async {},
          ),
        ),
      );
      await tester.tap(find.text('Physics'));
      await tester.pumpAndSettle();
      final tag = find.byKey(const ValueKey('custom-subject'));
      await tester.ensureVisible(tag);
      await tester.pumpAndSettle();
      await tester.enterText(tag, 'Music');
      await tester.tap(find.byTooltip('Add subject'));
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('add-study-section'));
      await tester.scrollUntilVisible(
        add,
        170,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      final second = find.byKey(const ValueKey('study-section-text-1'));
      await tester.scrollUntilVisible(
        second,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(second, 'Wave frequency and pitch');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save study content'));
      await tester.pumpAndSettle();
      expect(saved?.sections.length, 2);
      expect(saved?.sections.first.text, 'F=mg');
      expect(saved?.sections.last.text, 'Wave frequency and pitch');
      expect(saved?.subjects, ['Physics', 'Music']);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('export waits for successful save of newest typed text', (
    tester,
  ) async {
    final exported = <StudyContent>[];
    var writes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StudyContentScreen(
          noteTitle: 'Study',
          initial: StudyContent.create([
            const StudySection(title: 'A', text: 'before'),
          ], []),
          onSave: (_, __) async {
            if (++writes == 1) throw StateError('disk full');
          },
          onVisualize: (_) async {},
          onExport: (content) async => exported.add(content),
        ),
      ),
    );
    final field = find.byKey(const ValueKey('study-section-text-0'));
    await tester.scrollUntilVisible(
      field,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, 'Newest edited evidence');
    await tester.pump();
    final action = find.byTooltip('Export selected study text');
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(exported, isEmpty);
    expect(find.text('Save failed'), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(exported.single.sections.single.text, 'Newest edited evidence');
    expect(writes, 2);
  });
}
