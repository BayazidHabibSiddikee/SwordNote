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
  final account = ref.watch(authUserProvider.future);
  final repository = ref.watch(canvasRepositoryProvider);
  final owner = (await account)?.id;
  final notes = await repository.listNotebookSummaries(ownerId: owner);
  return sortedNotes(
    notes.where((note) => noteVisibleTo(note, owner)).toList(),
  );
});

typedef NotebookPreviewKey = ({String id, String? owner, DateTime updatedAt});
typedef NotebookPreview = ({
  List<CanvasStroke> strokes,
  CanvasDiagram? diagram,
  bool limited,
});

final notebookPreviewProvider = FutureProvider.autoDispose
    .family<NotebookPreview?, NotebookPreviewKey>((ref, key) async {
      final account = ref.watch(authUserProvider.future);
      final repository = ref.watch(canvasRepositoryProvider);
      final owner = (await account)?.id;
      if (owner != key.owner) return null;
      return repository.getNotebookPreview(key.id, owner);
    });
