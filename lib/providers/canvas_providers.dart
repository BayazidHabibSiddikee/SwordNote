import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/canvas/data/canvas_repository.dart';
import '../features/canvas/domain/note_library.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/canvas/models/canvas_note.dart';

final canvasRepositoryProvider = Provider<CanvasRepository>(
  (ref) => CanvasRepository(),
);

final savedNotesProvider = FutureProvider.autoDispose<List<CanvasNote>>((
  ref,
) async {
  final owner = ref.watch(authUserProvider).asData?.value?.id;
  final notes = await ref
      .watch(canvasRepositoryProvider)
      .listNotes(ownerId: owner);
  return sortedNotes(
    notes.where((note) => noteVisibleTo(note, owner)).toList(),
  );
});
