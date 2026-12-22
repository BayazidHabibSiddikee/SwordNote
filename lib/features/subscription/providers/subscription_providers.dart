import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/providers/auth_providers.dart';
import '../../canvas/data/cloud_sync_service.dart';
import '../../../providers/canvas_providers.dart';
import '../data/billing_service.dart';
import '../../../services/api/mathpix_service.dart';
import '../../../services/api/ai_tutor_service.dart';
import '../../../services/api/math_solver_service.dart';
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

final billingServiceProvider = Provider<BillingService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return BillingService(
    baseUrl: dotenv.env['SWORDNOTE_API_BASE_URL'],
    accessToken: () => client?.auth.currentSession?.accessToken,
  );
});

final cloudSyncServiceProvider = Provider<CloudSyncService>((ref) {
  return CloudSyncService(
    client: ref.watch(supabaseClientProvider),
    localRepository: ref.watch(canvasRepositoryProvider),
  );
});

final mathpixServiceProvider = Provider<MathpixService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return MathpixService(
    proxyBaseUrl: dotenv.env['SWORDNOTE_API_BASE_URL'],
    isPro: () => ref.read(subscriptionStatusProvider).isPro,
    accessToken: () => client?.auth.currentSession?.accessToken,
  );
});

final mathSolverServiceProvider = Provider<MathSolverService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return MathSolverService(
    baseUrl: dotenv.env['SWORDNOTE_API_BASE_URL'],
    isPro: () => ref.read(subscriptionStatusProvider).isPro,
    accessToken: () => client?.auth.currentSession?.accessToken,
  );
});

final aiTutorServiceProvider = Provider<AiTutorService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AiTutorService(
    baseUrl: dotenv.env['SWORDNOTE_API_BASE_URL'],
    accessToken: () => client?.auth.currentSession?.accessToken,
  );
});

Future<QueryBudgetRepository> createQueryBudgetRepository() async =>
    QueryBudgetRepository(await SharedPreferences.getInstance());
