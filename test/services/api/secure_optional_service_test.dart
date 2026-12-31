import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/api/math_solver_service.dart';

void main() {
  test('SymPy client fails closed before reading a token for insecure config', () async {
    var reads = 0, requests = 0;
    String? token() {
      reads++;
      return 'private';
    }

    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (opt, handler) {
          requests++;
          handler.reject(DioException(requestOptions: opt));
        },
      ),
    );
    const invalid = 'http://api.example.test';
    final solver = MathSolverService(
      baseUrl: invalid,
      isPro: () => true,
      accessToken: token,
      dio: dio,
    );
    await expectLater(solver.solve('x=2'), throwsStateError);
    expect(reads, 0);
    expect(requests, 0);
  });
}
