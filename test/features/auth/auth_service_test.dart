import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/auth/data/auth_service.dart';

void main() {
  test('unconfigured auth does not silently accept sign-in', () async {
    const service = AuthService(null);

    expect(service.isConfigured, isFalse);
    await expectLater(
      service.signIn(email: 'student@example.com', password: 'password123'),
      throwsA(isA<AuthNotConfiguredException>()),
    );
  });

  test(
    'unconfigured auth rejects account creation and Google sign-in',
    () async {
      const service = AuthService(null);

      await expectLater(
        service.createAccount(
          email: 'student@example.com',
          password: 'password123',
        ),
        throwsA(isA<AuthNotConfiguredException>()),
      );
      await expectLater(
        service.signInWithGoogle(),
        throwsA(isA<AuthNotConfiguredException>()),
      );
    },
  );
}
