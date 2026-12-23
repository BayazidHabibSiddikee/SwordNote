import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';
import 'canvas_providers.dart';

final reviewClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final revisionOverviewProvider = FutureProvider.autoDispose<RevisionOverview>((
  ref,
) async {
  final clock = ref.watch(reviewClockProvider);
  final owner = ref.watch(authUserProvider).asData?.value?.id;
  final repository = ref.watch(canvasRepositoryProvider);
  final notesFuture = ref.watch(savedNotesProvider.future);
  final timer = Timer.periodic(
    const Duration(minutes: 1),
    (_) => ref.invalidateSelf(),
  );
  ref.onDispose(timer.cancel);
  final notes = await notesFuture;
  final records = notes.any((n) => n.flashcards.isNotEmpty)
      ? await repository.listCardReviews(owner)
      : const <ReviewRecord>[];
  return RevisionOverview.build(notes, records, clock());
});
