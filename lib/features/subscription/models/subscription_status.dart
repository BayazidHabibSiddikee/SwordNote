import '../../auth/domain/authentication_adapter.dart';

class SubscriptionStatus {
  const SubscriptionStatus({
    required this.isPro,
    this.expiresAt,
  });

  const SubscriptionStatus.free()
    : isPro = false,
      expiresAt = null;

  final bool isPro;
  final DateTime? expiresAt;

  factory SubscriptionStatus.fromUser(
    AuthenticatedUser? user, {
    DateTime? now,
  }) {
    if (user == null) return const SubscriptionStatus.free();

    // app_metadata is controlled by Supabase/server code; user_metadata is editable.
    final metadata = user.appMetadata;
    final tier = metadata['subscription_tier'];
    final rawExpiry = metadata['subscription_expires_at'];
    final expiresAt = rawExpiry is String ? DateTime.tryParse(rawExpiry) : null;
    final isPro =
        tier == 'pro' &&
        (expiresAt == null || expiresAt.isAfter(now ?? DateTime.now().toUtc()));
    return SubscriptionStatus(
      isPro: isPro,
      expiresAt: expiresAt,
    );
  }
}
