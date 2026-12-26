import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/config/public_service_config.dart';

void main() {
  test('only explicit HTTPS base URLs without credentials or request fragments are accepted', () {
    expect(
      secureServiceBaseUrl(' https://api.example.test/v1/ '),
      'https://api.example.test/v1',
    );
    for (final value in [
      null,
      '',
      'http://10.0.2.2:18765',
      'http://api.example.test',
      'https://',
      'https://user:pass@api.example.test',
      'https://api.example.test/?token=abc',
      'https://api.example.test/#fragment',
    ]) {
      expect(secureServiceBaseUrl(value), isNull, reason: value);
    }
  });
  test('public Supabase configuration rejects privileged and malformed keys', () {
    String jwt(String role) =>
        'header.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.signature';
    expect(isPublicSupabaseKey('sb_publishable_example'), isTrue);
    expect(isPublicSupabaseKey(jwt('anon')), isTrue);
    for (final value in [
      null,
      '',
      'sb_secret_example',
      'sb_publishable_',
      jwt('service_role'),
      jwt('authenticated'),
      'nonsense.token.key',
    ]) {
      expect(isPublicSupabaseKey(value), isFalse);
    }
  });
}
