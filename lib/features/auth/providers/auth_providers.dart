import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_service.dart';
import '../domain/authentication_adapter.dart';

final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);

final authServiceProvider = Provider<AuthenticationAdapter>(
  (ref) => AuthService(ref.watch(supabaseClientProvider)),
);

final authUserProvider = StreamProvider<AuthenticatedUser?>(
  (ref) => ref.watch(authServiceProvider).userChanges,
);
