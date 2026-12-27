import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/handwriting_preparation.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/ui/student_shell.dart';

class _PendingModel implements ModelService {
  final completion = Completer<bool>();
  int downloads = 0;
  @override
  Future<bool> isModelReady() async => completion.isCompleted;
  @override
  Future<bool> load() {
    downloads++;
    return completion.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('opted-in startup never blocks landscape workspace or Settings', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      HandwritingPreparation.preferenceKey: true,
    });
    t.view.physicalSize = const Size(720, 360);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final model = _PendingModel();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          nativeHandwritingSupportedProvider.overrideWithValue(true),
          savedNotesProvider.overrideWith((ref) async => const <CanvasNote>[]),
        ],
        child: const MaterialApp(home: StudentShell()),
      ),
    );
    await t.pumpAndSettle();
    expect(model.downloads, 1);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('SwordNote'), findsOneWidget);
    await t.tap(find.text('Settings').last);
    await t.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('auto-handwriting-wifi'));
    await t.scrollUntilVisible(
      toggle,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await t.ensureVisible(toggle);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(toggle).value, true);
    expect(
      find.textContaining('Preparing English handwriting'),
      findsOneWidget,
    );
    await t.tap(toggle);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(toggle).value, false);
    expect(model.downloads, 1);
    model.completion.complete(true);
    await t.pumpAndSettle();
    expect(
      find.text('English model ready for offline recognition'),
      findsOneWidget,
    );
    expect(
      (await SharedPreferences.getInstance()).getBool(
        HandwritingPreparation.preferenceKey,
      ),
      false,
    );
    expect(t.takeException(), isNull);
  });
}
