import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final setup = ref.read(handwritingPreparationProvider);
      unawaited(
        setup.autoPrepare == null ? setup.initialize() : setup.refresh(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(handwritingPreparationProvider);
    final accountAvailable = ref.watch(supabaseClientProvider) != null;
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
          ListenableBuilder(
            listenable: setup,
            builder: (context, _) => Card(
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
                      !setup.supported
                          ? PlatformCapabilities.current().handwritingFallback
                          : setup.ready == true
                          ? 'English model ready for offline recognition'
                          : setup.busy
                          ? 'Preparing English handwriting on Wi-Fi… You can keep studying.'
                          : 'Download the English model once. Recognition then runs locally.',
                      style: TextStyle(
                        color: setup.ready == true
                            ? AppTheme.success
                            : AppTheme.muted,
                      ),
                    ),
                    if (setup.supported) ...[
                      SwitchListTile(
                        key: const ValueKey('auto-handwriting-wifi'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Prepare automatically on Wi-Fi'),
                        subtitle: const Text(
                          'Opt in once. Notes stay usable while the model downloads. Turn off to stop future attempts.',
                        ),
                        value: setup.autoPrepare ?? false,
                        onChanged: !setup.canChangeAutoPrepare
                            ? null
                            : (enabled) =>
                                  unawaited(setup.setAutoPrepare(enabled)),
                      ),
                      if (setup.error != null)
                        Text(
                          setup.error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (setup.ready != true)
                        FilledButton(
                          key: const ValueKey('manual-handwriting-setup'),
                          onPressed: setup.busy
                              ? null
                              : () => unawaited(setup.prepare()),
                          child: Text(
                            setup.busy ? 'Preparing…' : 'Set up handwriting',
                          ),
                        ),
                      TextButton(
                        onPressed: setup.busy
                            ? null
                            : () => unawaited(setup.refresh()),
                        child: const Text('Check model status'),
                      ),
                    ],
                  ],
                ),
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
            child: ListTile(
              title: const Text('Handwriting diagnostics'),
              subtitle: const Text(
                'Test the local recognizer without changing your notes.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HandwritingDiagnosticsScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const ValueKey('open-ink-training'),
              title: const Text('Private handwriting samples'),
              subtitle: const Text(
                'Optional adult volunteer collection for future model research.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const InkTrainingScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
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
