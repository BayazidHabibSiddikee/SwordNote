import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/core/startup/startup_gate.dart';
import 'package:swordnote/main.dart' as app;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dotenv.clean();
  });

  testWidgets('real entry point reaches first-launch onboarding offline', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    app.main();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Write it your way.'), findsOneWidget);
    expect(
      find.textContaining(
        'On-device handwriting-to-text is available on Android and iOS',
      ),
      findsOneWidget,
    );
    expect(find.text('Opening SwordNote'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'stalled local settings draw a first frame and time out to retry',
    (tester) async {
      final pending = Completer<SharedPreferences>();
      var loads = 0;
      var configReads = 0;
      await tester.pumpWidget(
        SwordNoteStartup(
          loader: StartupLoader(
            loadPreferences: () {
              loads++;
              return loads == 1
                  ? pending.future
                  : SharedPreferences.getInstance();
            },
            settingsTimeout: const Duration(seconds: 2),
            readConfig: () async {
              configReads++;
              return '';
            },
          ),
        ),
      );
      expect(find.text('Opening SwordNote'), findsOneWidget);
      expect(configReads, 0);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Could not open local settings'), findsOneWidget);
      expect(find.textContaining('not been erased'), findsOneWidget);
      expect(configReads, 0);
      // A delayed completion of a timed-out attempt cannot transition the UI.
      pending.complete(await SharedPreferences.getInstance());
      await tester.pumpAndSettle();
      expect(find.text('Retry startup'), findsOneWidget);
      await tester.tap(find.text('Retry startup'));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(configReads, 1);
      expect(find.text('Write it your way.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('settings plugin exception is visible and no app data is reset', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('existing-note-setting', 'preserve');
    var configRead = false;
    await tester.pumpWidget(
      SwordNoteStartup(
        loader: StartupLoader(
          loadPreferences: () async =>
              throw StateError('simulated native plugin error'),
          readConfig: () async {
            configRead = true;
            return '';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not open local settings'), findsOneWidget);
    expect(find.textContaining('simulated native plugin error'), findsNothing);
    expect(configRead, isFalse);
    expect(preferences.getString('existing-note-setting'), 'preserve');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'optional config timeout opens offline; late config cannot enable services',
    (tester) async {
      final config = Completer<String>();
      var accountCalls = 0;
      await tester.pumpWidget(
        SwordNoteStartup(
          loader: StartupLoader(
            readConfig: () => config.future,
            configTimeout: const Duration(seconds: 2),
            initializeAccount: (_, _) async {
              accountCalls++;
              return null;
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Opening SwordNote'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Write it your way.'), findsOneWidget);
      config.complete(
        'SUPABASE_URL=https://example.test\nSUPABASE_PUBLISHABLE_KEY=sb_publishable_fixture',
      );
      await tester.pumpAndSettle();
      expect(accountCalls, 0);
      expect(dotenv.env, isEmpty);
    },
  );

  testWidgets('optional account timeout opens the real offline onboarding', (
    tester,
  ) async {
    final account = Completer<SupabaseClient?>();
    var calls = 0;
    await tester.pumpWidget(
      SwordNoteStartup(
        loader: StartupLoader(
          readConfig: () async => 'SUPABASE_URL=https://example.test\nSUPABASE_PUBLISHABLE_KEY=sb_publishable_fixture',
          initializeAccount: (_, _) {
            calls++;
            return account.future;
          },
          accountTimeout: const Duration(seconds: 2),
        ),
      ),
    );
    await tester.pump();
    expect(calls, 1);
    expect(find.text('Opening SwordNote'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Write it your way.'), findsOneWidget);
    account.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Write it your way.'), findsOneWidget);
  });

  testWidgets('startup failure at 320dp and 200% text keeps retry accessible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      SwordNoteStartup(
        loader: StartupLoader(
          loadPreferences: () async => throw StateError('native rejection'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry startup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
