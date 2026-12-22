import 'package:dio/dio.dart';

class AiTutorAnswer {
  const AiTutorAnswer({required this.text, this.remainingFreeQueries});

  final String text;
  final int? remainingFreeQueries;
}

class AiTutorService {
  AiTutorService({
    required String? baseUrl,
    required String? Function() accessToken,
    Dio? dio,
  }) : _baseUrl = baseUrl?.trim(),
       _accessToken = accessToken,
       _dio = dio ?? Dio();

  final String? _baseUrl;
  final String? Function() _accessToken;
  final Dio _dio;

  Future<AiTutorAnswer> ask({
    required String question,
    required String context,
    required String title,
  }) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw StateError('AI assistant is not configured.');
    }
    final token = _accessToken();
    if (token == null || token.isEmpty)
      throw StateError('Sign in to ask the AI tutor.');
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/ai/ask',
        data: {'question': question, 'context': context, 'note_title': title},
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          contentType: Headers.jsonContentType,
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 15),
        ),
      );
      final answer = response.data?['answer'];
      if (answer is! String || answer.trim().isEmpty) {
        throw const FormatException('AI response did not include an answer.');
      }
      return AiTutorAnswer(
        text: answer.trim(),
        remainingFreeQueries: response.data?['remaining_free_queries'] as int?,
      );
    } on DioException catch (error) {
      final detail = error.response?.data;
      final message = detail is Map<String, dynamic> ? detail['detail'] : null;
      if (message is String && message.isNotEmpty) throw StateError(message);
      rethrow;
    }
  }
}
