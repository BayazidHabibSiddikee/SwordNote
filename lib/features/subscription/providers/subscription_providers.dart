import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/providers/auth_providers.dart';
import '../data/query_budget_repository.dart';
import '../models/subscription_status.dart';

final subscriptionStatusProvider = Provider<SubscriptionStatus>((ref) {
  final user = ref.watch(authUserProvider).asData?.value;
  return SubscriptionStatus.fromUser(user);
});

final queryBudgetRepositoryProvider = Provider<QueryBudgetRepository>((ref) {
  throw StateError(
    'Override queryBudgetRepositoryProvider during app startup.',
  );
});

final remainingFreeQueriesProvider = Provider<int>((ref) {
  final user = ref.watch(authUserProvider).asData?.value;
  final status = ref.watch(subscriptionStatusProvider);
  return ref
      .watch(queryBudgetRepositoryProvider)
      .remainingFor(userId: user?.id, isPro: status.isPro);
});

Future<QueryBudgetRepository> createQueryBudgetRepository() async =>
    QueryBudgetRepository(await SharedPreferences.getInstance());
