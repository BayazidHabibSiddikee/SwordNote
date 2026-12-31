import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../../canvas/data/cloud_sync_service.dart';
import '../../../providers/canvas_providers.dart';
import '../../../services/api/math_solver_service.dart';
import '../models/subscription_status.dart';

final subscriptionStatusProvider = Provider<SubscriptionStatus>((ref) {
  final user = ref.watch(authUserProvider).asData?.value;
  return SubscriptionStatus.fromUser(user);
});

final cloudSyncServiceProvider = Provider<CloudSyncService>((ref) {
  return CloudSyncService(
    client: ref.watch(supabaseClientProvider),
    localRepository: ref.watch(canvasRepositoryProvider),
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
