import 'package:supabase_flutter/supabase_flutter.dart';

/// Optional account operations used by the UI without initializing a backend.
/// The local notebook remains independent when no authentication adapter is
/// configured.
abstract interface class AuthenticationAdapter {
  bool get isConfigured;
  Stream<User?> get userChanges;

  Future<bool> createAccount({required String email, required String password});
  Future<void> signIn({required String email, required String password});
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> refreshSession();
}
