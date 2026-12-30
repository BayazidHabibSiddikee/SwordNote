import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/config/public_service_config.dart';

class MathpixNotConfiguredException implements Exception {
  const MathpixNotConfiguredException();

  @override
  String toString() => 'Math recognition service is not configured.';
}

class MathpixProRequiredException implements Exception {
  const MathpixProRequiredException();

  @override
  String toString() => 'Mathpix recognition requires a Pro subscription.';
}

class MathpixSignInRequiredException implements Exception {
  const MathpixSignInRequiredException();

  @override
  String toString() => 'Sign in before using cloud math recognition.';
}

/// Calls SwordNote's authenticated server proxy. Mathpix credentials stay server-side.
class MathpixService {
  MathpixService({
    required String? proxyBaseUrl,
    required bool Function() isPro,
    required String? Function() accessToken,
    Dio? dio,
  }) : _proxyBaseUrl = secureServiceBaseUrl(proxyBaseUrl),
       _isPro = isPro,
       _accessToken = accessToken,
       _dio = dio ?? Dio();

  final String? _proxyBaseUrl;
  final bool Function() _isPro;
  final String? Function() _accessToken;
  final Dio _dio;

  bool get isConfigured {
    final proxyBaseUrl = _proxyBaseUrl;
    return proxyBaseUrl != null && proxyBaseUrl.isNotEmpty;
  }

  Future<String> recognizeImage(Uint8List image) async {
    if (!_isPro()) throw const MathpixProRequiredException();
    final baseUrl = _proxyBaseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw const MathpixNotConfiguredException();
    }
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw const MathpixSignInRequiredException();
    }
    if (image.isEmpty) {
      throw ArgumentError.value(image, 'image', 'Image cannot be empty.');
    }

    final response = await _dio.post<Map<String, dynamic>>(
      '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/math/recognize',
      data: {'image_base64': base64Encode(image)},
      options: Options(
        followRedirects: false,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
        receiveTimeout: const Duration(seconds: 45),
        sendTimeout: const Duration(seconds: 20),
      ),
    );
    final latex = response.data?['latex'];
    if (latex is! String || latex.trim().isEmpty) {
      throw const FormatException(
        'Math recognition response did not include LaTeX.',
      );
    }
    return latex.trim();
  }

  Future<String> recognizeMoleculeImage(Uint8List image) async {
    if (!_isPro()) throw const MathpixProRequiredException();
    final baseUrl = _proxyBaseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw const MathpixNotConfiguredException();
    }
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw const MathpixSignInRequiredException();
    }
    if (image.isEmpty) {
      throw ArgumentError.value(image, 'image', 'Image cannot be empty.');
    }
    final response = await _dio.post<Map<String, dynamic>>(
      '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/chemistry/recognize',
      data: {'image_base64': base64Encode(image)},
      options: Options(
        followRedirects: false,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
        receiveTimeout: const Duration(seconds: 45),
        sendTimeout: const Duration(seconds: 20),
      ),
    );
    final smiles = response.data?['smiles'];
    if (smiles is! String || smiles.trim().isEmpty) {
      throw const FormatException(
        'Molecule recognition response did not include SMILES.',
      );
    }
    return smiles.trim();
  }
}
