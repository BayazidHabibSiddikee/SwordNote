import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/subscription/data/billing_service.dart';

void main() {
  test('fails closed when the backend URL is not configured', () {
    final billing = BillingService(baseUrl: null, accessToken: () => 'token');
    expect(
      billing.createCheckout(),
      throwsA(isA<BillingNotConfiguredException>()),
    );
  });

  test('requires a signed-in Supabase session before requesting billing', () {
    final billing = BillingService(
      baseUrl: 'https://api.example.test',
      accessToken: () => null,
    );
    expect(
      billing.createPortal(),
      throwsA(isA<BillingSignInRequiredException>()),
    );
  });
}
