import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// An owner-only pilot, hidden from every standard build. This flag only
/// exposes navigation; it never grants account access or product entitlements.
final swordHallTrialEnabledProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment(
    'SWORDHALL_ACCOUNT_TRIAL',
    defaultValue: false,
  ),
);

// Keep the destination fixed. In particular, do not accept a deep link,
// notebook ID, legacy user ID, email, token, or return URL from the app.
final Uri swordHallTrialUri = Uri.parse(
  'https://hall-note-staging.swordhall.tech/client/note',
);

typedef SwordHallTrialLauncher = Future<bool> Function(Uri);

final swordHallTrialLauncherProvider = Provider<SwordHallTrialLauncher>(
  (ref) => (uri) {
    if (uri != swordHallTrialUri) return Future<bool>.value(false);
    return launchUrl(
      swordHallTrialUri,
      mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  },
);

/// The hosted page verifies its own identity. The app does not receive or
/// infer a verified identity from browser navigation, and never links accounts.
class SwordHallAccountTrial extends ConsumerStatefulWidget {
  const SwordHallAccountTrial({super.key});

  @override
  ConsumerState<SwordHallAccountTrial> createState() =>
      _SwordHallAccountTrialState();
}

class _SwordHallAccountTrialState
    extends ConsumerState<SwordHallAccountTrial> {
  bool _opening = false;
  String? _notice;

  Future<void> _open() async {
    if (_opening || !ref.read(swordHallTrialEnabledProvider)) return;
    setState(() {
      _opening = true;
      _notice = null;
    });

    try {
      // Invoke without an intervening await, preserving the web user gesture.
      final opened = await ref.read(swordHallTrialLauncherProvider)(
        swordHallTrialUri,
      );
      if (!mounted) return;
      setState(() {
        _notice = opened
            ? 'Browser requested. If nothing opens, allow pop-ups and retry.'
            : 'Could not open the browser. Please try again.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _notice = 'Could not open the browser. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(swordHallTrialEnabledProvider)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Sword Hall account trial',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Private testers only. Verify Google identity separately. '
                'This does not change your SwordNote sign-in or saved notes.',
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const ValueKey('open-swordhall-account-trial'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: _opening ? null : _open,
                child: Text(
                  _opening ? 'Opening…' : 'Open private account trial',
                  textAlign: TextAlign.center,
                ),
              ),
              if (_notice != null) ...[
                const SizedBox(height: 8),
                Semantics(liveRegion: true, child: Text(_notice!)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
