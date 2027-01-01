import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';

import '../models/canvas_note.dart';
import '../domain/note_library.dart';
import 'canvas_screen.dart';
import '../data/cloud_sync_service.dart';
import 'cloud_sync_review_screen.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  bool _syncing = false;
  CloudSyncResult? _lastSync;
  final _search = TextEditingController();
  String? _subject;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final owner = ref.read(authUserProvider).asData?.value?.id;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          title: const Text('Sync account notebooks?'),
          content: const Text(
            'Account-owned titles, ink, diagrams, recognized text and flashcards sync to this account. Guest notebooks, typed sections, source files and saved visual studies stay local. Conflicts are left for review.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sync account notes'),
            ),
          ],
        ),
      );
      if (!mounted ||
          confirmed != true ||
          owner == null ||
          ref.read(authUserProvider).asData?.value?.id != owner)
        return;
      final result = await ref
          .read(cloudSyncServiceProvider)
          .sync(isPro: ref.read(subscriptionStatusProvider).isPro);
      if (!mounted ||
          ref.read(authUserProvider).asData?.value?.id != owner ||
          result.ownerId != owner)
        return;
      ref.invalidate(savedNotesProvider);
      setState(() => _lastSync = result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cloud sync complete · ${result.uploaded} uploaded · '
              '${result.downloaded} downloaded · ${result.guestSkipped} guest notes kept local · ${result.conflicts} conflicts skipped',
            ),
            action: result.issues.isEmpty
                ? null
                : SnackBarAction(
                    label: 'Review',
                    onPressed: () => _review(result),
                  ),
          ),
        );
      }
    } catch (error) {
      if (mounted && ref.read(authUserProvider).asData?.value?.id == owner) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Cloud sync failed: $error')));
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  void _review(CloudSyncResult report) {
    if (!mounted ||
        ref.read(authUserProvider).asData?.value?.id != report.ownerId ||
        _lastSync != report)
      return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CloudSyncReviewScreen(result: report),
      ),
    );
  }

  Future<void> _newNote() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CanvasScreen()),
    );
    if (mounted) ref.invalidate(savedNotesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final notes = ref.watch(savedNotesProvider);
    final owner = ref.watch(authUserProvider).asData?.value?.id;
    ref.listen(authUserProvider, (_, next) {
      if (_lastSync != null && next.asData?.value?.id != _lastSync!.ownerId) {
        setState(() => _lastSync = null);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    });
    final report = _lastSync;
    final canSync =
        owner != null && ref.watch(subscriptionStatusProvider).isPro;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved notes'),
        actions: [
          if (phoneLayout)
            IconButton(
              key: const ValueKey('notes-new'),
              tooltip: 'New note',
              onPressed: _newNote,
              icon: const Icon(Icons.add),
            ),
          if (report != null &&
              report.ownerId == owner &&
              report.issues.isNotEmpty)
            IconButton(
              tooltip: 'Review sync conflicts',
              icon: const Icon(Icons.rule),
              onPressed: () => _review(report),
            ),
          if (canSync)
            IconButton(
              tooltip: 'Sync notes to cloud',
              onPressed: _syncing ? null : _sync,
              icon: _syncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_sync_outlined),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: notes.when(
            skipLoadingOnRefresh: false,
            skipLoadingOnReload: false,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your local notes.'),
                  TextButton(
                    onPressed: () => ref.invalidate(savedNotesProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (items) {
              final subjectMap = <String, String>{
                for (final item in items)
                  for (final label in noteSubjectLabels(item))
                    label.toLowerCase(): label,
              };
              final subjects = subjectMap.values.toList()
                ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
              final active = subjects.contains(_subject) ? _subject : null;
              final visible = filterNotes(
                items,
                query: _search.text,
                subjectLabel: active,
              );
              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      phoneLayout ? 12 : 16,
                      phoneLayout ? 8 : 12,
                      phoneLayout ? 12 : 16,
                      8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _search.text.trim().isNotEmpty || active != null
                                ? '${visible.length} of ${items.length} notes'
                                : '${items.length} saved locally',
                            style: phoneLayout
                                ? Theme.of(context).textTheme.bodyMedium
                                : Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (!phoneLayout)
                          FilledButton.icon(
                            key: const ValueKey('notes-new'),
                            onPressed: _newNote,
                            icon: const Icon(Icons.add),
                            label: const Text('New'),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: phoneLayout ? 12 : 16,
                    ),
                    child: TextField(
                      key: const ValueKey('note-search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search notes, text, subjects',
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  setState(_search.clear);
                                  FocusScope.of(context).unfocus();
                                },
                              ),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(
                      phoneLayout ? 12 : 16,
                      phoneLayout ? 8 : 16,
                      phoneLayout ? 12 : 16,
                      phoneLayout ? 8 : 16,
                    ),
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: active == null,
                          onSelected: (_) => setState(() => _subject = null),
                        ),
                        for (final subject in subjects) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(subject),
                            selected: active == subject,
                            onSelected: (selected) => setState(
                              () => _subject = selected ? subject : null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: visible.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    items.isEmpty
                                        ? Icons.note_add_outlined
                                        : Icons.search_off,
                                    size: 44,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    items.isEmpty
                                        ? 'Your saved notes will appear here.'
                                        : 'No matching notes',
                                    textAlign: TextAlign.center,
                                  ),
                                  if (items.isNotEmpty)
                                    TextButton(
                                      onPressed: () => setState(() {
                                        _subject = null;
                                        _search.clear();
                                      }),
                                      child: const Text('Clear filters'),
                                    ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) =>
                                _NoteTile(note: visible[index]),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NoteTile extends ConsumerWidget {
  const _NoteTile({required this.note});

  final CanvasNote note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authUserProvider);
    final owner = account.asData?.value?.id;
    final preview = account.asData == null || !noteVisibleTo(note, owner)
        ? null
        : ref.watch(
            notebookPreviewProvider((
              id: note.id,
              owner: owner,
              updatedAt: note.updatedAt,
            )),
          );
    return Card(
      child: ListTile(
        leading: SizedBox(
          width: 72,
          height: 52,
          child:
              preview?.when(
                skipLoadingOnRefresh: false,
                skipLoadingOnReload: false,
                loading: () => const Icon(
                  Icons.note_outlined,
                  semanticLabel: 'Loading notebook preview',
                ),
                error: (_, _) => const Icon(
                  Icons.broken_image_outlined,
                  semanticLabel: 'Preview unavailable; open notebook',
                ),
                data: (value) => value == null || value.limited
                    ? const Icon(
                        Icons.note_alt_outlined,
                        semanticLabel: 'Open notebook to view full canvas',
                      )
                    : value.diagram != null
                    ? _diagramPreview(value.diagram!)
                    : CustomPaint(painter: _NotePreviewPainter(value.strokes)),
              ) ??
              const Icon(Icons.note_outlined),
        ),
        title: Text(note.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${noteSubjectLabels(note).join(' · ')} · ${_dateLabel(note.updatedAt, context)} · Saved locally',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CanvasScreen(noteId: note.id),
            ),
          );
          if (context.mounted) ref.invalidate(savedNotesProvider);
        },
      ),
    );
  }

  String _dateLabel(DateTime date, BuildContext context) {
    final local = date.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    if (day == today)
      return 'Today, ${TimeOfDay.fromDateTime(local).format(context)}';
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  Widget _diagramPreview(CanvasDiagram diagram) {
    final imageBase64 = diagram.imageBase64;
    if (imageBase64 == null) {
      return Image.asset(
        diagram.assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    }
    late final List<int> decoded;
    try {
      decoded = base64Decode(imageBase64);
    } on FormatException {
      return const Icon(Icons.broken_image_outlined);
    }
    return Image.memory(
      Uint8List.fromList(decoded),
      fit: BoxFit.cover,
      cacheWidth: 144,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
    );
  }
}

class _NotePreviewPainter extends CustomPainter {
  const _NotePreviewPainter(this.strokes);

  final List<CanvasStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = const Color(0xFF0B1220);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
      background,
    );
    final points = strokes.expand((stroke) => stroke.points).toList();
    if (points.isEmpty) return;
    final minX = points.map((point) => point.x).reduce((a, b) => a < b ? a : b);
    final maxX = points.map((point) => point.x).reduce((a, b) => a > b ? a : b);
    final minY = points.map((point) => point.y).reduce((a, b) => a < b ? a : b);
    final maxY = points.map((point) => point.y).reduce((a, b) => a > b ? a : b);
    final scale = (0.85 * size.width / math.max(1.0, maxX - minX))
        .clamp(0.0, 0.85)
        .toDouble();
    final yScale = (0.85 * size.height / math.max(1.0, maxY - minY))
        .clamp(0.0, 0.85)
        .toDouble();
    final fitScale = math.min(scale, yScale);
    final center = Offset(size.width / 2, size.height / 2);
    final sourceCenter = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = Color(stroke.colorValue)
        ..strokeWidth = (stroke.width * fitScale).clamp(0.7, 2.0).toDouble()
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (var index = 1; index < stroke.points.length; index++) {
        Offset map(CanvasPoint point) =>
            center +
            Offset(
              (point.x - sourceCenter.dx) * fitScale,
              (point.y - sourceCenter.dy) * fitScale,
            );
        canvas.drawLine(
          map(stroke.points[index - 1]),
          map(stroke.points[index]),
          paint,
        );
      }
      if (stroke.points.length == 1) {
        final point = stroke.points.single;
        canvas.drawCircle(
          center +
              Offset(
                (point.x - sourceCenter.dx) * fitScale,
                (point.y - sourceCenter.dy) * fitScale,
              ),
          1,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_NotePreviewPainter oldDelegate) =>
      oldDelegate.strokes != strokes;
}
