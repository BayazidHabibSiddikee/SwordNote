import 'package:shared_preferences/shared_preferences.dart';

abstract interface class OnboardingRepository {
  Future<bool> hasCompletedIntro();
  Future<void> markIntroComplete();
}

class SharedPreferencesOnboardingRepository implements OnboardingRepository {
  SharedPreferencesOnboardingRepository(this._preferences);

  static const _completionKey = 'swordnote_onboarding_complete';
  final SharedPreferences _preferences;

  @override
  Future<bool> hasCompletedIntro() async =>
      _preferences.getBool(_completionKey) ?? false;

  @override
  Future<void> markIntroComplete() async {
    await _preferences.setBool(_completionKey, true);
  }
}
