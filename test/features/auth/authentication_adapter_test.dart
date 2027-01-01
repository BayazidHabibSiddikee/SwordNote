import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/auth/data/auth_service.dart';
import 'package:swordnote/features/auth/domain/authentication_adapter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';

void main() {
  test(
    'unconfigured authentication adapter stays offline and fails closed',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final adapter = container.read(authServiceProvider);
      expect(adapter, isA<AuthenticationAdapter>());
      expect(adapter, isA<AuthService>());
      expect(adapter.isConfigured, isFalse);
      expect(adapter.currentUser, isNull);
      await expectLater(adapter.userChanges.first, completion(isNull));
      expect(
        () => adapter.signOut(),
        throwsA(isA<AuthNotConfiguredException>()),
      );
    },
  );
}
