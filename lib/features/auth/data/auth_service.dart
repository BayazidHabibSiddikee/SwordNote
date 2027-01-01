import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/authentication_adapter.dart';

class AuthNotConfiguredException implements Exception {
  const AuthNotConfiguredException();

  @override
  String toString() => 'Supabase account access is not configured.';
}

class AuthService implements AuthenticationAdapter {
  const AuthService(this._client);

  static const redirectUrl = 'com.swordnote.swordnote://auth-callback';

  final SupabaseClient? _client;

  @override
  bool get isConfigured => _client != null;

  @override
  AuthenticatedUser? get currentUser =>
      _toAuthenticatedUser(_client?.auth.currentUser);

  @override
  Stream<AuthenticatedUser?> get userChanges async* {
    final client = _client;
    if (client == null) {
      yield null;
      return;
    }
    yield* localUserChanges(
      client.auth.onAuthStateChange,
      () => _toAuthenticatedUser(client.auth.currentUser),
    );
  }

  @override
  Future<bool> createAccount({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    final response = await client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: redirectUrl,
    );
    return response.session != null;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _requireClient().auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> signInWithGoogle() async {
    await _requireClient().auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectUrl,
    );
  }

  @override
  Future<void> signOut() => _requireClient().auth.signOut();

  @override
  Future<void> refreshSession() async {
    await _requireClient().auth.refreshSession();
  }

  SupabaseClient _requireClient() =>
      _client ?? (throw const AuthNotConfiguredException());
}

// A refresh network failure is not a sign-out. Preserve only the user's
// current SDK-backed local session, never a separate cached identity.
// A real sign-out/revocation still emits null; other errors fail closed.
// Read currentUser rather than replaying an older event's session payload.
AuthenticatedUser? _toAuthenticatedUser(User? user) => user == null
    ? null
    : AuthenticatedUser(
        id: user.id,
        email: user.email,
        appMetadata: Map.unmodifiable(user.appMetadata),
      );

Stream<AuthenticatedUser?> localUserChanges(
  Stream<AuthState> events,
  AuthenticatedUser? Function() currentUser,
) async* {
  yield currentUser();
  yield* events.transform(
    StreamTransformer<AuthState, AuthenticatedUser?>.fromHandlers(
      handleData: (_, sink) => sink.add(currentUser()),
      handleError: (error, stack, sink) {
        if (error is AuthRetryableFetchException) {
          sink.add(currentUser());
        } else {
          sink.addError(error, stack);
        }
      },
    ),
  );
}
