import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/subscription/data/billing_service.dart';
import 'package:swordnote/services/api/ai_tutor_service.dart';
import 'package:swordnote/services/api/math_solver_service.dart';

void main() {
  test('optional cloud services fail closed before accessing bearer tokens for insecure config', () async {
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
    final tutor = AiTutorService(
      baseUrl: invalid,
      accessToken: token,
      dio: dio,
    );
    final billing = BillingService(baseUrl: invalid, accessToken: token);
    await expectLater(solver.solve('x=2'), throwsStateError);
    await expectLater(
      tutor.ask(question: 'What is weight?', context: 'Physics', title: 'Note'),
      throwsStateError,
    );
    await expectLater(
      tutor.generateFlashcards(context: 'Physics', title: 'Note'),
      throwsStateError,
    );
    await expectLater(
      billing.createCheckout(),
      throwsA(isA<BillingNotConfiguredException>()),
    );
    await expectLater(
      billing.createPortal(),
      throwsA(isA<BillingNotConfiguredException>()),
    );
    expect(reads, 0);
    expect(requests, 0);
  });
}
