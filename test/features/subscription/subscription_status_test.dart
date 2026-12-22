import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/subscription/models/subscription_status.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('defaults signed out users to free', () {
    expect(SubscriptionStatus.fromUser(null).isPro, isFalse);
  });

  test('recognizes server controlled Pro entitlement and expiry', () {
    final user = User(
      id: 'student',
      appMetadata: {
        'subscription_tier': 'pro',
        'subscription_expires_at': '2027-01-01T00:00:00Z',
      },
      userMetadata: {'subscription_tier': 'free'},
      aud: 'authenticated',
      createdAt: '2026-12-22T00:00:00Z',
    );

    expect(
      SubscriptionStatus.fromUser(user, now: DateTime.utc(2026, 12, 22)).isPro,
      isTrue,
    );
    expect(
      SubscriptionStatus.fromUser(user, now: DateTime.utc(2027, 1, 1)).isPro,
      isFalse,
    );
  });

  test('does not trust editable user metadata for Pro status', () {
    final user = User(
      id: 'student',
      appMetadata: const {},
      userMetadata: {'subscription_tier': 'pro'},
      aud: 'authenticated',
      createdAt: '2026-12-22T00:00:00Z',
    );
    expect(SubscriptionStatus.fromUser(user).isPro, isFalse);
  });

  test('retains billing portal access after the Pro entitlement ends', () {
    final user = User(
      id: 'student',
      appMetadata: {
        'subscription_tier': 'free',
        'stripe_customer_id': 'cus_123',
      },
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-12-22T00:00:00Z',
    );

    final status = SubscriptionStatus.fromUser(user);
    expect(status.isPro, isFalse);
    expect(status.hasBillingAccount, isTrue);
  });
}
