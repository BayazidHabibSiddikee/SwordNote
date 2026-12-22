import 'package:supabase_flutter/supabase_flutter.dart';

class AuthNotConfiguredException implements Exception {
  const AuthNotConfiguredException();

  @override
  String toString() => 'Supabase account access is not configured.';
}

class AuthService {
  const AuthService(this._client);

  static const redirectUrl = 'com.swordnote.swordnote://auth-callback';

  final SupabaseClient? _client;

  bool get isConfigured => _client != null;

  Stream<User?> get userChanges async* {
    final client = _client;
    if (client == null) {
      yield null;
      return;
    }
    yield client.auth.currentUser;
    yield* client.auth.onAuthStateChange.map((change) => change.session?.user);
  }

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

  Future<void> signIn({required String email, required String password}) async {
    await _requireClient().auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signInWithGoogle() async {
    await _requireClient().auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectUrl,
    );
  }

  Future<void> signOut() => _requireClient().auth.signOut();

  Future<void> refreshSession() async {
    await _requireClient().auth.refreshSession();
  }

  SupabaseClient _requireClient() =>
      _client ?? (throw const AuthNotConfiguredException());
}
