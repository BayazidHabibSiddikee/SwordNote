/// Backend-independent identity exposed to the rest of the application.
class AuthenticatedUser {
  const AuthenticatedUser({
    required this.id,
    this.email,
    this.appMetadata = const {},
  });

  final String id;
  final String? email;

  /// Server-controlled access fields used by optional cloud features.
  final Map<String, dynamic> appMetadata;
}

/// Optional account operations used by the UI without initializing a backend.
/// The local notebook remains independent when no authentication adapter is
/// configured.
abstract interface class AuthenticationAdapter {
  bool get isConfigured;
  AuthenticatedUser? get currentUser;
  Stream<AuthenticatedUser?> get userChanges;

  Future<bool> createAccount({required String email, required String password});
  Future<void> signIn({required String email, required String password});
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> refreshSession();
}
