import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/api/ai_tutor_service.dart';

void main() {
  test(
    'generates validated flashcards with the authenticated note context',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      RequestOptions? request;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            request = options;
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'flashcards': [
                    {
                      'front': 'What is ATP?',
                      'back': 'The cell’s energy currency.',
                    },
                    {
                      'front': 'Where is ATP made?',
                      'back': 'Primarily in mitochondria.',
                    },
                    {
                      'front': 'What process makes ATP?',
                      'back': 'Cellular respiration.',
                    },
                    {'front': 'What uses ATP?', 'back': 'Cellular work.'},
                    {
                      'front': 'What releases energy?',
                      'back': 'ATP hydrolysis.',
                    },
                    {'front': 'What stores energy?', 'back': 'ATP bonds.'},
                  ],
                  'remaining_free_queries': 4,
                },
              ),
            );
          },
        ),
      );
      final service = AiTutorService(
        baseUrl: 'https://api.example.test/',
        accessToken: () => 'session-token',
        dio: dio,
      );

      final result = await service.generateFlashcards(
        context: 'Cellular respiration makes ATP.',
        title: 'Biology',
      );

      expect(request?.path, 'https://api.example.test/ai/ask');
      expect(request?.headers['Authorization'], 'Bearer session-token');
      expect(request?.followRedirects, isFalse);
      expect(request?.data['mode'], 'flashcards');
      expect(result.flashcards, hasLength(6));
      expect(result.flashcards.first.front, 'What is ATP?');
      expect(result.remainingFreeQueries, 4);
    },
  );
}
