import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app.dart';
import '../../features/auth/data/secure_supabase_storage.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/onboarding/data/onboarding_repository.dart';
import '../../features/onboarding/providers/onboarding_providers.dart';
import '../../features/subscription/data/query_budget_repository.dart';
import '../../features/subscription/providers/subscription_providers.dart';
import '../config/public_service_config.dart';
import '../theme/theme.dart';

const _publicBuildConfiguration = {
  'SUPABASE_URL': String.fromEnvironment('SUPABASE_URL'),
  'SUPABASE_PUBLISHABLE_KEY': String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  ),
  'SWORDNOTE_API_BASE_URL': String.fromEnvironment('SWORDNOTE_API_BASE_URL'),
  'SWORDNOTE_CAD_BASE_URL': String.fromEnvironment('SWORDNOTE_CAD_BASE_URL'),
  'DESMOS_API_KEY': String.fromEnvironment('DESMOS_API_KEY'),
};

Future<String> _readConfig() async => _publicBuildConfiguration.entries
    .map(
      (entry) =>
          '${entry.key}=${entry.value.replaceAll(RegExp(r'[\r\n]'), '')}',
    )
    .join('\n');

Future<SupabaseClient?> _initializeAccount(String url, String publicKey) async {
  await Supabase.initialize(
    url: url,
    publishableKey: publicKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSupabaseStorage(),
    ),
  );
  return Supabase.instance.client;
}

class StartupDependencies {
  const StartupDependencies(this.preferences, this.client);
  final SharedPreferences preferences;
  final SupabaseClient? client;

  Widget app() => ProviderScope(
    overrides: [
      supabaseClientProvider.overrideWithValue(client),
      queryBudgetRepositoryProvider.overrideWithValue(
        QueryBudgetRepository(preferences),
      ),
      onboardingRepositoryProvider.overrideWithValue(
        SharedPreferencesOnboardingRepository(preferences),
      ),
    ],
    child: const SwordNoteApp(),
  );
}

class StartupSettingsException implements Exception {
  const StartupSettingsException();
}

/// The production bootstrap has bounded waits and no destructive fallback.
/// Tests can inject real delayed/failed dependency calls without replacing the
/// onboarding/home widget tree with a stub.
class StartupLoader {
  const StartupLoader({
    this.loadPreferences = SharedPreferences.getInstance,
    this.readConfig = _readConfig,
    this.initializeAccount = _initializeAccount,
    this.settingsTimeout = const Duration(seconds: 8),
    this.configTimeout = const Duration(seconds: 3),
    this.accountTimeout = const Duration(seconds: 8),
  });

  final Future<SharedPreferences> Function() loadPreferences;
  final Future<String> Function() readConfig;
  final Future<SupabaseClient?> Function(String, String) initializeAccount;
  final Duration settingsTimeout, configTimeout, accountTimeout;

  Future<StartupDependencies> load() async {
    final SharedPreferences preferences;
    try {
      preferences = await loadPreferences().timeout(settingsTimeout);
    } on Object {
      // Do not fabricate preferences, wipe user data, or pretend sign-in.
      debugPrint('SwordNote startup: local settings unavailable.');
      throw const StartupSettingsException();
    }

    try {
      // Read the bytes first. A late completion after timeout must not change
      // global dotenv or enable optional services after the offline app opens.
      final text = await readConfig().timeout(configTimeout);
      dotenv.loadFromString(envString: text, isOptional: true);
    } on Object {
      dotenv.loadFromString(isOptional: true);
      debugPrint('SwordNote startup: optional configuration unavailable.');
    }

    SupabaseClient? client;
    final url = secureServiceBaseUrl(dotenv.env['SUPABASE_URL']);
    final key = dotenv.env['SUPABASE_PUBLISHABLE_KEY']?.trim();
    if (url != null && isPublicSupabaseKey(key)) {
      try {
        client = await initializeAccount(url, key!).timeout(accountTimeout);
      } on Object {
        // Only the returned, timely SDK client is passed to Riverpod.
        // A late SDK completion cannot switch this offline app to signed-in.
        debugPrint('SwordNote startup: optional account access unavailable.');
      }
    }
    return StartupDependencies(preferences, client);
  }
}

/// Draw a Flutter frame *before* waiting for a platform plugin. If a required
/// startup dependency fails, show a usable diagnostic/retry page instead of
/// leaving the native Android splash visible forever.
class SwordNoteStartup extends StatefulWidget {
  const SwordNoteStartup({super.key, this.loader = const StartupLoader()});
  final StartupLoader loader;

  @override
  State<SwordNoteStartup> createState() => _SwordNoteStartupState();
}

class _SwordNoteStartupState extends State<SwordNoteStartup> {
  Widget? _readyApp;
  bool _failed = false;
  bool _starting = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        debugPrint('SwordNote startup: Flutter first-frame callback.');
        _start();
      }
    });
  }

  Future<void> _start() async {
    try {
      final dependencies = await widget.loader.load();
      if (!mounted) return;
      setState(() {
        _readyApp = dependencies.app();
        _starting = false;
      });
      debugPrint('SwordNote startup: app dependencies ready.');
    } on Object {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _starting = false;
      });
    }
  }

  void _retry() {
    if (_starting) return;
    setState(() {
      _failed = false;
      _starting = true;
    });
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _readyApp;
    if (ready != null) return ready;
    final theme = AppTheme.studentTheme();
    return MaterialApp(
      title: 'SwordNote',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.menu_book_outlined, size: 48),
                    const SizedBox(height: 20),
                    Text(
                      _failed
                          ? 'Could not open local settings'
                          : 'Opening SwordNote',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _failed
                          ? 'Your notebooks have not been erased. Retry, or close and reopen the app. Do not clear app data.'
                          : 'Preparing your private study workspace.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (_failed)
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Retry startup'),
                      )
                    else
                      const CircularProgressIndicator(
                        semanticsLabel: 'Opening SwordNote',
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
