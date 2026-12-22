import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swordnote/features/onboarding/data/onboarding_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stores intro completion across repository instances', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final firstRepository = SharedPreferencesOnboardingRepository(preferences);

    expect(await firstRepository.hasCompletedIntro(), isFalse);
    await firstRepository.markIntroComplete();

    final reopenedRepository = SharedPreferencesOnboardingRepository(
      await SharedPreferences.getInstance(),
    );
    expect(await reopenedRepository.hasCompletedIntro(), isTrue);
  });
}
