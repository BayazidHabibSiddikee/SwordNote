import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/study/export/notebook_text_export.dart';
import 'package:swordnote/features/study/export/notebook_text_export_screen.dart';
import 'package:swordnote/features/study/export/notebook_text_files.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

final content = StudyContent.create(
  [
    const StudySection(
      title: 'Physics report',
      text: 'F = mg\n49.05 N; পর্যবেক্ষণ',
    ),
    const StudySection(title: 'Personal notes', text: 'Do not export this'),
    const StudySection(title: 'Chemistry', text: 'H₂O'),
  ],
  ['Physics', 'Chemistry'],
);

NotebookTextExport extract(Set<int> selected, {bool metadata = false}) =>
    NotebookTextExport.create(
      noteTitle: 'Private notebook title',
      content: content,
      selected: selected,
      includeTitle: metadata,
      includeSubjects: metadata,
    );

class TestFiles extends NotebookTextFiles {
  final writes = <NotebookTextExport>[];
  @override
  Future<bool> save(NotebookTextExport export, DateTime now) async {
    writes.add(export);
    if (writes.length == 1) return false;
    if (writes.length == 2) throw StateError('No storage');
    return true;
  }
}

void main() {
  test('selected plain text only, exact Unicode and stable order', () {
    final value = extract({2, 0});
    expect(
      value.text,
      'SwordNote study extract\n\n--- Physics report ---\nF = mg\n49.05 N; পর্যবেক্ষণ\n\n--- Chemistry ---\nH₂O\n',
    );
    expect(utf8.decode(value.bytes), value.text);
    expect(value.text, isNot(contains('Private notebook title')));
    expect(value.text, isNot(contains('Do not export this')));
    expect(
      extract({0}, metadata: true).text,
      contains('Subjects: Physics, Chemistry'),
    );
    expect(() => extract({}), throwsFormatException);
    expect(() => extract({3}), throwsFormatException);
    expect(
      NotebookTextExport.filename(DateTime.utc(2026, 12, 24)),
      'SwordNote-study-20261224T000000-UTC.txt',
    );
  });

  testWidgets(
    'Android native text save uses exact bytes and honest cancellation',
    (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var calls = 0;
      final value = extract({0});
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'save');
        expect(
          call.arguments['fileName'],
          'SwordNote-study-20261224T000000-UTC.txt',
        );
        expect(call.arguments['fileType'], 'text/plain');
        expect(call.arguments['bytes'], value.bytes);
        return ++calls == 1 ? null : 'content://test/document/text';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      expect(
        await const NotebookTextFiles().save(value, DateTime.utc(2026, 12, 24)),
        false,
      );
      expect(
        await const NotebookTextFiles().save(value, DateTime.utc(2026, 12, 24)),
        true,
      );
    },
  );

  testWidgets(
    'compact selection preview, cancel failure retry and private contents',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final files = TestFiles();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((_) => Stream.value(null)),
            notebookTextFilesProvider.overrideWithValue(files),
          ],
          child: MaterialApp(
            home: NotebookTextExportScreen(
              noteTitle: 'Private notebook title',
              content: content,
              owner: null,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final preview = find.text('Preview selected text');
      await reveal(t, preview);
      expect(
        t
            .widget<FilledButton>(
              find.ancestor(of: preview, matching: find.byType(FilledButton)),
            )
            .onPressed,
        isNull,
      );
      final check = find.byKey(const ValueKey('export-section-0'));
      await reveal(t, check);
      await t.tap(check);
      await t.pumpAndSettle();
      await reveal(t, preview);
      await t.tap(preview);
      await t.pumpAndSettle();
      final rendered = find.byKey(const ValueKey('export-preview-text'));
      await reveal(t, rendered);
      final text = t.widget<SelectableText>(rendered).data!;
      expect(text, contains('49.05 N'));
      expect(text, isNot(contains('Do not export')));
      expect(text, isNot(contains('Private notebook title')));
      final save = find.text('Save text file');
      for (final message in [
        'Save canceled. No file was reported saved.',
        'Could not save text. Choose another destination or retry.',
        'Text file saved to the selected destination.',
      ]) {
        await reveal(t, save);
        await t.tap(save);
        await t.pumpAndSettle();
        await reveal(t, find.text(message));
        expect(find.text(message), findsOneWidget);
      }
      expect(files.writes.map((e) => e.text), everyElement(text));
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData')
          copied = call.arguments['text'] as String;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final copy = find.text('Copy selected text');
      await reveal(t, copy);
      await t.tap(copy);
      await t.pumpAndSettle();
      expect(copied, text);
      expect(find.text('Selected text copied.'), findsOneWidget);

      expect(t.takeException(), isNull);
    },
  );

  testWidgets('profile switch invalidates selection even after returning', (
    t,
  ) async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    final files = TestFiles();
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
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authUserProvider.overrideWith((_) => users.stream),
          notebookTextFilesProvider.overrideWithValue(files),
        ],
        child: MaterialApp(
          home: NotebookTextExportScreen(
            noteTitle: 'Private notebook title',
            content: content,
            owner: 'alice',
          ),
        ),
      ),
    );
    users.add(alice);
    await t.pumpAndSettle();
    final check = find.byKey(const ValueKey('export-section-0'));
    await reveal(t, check);
    await t.tap(check);
    await t.pumpAndSettle();
    users.add(bob);
    await t.pumpAndSettle();
    expect(find.textContaining('profile unavailable'), findsOneWidget);
    expect(find.text('Physics report'), findsNothing);
    users.add(alice);
    await t.pumpAndSettle();
    expect(find.textContaining('profile unavailable'), findsOneWidget);
    expect(files.writes, isEmpty);
  });
}
