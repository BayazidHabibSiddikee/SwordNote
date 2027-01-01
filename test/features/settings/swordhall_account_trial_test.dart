import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/auth/domain/authentication_adapter.dart';
import 'package:swordnote/features/auth/presentation/account_screen.dart';
import 'package:swordnote/features/auth/presentation/swordhall_account_trial.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';

import '../integration/notebook_profile_test.dart' show ProfileRepo, user;

class _ReadyModel extends ModelService {
  @override
  Future<bool> isModelReady() async => true;
}

void _viewport(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Finder get _openTrial => find.byKey(
  const ValueKey('open-swordhall-account-trial'),
);

Future<void> _reveal(WidgetTester t, Finder target) async {
  await t.scrollUntilVisible(
    target,
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
  await t.ensureVisible(target);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('standard settings omit the trial and keep legacy account access',
      (t) async {
    _viewport(t, const Size(390, 844));
    final calls = <Uri>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(_ReadyModel()),
          swordHallTrialLauncherProvider.overrideWithValue((uri) async {
            calls.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          home: const StudentSettingsScreen(),
          routes: {'/account': (_) => const AccountScreen()},
        ),
      ),
    );
    await t.pumpAndSettle();
    await _reveal(t, find.text('Account access'));
    expect(_openTrial, findsNothing);
    expect(find.text('Sword Hall account trial'), findsNothing);
    await t.tap(find.text('Account access'));
    await t.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(find.text('Account access is not configured'), findsOneWidget);
    expect(calls, isEmpty);
    expect(t.takeException(), isNull);
  });

  for (final size in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets('opt-in trial opens exact destination at $size, only on tap',
        (t) async {
      _viewport(t, size);
      final calls = <Uri>[];
      final first = Completer<bool>();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            modelServiceProvider.overrideWithValue(_ReadyModel()),
            swordHallTrialEnabledProvider.overrideWithValue(true),
            swordHallTrialLauncherProvider.overrideWithValue((uri) {
              calls.add(uri);
              return calls.length == 1 ? first.future : Future.value(true);
            }),
          ],
          child: const MaterialApp(home: StudentSettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      await _reveal(t, _openTrial);
      expect(calls, isEmpty);
      expect(t.getSize(_openTrial).height, greaterThanOrEqualTo(44));
      await t.tap(_openTrial);
      await t.pump();
      expect(t.widget<OutlinedButton>(_openTrial).onPressed, isNull);
      expect(calls, [
        Uri.parse('https://hall-note-staging.swordhall.tech/client/note'),
      ]);
      expect(calls.single.hasQuery, isFalse);
      expect(calls.single.hasFragment, isFalse);
      first.complete(false);
      await t.pumpAndSettle();
      expect(find.text('Could not open the browser. Please try again.'),
          findsOneWidget);
      await _reveal(t, _openTrial);
      await t.tap(_openTrial);
      await t.pumpAndSettle();
      expect(calls, [swordHallTrialUri, swordHallTrialUri]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('legacy profile and existing owned notebook survive trial launch',
      (t) async {
    _viewport(t, const Size(390, 844));
    final profiles = StreamController<AuthenticatedUser?>.broadcast();
    addTearDown(profiles.close);
    final calls = <Uri>[];
    final repo = ProfileRepo(
      CanvasNote(
        id: 'private-note',
        ownerUserId: 'alice',
        title: 'Alice offline notebook',
        strokes: const [],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authUserProvider.overrideWith((_) => profiles.stream),
          canvasRepositoryProvider.overrideWithValue(repo),
          modelServiceProvider.overrideWithValue(_ReadyModel()),
          swordHallTrialEnabledProvider.overrideWithValue(true),
          swordHallTrialLauncherProvider.overrideWithValue((uri) async {
            calls.add(uri);
            return true;
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              final profile = ref.watch(authUserProvider).asData?.value;
              return Scaffold(
                body: Column(
                  children: [
                    Text('Legacy profile: ${profile?.id ?? "none"}'),
                    FilledButton(
                      onPressed: profile == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const CanvasScreen(noteId: 'private-note'),
                                ),
                              ),
                      child: const Text('Open existing notebook'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StudentSettingsScreen(),
                        ),
                      ),
                      child: const Text('Open settings'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    profiles.add(user('alice'));
    await t.pumpAndSettle();
    await t.tap(find.text('Open existing notebook'));
    await t.pumpAndSettle();
    expect(find.text('Alice offline notebook'), findsOneWidget);
    expect(repo.requestedOwner, 'alice');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Open settings'));
    await t.pumpAndSettle();
    await _reveal(t, _openTrial);
    await t.tap(_openTrial);
    await t.pumpAndSettle();
    expect(calls, [swordHallTrialUri]);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Legacy profile: alice'), findsOneWidget);
    await t.tap(find.text('Open existing notebook'));
    await t.pumpAndSettle();
    expect(find.text('Alice offline notebook'), findsOneWidget);
    expect(repo.requestedOwner, 'alice');
    profiles.add(user('bob'));
    await t.pumpAndSettle();
    expect(find.text('Alice offline notebook'), findsNothing);
    expect(find.text('Notebook unavailable'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
