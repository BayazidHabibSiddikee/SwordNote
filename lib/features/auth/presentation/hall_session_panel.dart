import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const hallNoteOrigin = 'https://hall-note-staging.swordhall.tech';
final hallNoteLogin = Uri.parse('$hallNoteOrigin/client/note/session');

bool hallNoteEnabled({
  required bool flag,
  required bool web,
  required Uri uri,
}) =>
    flag &&
    web &&
    uri.scheme == 'https' &&
    uri.hasAuthority &&
    uri.host == 'hall-note-staging.swordhall.tech' &&
    uri.port == 443 &&
    uri.userInfo.isEmpty;

enum HallSessionState { connected, signedOut, restricted, unavailable }

HallSessionState parseHallStatus(
  int? status,
  Object? body, {
  bool logout = false,
}) {
  if (body is! Map) return HallSessionState.unavailable;
  if (logout) {
    return status == 200 && body['status'] == 'signed-out'
        ? HallSessionState.signedOut
        : HallSessionState.unavailable;
  }
  if (status == 401 && body['status'] == 'signed-out') {
    return HallSessionState.signedOut;
  }
  if (status == 403 && body['status'] == 'restricted') {
    return HallSessionState.restricted;
  }
  if (status == 200 &&
      body['status'] == 'connected' &&
      body['productId'] == 'swordnote' &&
      const ['free', 'hall-pass'].contains(body['plan'])) {
    return HallSessionState.connected;
  }
  return HallSessionState.unavailable;
}

class HallSessionPanel extends StatefulWidget {
  const HallSessionPanel({super.key});
  @override
  State<HallSessionPanel> createState() => _HallSessionPanelState();
}

class _HallSessionPanelState extends State<HallSessionPanel>
    with WidgetsBindingObserver {
  bool get _enabled => hallNoteEnabled(
    flag: const bool.fromEnvironment('SWORDHALL_PRODUCT_SESSION'),
    web: kIsWeb,
    uri: Uri.base,
  );
  HallSessionState _state = HallSessionState.unavailable;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_enabled) {
      WidgetsBinding.instance.addObserver(this);
      _request(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_enabled && state == AppLifecycleState.resumed) _request(false);
  }

  @override
  void dispose() {
    if (_enabled) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _request(bool logout) async {
    if (!_enabled || _busy) return;
    setState(() => _busy = true);
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    var state = HallSessionState.unavailable;
    try {
      final result = await dio.post<Object?>(
        '$hallNoteOrigin/api/hall-session/${logout ? 'logout' : 'status'}',
        data: '{}',
        options: Options(
          contentType: Headers.jsonContentType,
          responseType: ResponseType.json,
          validateStatus: (_) => true,
          followRedirects: false,
          headers: {'Cache-Control': 'no-store'},
        ),
      );
      final type = result.headers.value(Headers.contentTypeHeader) ?? '';
      if (type.toLowerCase().split(';').first.trim() == 'application/json') {
        state = parseHallStatus(result.statusCode, result.data, logout: logout);
      }
    } catch (_) {
      // Network failure is not sign-out, and grants no access.
    } finally {
      dio.close(force: true);
      if (mounted) {
        setState(() {
          _state = state;
          _busy = false;
        });
      }
    }
  }

  Future<void> _open() async {
    if (!_enabled || _busy) return;
    setState(() => _busy = true);
    try {
      // New tab preserves unsaved study work. No credentials, return URL,
      // or old account identifiers are sent; the server owns the login.
      final opened = await launchUrl(
        hallNoteLogin,
        webOnlyWindowName: '_blank',
      );
      if (!opened && mounted) {
        setState(() => _state = HallSessionState.unavailable);
      }
    } catch (_) {
      if (mounted) setState(() => _state = HallSessionState.unavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    final status = switch (_state) {
      HallSessionState.connected => 'Connected · access verified',
      HallSessionState.signedOut => 'Sign in to your Sword Hall account.',
      HallSessionState.restricted =>
        'Account access restricted. Local notes remain available.',
      HallSessionState.unavailable =>
        'Could not verify access. Local notes remain available.',
    };
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sword Hall account',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(_busy ? 'Checking…' : status),
          ),
          const SizedBox(height: 8),
          if (_state == HallSessionState.signedOut ||
              _state == HallSessionState.unavailable)
            OutlinedButton(
              onPressed: _busy ? null : _open,
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Continue with Google'),
            ),
          OutlinedButton(
            onPressed: _busy ? null : () => _request(false),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Check access'),
          ),
          if (_state != HallSessionState.signedOut)
            OutlinedButton(
              onPressed: _busy ? null : () => _request(true),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Sign out of Sword Hall'),
            ),
          const Text(
            'Private preview. Existing notebooks and sign-in remain separate. No purchases.',
          ),
        ],
      ),
    );
  }
}
