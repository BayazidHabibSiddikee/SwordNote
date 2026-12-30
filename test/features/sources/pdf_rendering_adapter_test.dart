import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';

void main() {
  test('pdfrx adapter is selected for supported app platforms', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    ]) {
      final adapter = PdfRenderingAdapterFactory.current(
        capabilities: PlatformCapabilities(isWeb: false, platform: platform),
      );
      expect(adapter, isA<PdfrxPdfRenderingAdapter>(), reason: '$platform');
      expect(adapter.isAvailable, isTrue, reason: '$platform');
    }
  });

  test('web uses the local pdfrx adapter', () {
    final adapter = PdfRenderingAdapterFactory.current(
      capabilities: const PlatformCapabilities(
        isWeb: true,
        platform: TargetPlatform.linux,
      ),
    );

    expect(adapter, isA<PdfrxPdfRenderingAdapter>());
    expect(adapter.isAvailable, isTrue);
  });

  test('unsupported platform has an explicit local PDF fallback', () async {
    final adapter = PdfRenderingAdapterFactory.current(
      capabilities: const PlatformCapabilities(
        isWeb: false,
        platform: TargetPlatform.fuchsia,
      ),
    );

    expect(adapter, isA<UnavailablePdfRenderingAdapter>());
    expect(adapter.isAvailable, isFalse);
    await expectLater(
      adapter.open(filename: 'notes.pdf', bytes: Uint8List(0)),
      throwsUnsupportedError,
    );
  });
}
