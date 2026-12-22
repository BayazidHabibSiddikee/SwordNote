import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/onboarding_repository.dart';

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) =>
      throw StateError('Override onboardingRepositoryProvider at startup.'),
);

final onboardingCompletedProvider = FutureProvider<bool>(
  (ref) => ref.watch(onboardingRepositoryProvider).hasCompletedIntro(),
);
