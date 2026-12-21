import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'features/auth/data/secure_supabase_storage.dart';
import 'features/auth/providers/auth_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(isOptional: true);

  SupabaseClient? client;
  const requiredConfig = ['SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY'];
  if (dotenv.isEveryDefined(requiredConfig)) {
    try {
      await Supabase.initialize(
        url: dotenv.env['SUPABASE_URL']!,
        publishableKey: dotenv.env['SUPABASE_PUBLISHABLE_KEY']!,
        authOptions: FlutterAuthClientOptions(
          localStorage: SecureSupabaseStorage(),
        ),
      );
      client = Supabase.instance.client;
    } on Object {
      debugPrint('Supabase account access could not be initialized.');
    }
  }

  runApp(
    ProviderScope(
      overrides: [supabaseClientProvider.overrideWithValue(client)],
      child: const SwordNoteApp(),
    ),
  );
}
