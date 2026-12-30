import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/archive/data/archive_files.dart';
import 'package:swordnote/features/archive/data/study_archive_repository.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/archive/presentation/archive_screen.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';

import 'study_archive_test.dart' show fixture;

class FakeStore implements StudyArchiveRepository {
  FakeStore(this.archive);
  final StudyArchive archive;
  int captures = 0, restores = 0, validations = 0;
  bool fail = false;
  String? restoredOwner;
  @override
  Future<StudyArchive> capture(String? owner) async {
    captures++;
    return archive;
  }

  @override
  Future<void> validate(StudyArchive archive) async {
    validations++;
  }

  @override
  Future<void> restore(StudyArchive archive, String? owner) async {
    restores++;
    if (fail) {
      fail = false;
      throw StateError('failed disk');
    }
    restoredOwner = owner;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeFiles extends ArchiveFiles {
  StudyArchive? selected;
  bool fail = false, cancelSave = false;
  int read = 0, saved = 0;
  StudyArchive? lastSaved;
  @override
  bool get canSave => true;
  @override
  Future<StudyArchive?> chooseAndRead() async {
    read++;
    if (fail) {
      fail = false;
      throw const FormatException('bad archive');
    }
    return selected;
  }

  @override
  Future<bool> save(StudyArchive archive, String name) async {
    saved++;
    expect(name, endsWith('.swordnote.json'));
    lastSaved = archive;
    return !cancelSave;
  }
}

class ReadyModel extends ModelService {
  @override
  Future<bool> isModelReady() async => true;
}

Future<void> tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      f,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await tester.ensureVisible(f);
  }
  await tester.pumpAndSettle();
  expect(f.hitTestable(), findsOneWidget, reason: label);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Widget app(
  FakeStore store,
  FakeFiles files, {
  Widget home = const ArchiveScreen(),
  Stream<User?>? auth,
}) => ProviderScope(
  overrides: [
    archiveStoreProvider.overrideWithValue(store),
    archiveFilesProvider.overrideWithValue(files),
    modelServiceProvider.overrideWithValue(ReadyModel()),
    authUserProvider.overrideWith((_) => auth ?? Stream.value(null)),
  ],
  child: MaterialApp(home: home),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bounded file bytes parsed and malformed JSON rejected', () async {
    final archive = StudyArchive.capture(fixture());
    final input = XFile.fromData(
      archive.bytes,
      path: 'study.json',
      name: 'study.json',
    );
    final parsed = await ArchiveFiles.readFile(input);
    expect(parsed.counts, archive.counts);
    await expectLater(
      ArchiveFiles.readFile(
        XFile.fromData(
          Uint8List.fromList([1, 2, 3]),
          path: 'bad.json',
          name: 'bad.json',
        ),
      ),
      throwsFormatException,
    );
  });

  test('reject wrong extension and oversized XFile, Android save uses selected destination', () async {
    final archive = StudyArchive.capture(fixture());
    await expectLater(
      ArchiveFiles.readFile(
        XFile.fromData(archive.bytes, path: 'study.pdf', name: 'study.pdf'),
      ),
      throwsFormatException,
    );
    await expectLater(
      ArchiveFiles.readFile(
        XFile.fromData(
          Uint8List(StudyArchive.maxBytes + 1),
          path: 'study.json',
          name: 'study.json',
        ),
      ),
      throwsFormatException,
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
    int calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'save');
          expect(call.arguments['fileName'], 'test.swordnote.json');
          expect(call.arguments['fileType'], 'application/json');
          expect(call.arguments['bytes'], archive.bytes);
          calls++;
          return calls == 1 ? null : 'content://test/document/backup';
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    expect(
      await const ArchiveFiles().save(archive, 'test.swordnote.json'),
      isFalse,
    );
    expect(
      await const ArchiveFiles().save(archive, 'test.swordnote.json'),
      isTrue,
    );
  });

  testWidgets(
    'Settings opens backup preview; cancellation, private confirmation and retry',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final archive = StudyArchive.capture(fixture()), files = FakeFiles();
      final store = FakeStore(archive);
      await tester.pumpWidget(
        app(store, files, home: const StudentSettingsScreen()),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Backup & restore');
      await tap(tester, 'Prepare backup');
      expect(find.text('Backup preview'), findsOneWidget);
      expect(find.textContaining('Archive schema 2'), findsOneWidget);
      expect(find.text('Saved PDF copies'), findsOneWidget);
      expect(store.captures, 1);
      expect(files.saved, 0);
      await tap(tester, 'Save backup');
      expect(find.text('Save private backup?'), findsOneWidget);
      await tap(tester, 'Cancel');
      expect(files.saved, 0);
      files.cancelSave = true;
      await tap(tester, 'Save backup');
      await tap(tester, 'Choose destination');
      expect(files.saved, 1);
      expect(
        find.text('Save canceled. No backup was reported saved.'),
        findsOneWidget,
      );
      files.cancelSave = false;
      await tap(tester, 'Save backup');
      await tap(tester, 'Choose destination');
      expect(files.saved, 2);
      expect(files.lastSaved, archive);
      expect(find.text('Backup preview'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restore has validation, explicit copy confirmation, failure retry, and no duplicates from cancel',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final archive = StudyArchive.capture(fixture()), files = FakeFiles();
      final store = FakeStore(archive);
      await tester.pumpWidget(app(store, files));
      await tester.pumpAndSettle();
      await tap(tester, 'Choose backup file');
      expect(store.restores, 0);
      files.fail = true;
      await tap(tester, 'Choose backup file');
      expect(store.restores, 0);
      files.selected = archive;
      await tap(tester, 'Choose backup file');
      expect(find.text('Restore preview'), findsOneWidget);
      expect(store.validations, 1);
      await tap(tester, 'Restore as copies');
      await tap(tester, 'Cancel');
      expect(store.restores, 0);
      store.fail = true;
      await tap(tester, 'Restore as copies');
      await tap(tester, 'Restore copies');
      expect(store.restores, 1);
      expect(find.text('Restore preview'), findsOneWidget);
      await tap(tester, 'Restore as copies');
      await tap(tester, 'Restore copies');
      expect(store.restores, 2);
      expect(store.restoredOwner, isNull);
      expect(find.text('Restore preview'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile changes invalidate an uncommitted archive preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final archive = StudyArchive.capture(fixture());
    final files = FakeFiles()..selected = archive;
    final store = FakeStore(archive);
    final auth = StreamController<User?>();
    addTearDown(auth.close);
    await tester.pumpWidget(app(store, files, auth: auth.stream));
    auth.add(null);
    await tester.pumpAndSettle();
    await tap(tester, 'Choose backup file');
    expect(find.text('Restore preview'), findsOneWidget);
    auth.add(
      User(
        id: 'different',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Restore preview'), findsNothing);
    expect(store.restores, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'backup actions stack on phones and share a row on wide screens',
    (tester) async {
      final archive = StudyArchive.capture(fixture());
      final files = FakeFiles();
      final store = FakeStore(archive);

      Future<double> exportCardWidth(Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(app(store, files));
        await tester.pumpAndSettle();
        expect(find.text('Saved on this device'), findsOneWidget);
        expect(find.text('Choose backup file'), findsOneWidget);
        return tester
            .getSize(find.byKey(const ValueKey('archive-export-card')))
            .width;
      }

      final phoneWidth = await exportCardWidth(const Size(390, 844));
      final desktopWidth = await exportCardWidth(const Size(1100, 900));
      expect(desktopWidth, greaterThan(phoneWidth));
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );
}
