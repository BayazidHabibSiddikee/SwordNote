import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/api/cad_api_client.dart';

void main() {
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
  });
}
