import 'package:dio/dio.dart';

import '../../core/config/public_service_config.dart';

class MathSolverService {
  MathSolverService({
    required String? baseUrl,
    required bool Function() isPro,
    required String? Function() accessToken,
    Dio? dio,
  }) : _baseUrl = secureServiceBaseUrl(baseUrl),
       _isPro = isPro,
       _accessToken = accessToken,
       _dio = dio ?? Dio();

  final String? _baseUrl;
  final bool Function() _isPro;
  final String? Function() _accessToken;
  final Dio _dio;

  bool get isConfigured {
    final baseUrl = _baseUrl;
    return baseUrl != null && baseUrl.isNotEmpty;
  }

  Future<String> solve(String equation) async {
    if (!_isPro()) throw StateError('Equation solving requires Pro.');
    final baseUrl = _baseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw StateError('Equation solving is not configured.');
    }
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw StateError('Sign in before solving equations.');
    }
    if (equation.trim().isEmpty) {
      throw ArgumentError.value(
        equation,
        'equation',
        'Equation cannot be empty.',
      );
    }
    final response = await _dio.post<Map<String, dynamic>>(
      '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/math/solve',
      data: {'equation': equation.trim()},
      options: Options(
        followRedirects: false,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 10),
      ),
    );
    final result = response.data?['result'];
    if (result is! String || result.trim().isEmpty) {
      throw const FormatException('Equation solver returned no result.');
    }
    return result.trim();
  }
}
