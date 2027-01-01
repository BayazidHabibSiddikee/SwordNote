import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/auth/presentation/hall_session_panel.dart';
import 'package:swordnote/providers/model_providers.dart';

import '../../archive/presentation/archive_screen.dart';
import 'handwriting_diagnostics_screen.dart';
import 'ink_training_screen.dart';
import 'ink_baseline_screen.dart';
import 'math_ocr_benchmark_screen.dart';

class StudentSettingsScreen extends ConsumerStatefulWidget {
  const StudentSettingsScreen({super.key});
  @override
  ConsumerState<StudentSettingsScreen> createState() =>
      _StudentSettingsScreenState();
}

class _StudentSettingsScreenState extends ConsumerState<StudentSettingsScreen> {
  bool? _ready;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final ready = await ref.read(modelServiceProvider).isModelReady();
      if (mounted) setState(() => _ready = ready);
    } catch (_) {
      if (mounted)
        setState(() {
          _ready = false;
          _error = 'Could not check the handwriting model.';
        });
    }
  }

  Future<void> _setup() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ready = await ref.read(modelServiceProvider).load();
      if (!mounted) return;
      setState(() {
        _ready = ready;
        if (!ready) _error = 'The model could not be downloaded. Check your connection and try again.';
      });
    } catch (_) {
      if (mounted)
        setState(
          () =>
              _error = 'Handwriting setup is unavailable. Try again on Wi-Fi.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountAvailable = ref.watch(supabaseClientProvider) != null;
    final nativeInkAvailable = PlatformCapabilities.current().nativeDigitalInk;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Your workspace',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Core notes and supported visualizations work locally, without signing in.',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Handwriting model',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    !nativeInkAvailable
                        ? PlatformCapabilities.current().handwritingFallback
                        : _ready == true
                        ? 'English model ready for offline recognition'
                        : _ready == null
                        ? 'Checking model…'
                        : 'Download the English model once. Use Wi-Fi; recognition then runs locally.',
                    style: TextStyle(
                      color: _ready == true ? AppTheme.success : AppTheme.muted,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (nativeInkAvailable && _ready != true) ...[
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy || _ready == null ? null : _setup,
                      child: Text(
                        _busy ? 'Downloading…' : 'Set up handwriting',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const ValueKey('open-math-ocr-benchmark'),
              leading: const Icon(Icons.calculate_outlined),
              title: const Text('Math OCR · built in'),
              subtitle: const Text(
                'Test the offline model on six simple equations. No raw handwriting is saved or sent.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MathOcrBenchmarkScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ExpansionTile(
              key: const ValueKey('recognition-lab-tools'),
              leading: const Icon(Icons.tune),
              title: const Text('Recognition lab'),
              subtitle: const Text('Optional diagnostics and research tools'),
              children: [
                ListTile(
                  title: const Text('Handwriting diagnostics'),
                  subtitle: const Text(
                    'Test the local recognizer without changing notes.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HandwritingDiagnosticsScreen(),
                    ),
                  ),
                ),
                ListTile(
                  key: const ValueKey('open-ink-training'),
                  title: const Text('Private handwriting samples'),
                  subtitle: const Text(
                    'Optional adult volunteer collection for future research.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const InkTrainingScreen(),
                    ),
                  ),
                ),
                ListTile(
                  key: const ValueKey('open-ink-baseline'),
                  title: const Text('Private ink baseline'),
                  subtitle: const Text(
                    'Measure English and Bangla practice samples offline.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const InkBaselineScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: Column(
              children: [
                ListTile(
                  title: Text('Appearance'),
                  subtitle: Text(
                    'Dark study space; canvas colors are unchanged.',
                  ),
                ),
                Divider(height: 1),
                ListTile(
                  title: Text('Motion'),
                  subtitle: Text('Follows device accessibility preferences.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                const ListTile(
                  title: Text('Notes'),
                  subtitle: Text('Saved locally on this device.'),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Backup & restore'),
                  subtitle: const Text(
                    'Keep a portable copy of your study work.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ArchiveScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Account access'),
                  subtitle: Text(
                    accountAvailable
                        ? 'Optional sign-in and account services'
                        : 'Not configured; local features remain available.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pushNamed('/account'),
                ),
                const HallSessionPanel(),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: 'SwordNote'),
            child: const Text('Open-source licenses'),
          ),
        ],
      ),
    );
  }
}
