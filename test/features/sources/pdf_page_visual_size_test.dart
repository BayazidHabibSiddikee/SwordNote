import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/pdf_page_visual_size.dart';

void main() {
  test('phone page visual fits the writable viewport and keeps page ratio', () {
    final size = PdfPageVisualSize.fit(
      imageWidth: 1000,
      imageHeight: 1400,
      viewport: const Size(432, 340),
    );

    expect(size.width, lessThanOrEqualTo(432 * .88));
    expect(size.height, lessThanOrEqualTo(340 * .82));
    expect(size.width / size.height, closeTo(1000 / 1400, 1e-9));
  });

  test('wide page visual remains within desktop bounds', () {
    final size = PdfPageVisualSize.fit(
      imageWidth: 1000,
      imageHeight: 1400,
      viewport: const Size(1200, 900),
    );

    expect(size.width, lessThanOrEqualTo(560));
    expect(size.height, lessThanOrEqualTo(760));
    expect(size.width / size.height, closeTo(1000 / 1400, 1e-9));
  });
}
