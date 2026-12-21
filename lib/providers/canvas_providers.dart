import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/canvas/data/canvas_repository.dart';
import '../features/canvas/models/canvas_note.dart';

final canvasRepositoryProvider = Provider<CanvasRepository>((ref) => CanvasRepository());

final savedNotesProvider = FutureProvider.autoDispose<List<CanvasNote>>((ref) {
  return ref.watch(canvasRepositoryProvider).listNotes();
});
