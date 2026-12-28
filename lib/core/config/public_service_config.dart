import 'dart:convert';

/// Optional client-side URLs never receive tokens or notebook data unless
/// explicitly configured as HTTPS. Reject credentials, query and fragment
/// components because service routes are appended to this base URL.
String? secureServiceBaseUrl(String? configured) {
  final value = configured?.trim();
  if (value == null || value.isEmpty) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.authority.contains('@') ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  return uri.toString().replaceFirst(RegExp(r'/+$'), '');
}

/// This checks the type of a configuration key, not the validity of an
/// authenticated token. Never ship privileged service-role or secret keys.
bool isPublicSupabaseKey(String? configured) {
  final key = configured?.trim() ?? '';
  if (key.startsWith('sb_publishable_') &&
      key.length > 'sb_publishable_'.length) {
    return true;
  }
  final parts = key.split('.');
  if (parts.length != 3 || parts.any((p) => p.isEmpty)) return false;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return payload is Map && payload['role'] == 'anon';
  } on Object {
    return false;
  }
}
