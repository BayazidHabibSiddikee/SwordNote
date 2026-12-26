import 'package:dio/dio.dart';

import '../../../core/config/public_service_config.dart';

class BillingNotConfiguredException implements Exception {
  const BillingNotConfiguredException();

  @override
  String toString() => 'Subscription checkout is not configured yet.';
}

class BillingSignInRequiredException implements Exception {
  const BillingSignInRequiredException();

  @override
  String toString() => 'Sign in before opening subscription billing.';
}

class BillingService {
  BillingService({
    required String? baseUrl,
    required String? Function() accessToken,
  }) : _baseUrl = secureServiceBaseUrl(baseUrl),
       _accessToken = accessToken;

  final String? _baseUrl;
  final String? Function() _accessToken;
  final Dio _dio = Dio();

  Future<Uri> createCheckout() => _createSession('billing/checkout');

  Future<Uri> createPortal() => _createSession('billing/portal');

  Future<Uri> _createSession(String path) async {
    final baseUrl = _baseUrl;
    if (baseUrl == null || baseUrl.isEmpty) {
      throw const BillingNotConfiguredException();
    }
    final token = _accessToken();
    if (token == null || token.isEmpty) {
      throw const BillingSignInRequiredException();
    }
    final response = await _dio.post<Map<String, dynamic>>(
      '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/$path',
      options: Options(
        followRedirects: false,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    final rawUrl = response.data?['url'];
    final url = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    if (url == null ||
        url.scheme != 'https' ||
        !const {
          'checkout.stripe.com',
          'billing.stripe.com',
        }.contains(url.host)) {
      throw const FormatException('Billing service returned an invalid URL.');
    }
    return url;
  }
}
