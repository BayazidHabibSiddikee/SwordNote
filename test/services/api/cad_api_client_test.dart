import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/api/cad_api_client.dart';

void main() {
  test('unconfigured or insecure CAD makes no health call and never reads bearer token', () async {
    var requests = 0, reads = 0;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          handler.reject(DioException(requestOptions: options));
        },
      ),
    );
    for (final base in [
      null,
      'http://10.0.2.2:18765',
      'https://user:pass@example.test',
    ]) {
      final client = CadApiClient(
        baseUrl: base,
        dio: dio,
        accessToken: () {
          reads++;
          return 'private';
        },
      );
      expect(client.isConfigured, isFalse);
      await expectLater(client.health(), throwsStateError);
      await expectLater(
        client.generate(
          images: [
            Uint8List.fromList([1]),
          ],
        ),
        throwsStateError,
      );
    }
    expect(requests, 0);
    expect(reads, 0);
    final loggedOut = CadApiClient(
      baseUrl: 'https://api.example.test',
      dio: dio,
      accessToken: () => null,
    );
    await expectLater(loggedOut.exportStep('result = 1'), throwsStateError);
    expect(requests, 0);
  });

  test('exports STEP bytes with the active bearer token', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    RequestOptions? request;
    final expected = Uint8List.fromList('ISO-10303-21;'.codeUnits);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(
            Response<List<int>>(
              requestOptions: options,
              statusCode: 200,
              data: expected,
            ),
          );
        },
      ),
    );
    final client = CadApiClient(dio: dio, accessToken: () => 'session-token');

    final result = await client.exportStep('result = 1');

    expect(result, expected);
    expect(request?.path, '/export-step');
    expect(request?.headers['Authorization'], 'Bearer session-token');
    expect(request?.responseType, ResponseType.bytes);
    expect(request?.followRedirects, isFalse);
  });
}
