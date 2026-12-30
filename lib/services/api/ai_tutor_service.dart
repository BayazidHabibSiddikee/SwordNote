import 'package:dio/dio.dart';

import '../../core/config/public_service_config.dart';

class AiTutorAnswer {
  const AiTutorAnswer({
    this.text,
    this.flashcards = const [],
    this.remainingFreeQueries,
  });

  final String? text;
  final List<AiStudyFlashcard> flashcards;
  final int? remainingFreeQueries;
}

class AiStudyFlashcard {
  const AiStudyFlashcard({required this.front, required this.back});

  final String front;
  final String back;
}

class AiTutorService {
  AiTutorService({
    required String? baseUrl,
    required String? Function() accessToken,
    Dio? dio,
  }) : _baseUrl = secureServiceBaseUrl(baseUrl),
       _accessToken = accessToken,
       _dio = dio ?? Dio();

  final String? _baseUrl;
  final String? Function() _accessToken;
  final Dio _dio;

  bool get isConfigured {
    final baseUrl = _baseUrl;
    return baseUrl != null && baseUrl.isNotEmpty;
  }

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
          followRedirects: false,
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

  Future<AiTutorAnswer> generateFlashcards({
    required String context,
    required String title,
  }) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw StateError('AI assistant is not configured.');
    }
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw StateError('Sign in to generate flashcards.');
    }
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/ai/ask',
        data: {
          'question': '',
          'context': context,
          'note_title': title,
          'mode': 'flashcards',
        },
        options: Options(
          followRedirects: false,
          headers: {'Authorization': 'Bearer $token'},
          contentType: Headers.jsonContentType,
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 15),
        ),
      );
      final rawCards = response.data?['flashcards'];
      if (rawCards is! List) {
        throw const FormatException('AI response did not include flashcards.');
      }
      final cards = <AiStudyFlashcard>[];
      for (final rawCard in rawCards) {
        if (rawCard is! Map<String, dynamic> ||
            rawCard['front'] is! String ||
            rawCard['back'] is! String ||
            (rawCard['front'] as String).trim().isEmpty ||
            (rawCard['back'] as String).trim().isEmpty) {
          throw const FormatException(
            'AI response contained an invalid flashcard.',
          );
        }
        cards.add(
          AiStudyFlashcard(
            front: (rawCard['front'] as String).trim(),
            back: (rawCard['back'] as String).trim(),
          ),
        );
      }
      if (cards.length != 6) {
        throw const FormatException(
          'AI response did not include six flashcards.',
        );
      }
      return AiTutorAnswer(
        flashcards: cards,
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
