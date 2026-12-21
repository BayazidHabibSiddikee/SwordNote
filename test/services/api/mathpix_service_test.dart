import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/api/mathpix_service.dart';

void main() {
  test(
    'denies non-Pro users before reading credentials or making a request',
    () {
      var tokenRead = false;
      final service = MathpixService(
        proxyBaseUrl: 'https://api.example.test',
        isPro: () => false,
        accessToken: () {
          tokenRead = true;
          return 'token';
        },
      );

      expect(
        () => service.recognizeImage(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<MathpixProRequiredException>()),
      );
      expect(tokenRead, isFalse);
    },
  );

  test('fails closed when proxy configuration or sign-in is missing', () {
    final unconfigured = MathpixService(
      proxyBaseUrl: ' ',
      isPro: () => true,
      accessToken: () => 'token',
    );
    expect(
      () => unconfigured.recognizeImage(Uint8List.fromList([1])),
      throwsA(isA<MathpixNotConfiguredException>()),
    );

    final signedOut = MathpixService(
      proxyBaseUrl: 'https://api.example.test',
      isPro: () => true,
      accessToken: () => null,
    );
    expect(
      () => signedOut.recognizeImage(Uint8List.fromList([1])),
      throwsA(isA<MathpixSignInRequiredException>()),
    );
  });
}
