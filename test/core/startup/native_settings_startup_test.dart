import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/method_channel_shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:swordnote/main.dart' as app;

void main() {
  testWidgets(
    'production entry point renders while the real settings channel is stalled, then retries safely',
    (tester) async {
      final oldStore = SharedPreferencesStorePlatform.instance;
      SharedPreferences.resetStatic();
      SharedPreferencesStorePlatform.instance =
          MethodChannelSharedPreferencesStore();
      const channel = MethodChannel('plugins.flutter.io/shared_preferences');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final request = Completer<Map<String, Object>>();
      var called = false;
      String? calledMethod;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calledMethod = call.method;
        called = true;
        return request.future;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        SharedPreferencesStorePlatform.instance = oldStore;
        SharedPreferences.resetStatic();
      });
      app.main();
      for (var i = 0; i < 10 && !called; i++) {
        await tester.pump();
      }
      expect(called, isTrue);
      expect(calledMethod, 'getAll');
      expect(find.text('Opening SwordNote'), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(find.text('Retry startup'), findsOneWidget);
      request.complete({});
      await tester.pumpAndSettle();
      expect(find.text('Retry startup'), findsOneWidget);
      await tester.tap(find.text('Retry startup'));
      await tester.pumpAndSettle();
      expect(find.text('Write it your way.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
