import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/projects/domain/study_projects.dart';
import 'canvas_providers.dart';

final studyProjectsProvider = FutureProvider.autoDispose<List<StudyProject>>((
  ref,
) async {
  final owner = ref.watch(authUserProvider).asData?.value?.id;
  return ref.watch(canvasRepositoryProvider).listStudyProjects(owner);
});
final studyConnectionsProvider = FutureProvider.autoDispose
    .family<List<StudyConnection>, String>((ref, noteId) async {
      final owner = ref.watch(authUserProvider).asData?.value?.id;
      return ref
          .watch(canvasRepositoryProvider)
          .listStudyConnections(noteId, owner);
    });
