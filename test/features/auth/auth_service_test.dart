import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/data/auth_service.dart';
import 'package:swordnote/features/auth/domain/authentication_adapter.dart';

void main() {
  test('retryable refresh failure retains only SDK current local user; fatal errors and sign-out remain visible', () async {
    final events = StreamController<AuthState>();
    const alice = AuthenticatedUser(
      id: 'alice',
      appMetadata: {},
    );
    AuthenticatedUser? current = alice;
    final observed = <String?>[], errors = <Object>[];
    final done = Completer<void>();
    final subscription = localUserChanges(events.stream, () => current).listen(
      (u) => observed.add(u?.id),
      onError: (Object e) => errors.add(e),
      onDone: done.complete,
    );
    // Initial current user is not replaced by a stale event payload.
    await Future<void>.delayed(Duration.zero);
    events.add(const AuthState(AuthChangeEvent.initialSession, null));
    await Future<void>.delayed(Duration.zero);
    events.addError(AuthRetryableFetchException(message: 'offline'));
    await Future<void>.delayed(Duration.zero);
    expect(observed, ['alice', 'alice', 'alice']);
    expect(errors, isEmpty);
    events.addError(const AuthException('invalid session'));
    await Future<void>.delayed(Duration.zero);
    expect(errors.single, isA<AuthException>());
    current = null;
    events.add(const AuthState(AuthChangeEvent.signedOut, null));
    events.addError(AuthRetryableFetchException(message: 'still offline'));
    await events.close();
    await done.future;
    expect(observed, ['alice', 'alice', 'alice', null, null]);
    await subscription.cancel();
  });

  test('unconfigured auth does not silently accept sign-in', () async {
    const service = AuthService(null);

    expect(service.isConfigured, isFalse);
    await expectLater(
      service.signIn(email: 'student@example.com', password: 'password123'),
      throwsA(isA<AuthNotConfiguredException>()),
    );
  });

  test(
    'unconfigured auth rejects account creation and Google sign-in',
    () async {
      const service = AuthService(null);

      await expectLater(
        service.createAccount(
          email: 'student@example.com',
          password: 'password123',
        ),
        throwsA(isA<AuthNotConfiguredException>()),
      );
      await expectLater(
        service.signInWithGoogle(),
        throwsA(isA<AuthNotConfiguredException>()),
      );
    },
  );
}
