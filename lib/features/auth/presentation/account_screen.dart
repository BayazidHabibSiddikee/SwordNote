import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_providers.dart';
import '../../subscription/providers/subscription_providers.dart';
import '../../subscription/models/subscription_status.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      final service = ref.read(authServiceProvider);
      if (_createAccount) {
        final signedIn = await service.createAccount(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (!signedIn) {
          setState(() {
            _message =
                'Check your email to confirm your account, then sign in.';
          });
        }
      } else {
        await service.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openBilling({required bool portal}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      final billing = ref.read(billingServiceProvider);
      final url = portal
          ? await billing.createPortal()
          : await billing.createCheckout();
      final launched = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );
      if (!launched)
        throw StateError('Could not open the secure billing page.');
      if (mounted) {
        setState(
          () => _message = portal
              ? 'Billing portal opened. Return here and refresh your plan when finished.'
              : 'Secure checkout opened. Return here and refresh your plan after checkout.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshPlan() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).refreshSession();
      if (mounted) setState(() => _message = 'Subscription status refreshed.');
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(authServiceProvider);
    final auth = ref.watch(authUserProvider);
    final subscription = ref.watch(subscriptionStatusProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: !service.isConfigured
                ? const _ConfigurationNotice()
                : auth.when(
                    loading: () => const CircularProgressIndicator(),
                    error: (error, _) => Text('Could not read account: $error'),
                    data: (user) => user == null
                        ? _authForm()
                        : _signedIn(
                            user.email ?? 'SwordNote user',
                            subscription,
                          ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _authForm() {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _createAccount ? 'Create your account' : 'Sign in to SwordNote',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Your canvas remains available on this device when you are offline.',
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (!email.contains('@') || email.endsWith('@')) {
                return 'Enter a valid email address.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordController,
            obscureText: true,
            autofillHints: _createAccount
                ? const [AutofillHints.newPassword]
                : const [AutofillHints.password],
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
            validator: (value) =>
                (value?.length ?? 0) < 8 ? 'Use at least 8 characters.' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_createAccount ? 'Create account' : 'Sign in'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _signInWithGoogle,
            icon: const Icon(Icons.account_circle_outlined),
            label: const Text('Continue with Google'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _createAccount = !_createAccount;
                    _message = null;
                    _error = null;
                  }),
            child: Text(
              _createAccount
                  ? 'Already have an account? Sign in'
                  : 'New to SwordNote? Create an account',
            ),
          ),
        ],
      ),
    );
  }

  Widget _signedIn(String email, SubscriptionStatus subscription) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.verified_user_outlined, size: 48),
        const SizedBox(height: 12),
        Text(email, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  subscription.isPro ? 'SwordNote Pro' : 'SwordNote Free',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  subscription.isPro
                      ? 'Optional account features are active. Notes, local OCR, graphs, labs, and practice remain available offline.'
                      : 'Notes, local OCR, graphs, labs, and practice are available offline. Optional account features can be configured here.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _openBilling(
                          portal: subscription.hasBillingAccount,
                        ),
                  child: Text(
                    _busy
                        ? 'Please wait…'
                        : subscription.hasBillingAccount
                        ? 'Manage subscription'
                        : 'Upgrade to Pro',
                  ),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : _refreshPlan,
                  child: const Text('Refresh plan status'),
                ),
              ],
            ),
          ),
        ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(_message!, textAlign: TextAlign.center),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => ref.read(authServiceProvider).signOut(),
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}

class _ConfigurationNotice extends StatelessWidget {
  const _ConfigurationNotice();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.cloud_off_outlined, size: 42),
        SizedBox(height: 16),
        Text(
          'Account access is not configured',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        SizedBox(height: 8),
        Text(
          'Account access is disabled until public Supabase build settings are '
          'provided. Your notes continue to work offline.',
        ),
      ],
    );
  }
}
