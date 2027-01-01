import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/auth/presentation/hall_session_panel.dart';

void main() {
  test('only opted-in exact private web origin is enabled', () {
    bool enabled(String uri, {bool flag = true, bool web = true}) =>
        hallNoteEnabled(flag: flag, web: web, uri: Uri.parse(uri));
    expect(enabled(hallNoteOrigin), isTrue);
    expect(enabled(hallNoteOrigin, flag: false), isFalse);
    expect(enabled(hallNoteOrigin, web: false), isFalse);
    expect(enabled('https://note.swordhall.tech'), isFalse);
    expect(enabled('$hallNoteOrigin.evil.example'), isFalse);
    expect(enabled('http://hall-note-staging.swordhall.tech'), isFalse);
  });
  test('only exact verified SwordNote responses show connected', () {
    final connected = {
      'status': 'connected',
      'productId': 'swordnote',
      'plan': 'free',
    };
    expect(parseHallStatus(200, connected), HallSessionState.connected);
    expect(
      parseHallStatus(200, {...connected, 'productId': 'swordforge'}),
      HallSessionState.unavailable,
    );
    expect(
      parseHallStatus(200, {...connected, 'plan': 'unknown'}),
      HallSessionState.unavailable,
    );
    expect(parseHallStatus(503, connected), HallSessionState.unavailable);
    expect(parseHallStatus(200, '<html>'), HallSessionState.unavailable);
    expect(
      parseHallStatus(403, {'status': 'restricted'}),
      HallSessionState.restricted,
    );
    expect(
      parseHallStatus(401, {'status': 'signed-out'}),
      HallSessionState.signedOut,
    );
    expect(
      parseHallStatus(200, {'status': 'signed-out'}, logout: true),
      HallSessionState.signedOut,
    );
    expect(
      parseHallStatus(503, {'status': 'signed-out'}, logout: true),
      HallSessionState.unavailable,
    );
  });
}
