import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';
import 'package:swordnote/core/platform/platform_file_adapter.dart';
import 'package:swordnote/features/cad/cad_feature.dart';
import 'package:swordnote/features/cad/presentation/cad_screen.dart';
import 'package:swordnote/features/cad/presentation/cad_widgets.dart';
import 'package:swordnote/features/subscription/models/subscription_status.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/services/api/cad_api_client.dart';

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgKFjwHwADlAIQPT5VvAAAAABJRU5ErkJggg==',
);
final step = Uint8List.fromList('ISO-10303-21;'.codeUnits);

class _Files extends PlatformFileAdapter {
  _Files()
    : super(
        capabilities: const PlatformCapabilities(
          isWeb: false,
          platform: TargetPlatform.linux,
        ),
      );
  Completer<XFile?>? chooser;
  int opens = 0;
  int saves = 0;
  Uint8List? saved;
  String? name;
  bool saveResult = true;

  @override
  Future<XFile?> openFile(XTypeGroup type) {
    opens++;
    expect(type.extensions, contains('png'));
    return (chooser = Completer<XFile?>()).future;
  }

  @override
  Future<bool> saveBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required XTypeGroup type,
  }) async {
    saves++;
    saved = bytes;
    name = fileName;
    expect(mimeType, 'application/step');
    expect(type.extensions, contains('step'));
    return saveResult;
  }
}

class _Api extends CadApiClient {
  _Api() : super(baseUrl: 'https://example.test');
  @override
  Future<Uint8List> exportStep(String code) async => step;
}

class _Feature extends CadFeature {
  _Feature(super.api);
  @override
  Future<String?> sketchToCad(
    List<Uint8List> views, {
    List<String>? labels,
    String? prompt,
  }) async => 'result = cq.Workplane("XY").box(1, 1, 1)';
}

Future<void> _show(WidgetTester t, _Files files) async {
  t.view.physicalSize = const Size(720, 1200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final api = _Api();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        cadApiClientProvider.overrideWithValue(api),
        cadFeatureProvider.overrideWithValue(_Feature(api)),
        subscriptionStatusProvider.overrideWithValue(
          const SubscriptionStatus(isPro: true),
        ),
      ],
      child: MaterialApp(
        home: CadScreen(initialSketch: png, fileAdapter: files),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Finder _slot(String label) => find.widgetWithText(ViewSlot, label);

void main() {
  testWidgets('valid image imports; malformed replacement preserves it', (
    t,
  ) async {
    final files = _Files();
    await _show(t, files);

    Future<void> pick(XFile image) async {
      await t.tap(_slot('front'));
      await t.pump();
      files.chooser!.complete(image);
      await t.pumpAndSettle();
      expect(t.widget<ViewSlot>(_slot('front')).onTap, isNotNull);
    }

    await pick(XFile.fromData(png, name: 'front.png'));
    expect(t.widget<ViewSlot>(_slot('front')).bytes, png);
    await pick(
      XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'broken.png'),
    );
    expect(
      find.textContaining('Your previous sketch is unchanged'),
      findsOneWidget,
    );
    expect(t.widget<ViewSlot>(_slot('front')).bytes, png);
  });

  testWidgets('one picker at a time, cancellation preserves original sketch', (
    t,
  ) async {
    final files = _Files();
    await _show(t, files);
    await t.tap(_slot('front'));
    await t.pump();
    await t.tap(_slot('top'));
    await t.pump();
    expect(files.opens, 1);
    expect(t.widget<ViewSlot>(_slot('iso')).bytes, png);
    files.chooser!.complete(null);
    await t.pumpAndSettle();
    expect(t.widget<ViewSlot>(_slot('iso')).bytes, png);
    expect(t.widget<ViewSlot>(_slot('front')).bytes, isNull);
    expect(t.widget<ViewSlot>(_slot('front')).onTap, isNotNull);
  });

  testWidgets('oversize and picker errors preserve existing sketch', (t) async {
    final files = _Files();
    await _show(t, files);
    await t.tap(_slot('iso'));
    await t.pump();
    files.chooser!.complete(
      XFile.fromData(Uint8List(5 * 1024 * 1024 + 1), name: 'big.png'),
    );
    await t.pumpAndSettle();
    expect(find.text('Choose a non-empty image under 5 MB.'), findsOneWidget);
    expect(t.widget<ViewSlot>(_slot('iso')).bytes, png);
    await t.tap(_slot('iso'));
    await t.pump();
    files.chooser!.completeError(StateError('chooser unavailable'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Your previous sketch is unchanged'),
      findsOneWidget,
    );
    expect(t.widget<ViewSlot>(_slot('iso')).bytes, png);
  });

  testWidgets('late file completion after leaving screen is harmless', (
    t,
  ) async {
    final files = _Files();
    await _show(t, files);
    await t.tap(_slot('front'));
    await t.pump();
    await t.pumpWidget(const MaterialApp(home: Text('Left CAD')));
    files.chooser!.complete(XFile.fromData(png, name: 'sample.png'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Left CAD'), findsOneWidget);
  });

  testWidgets(
    'STEP export uses shared adapter and clear invalidates generated result',
    (t) async {
      final files = _Files();
      await _show(t, files);
      await t.ensureVisible(find.text('Generate CadQuery'));
      await t.tap(find.text('Generate CadQuery'));
      await t.pumpAndSettle();
      final export = find.text('Export STEP');
      await t.ensureVisible(export);
      await t.tap(export);
      await t.pumpAndSettle();
      expect(files.saves, 1);
      expect(files.saved, step);
      expect(files.name, 'swordnote-model.step');
      await t.ensureVisible(_slot('iso'));
      await t.tap(
        find.descendant(of: _slot('iso'), matching: find.byIcon(Icons.cancel)),
      );
      await t.pumpAndSettle();
      expect(find.byType(CodePanel), findsNothing);
      expect(t.widget<ViewSlot>(_slot('iso')).bytes, isNull);
    },
  );
}
