import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';

import '../models/canvas_note.dart';
import 'canvas_screen.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  bool _syncing = false;

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final result = await ref
          .read(cloudSyncServiceProvider)
          .sync(isPro: ref.read(subscriptionStatusProvider).isPro);
      ref.invalidate(savedNotesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cloud sync complete · ${result.uploaded} uploaded · '
              '${result.downloaded} downloaded',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Cloud sync failed: $error')));
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(savedNotesProvider);
    final canSync =
        ref.watch(authUserProvider).asData?.value != null &&
        ref.watch(subscriptionStatusProvider).isPro;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved notes'),
        actions: [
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
      body: notes.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('Could not load notes: $error')),
        data: (items) => items.isEmpty
            ? const Center(child: Text('Your saved notes will appear here.'))
            : ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) => _NoteTile(note: items[index]),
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
    return Card(
      child: ListTile(
        leading: SizedBox(
          width: 72,
          height: 52,
          child: note.diagrams.isEmpty
              ? CustomPaint(painter: _NotePreviewPainter(note.strokes))
              : _diagramPreview(note.diagrams.first),
        ),
        title: Text(note.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${_dateLabel(note.updatedAt, context)} · ${note.strokes.length} strokes · '
          '${note.diagrams.length} diagrams',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CanvasScreen(noteId: note.id),
            ),
          );
          ref.invalidate(savedNotesProvider);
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
      return Image.asset(diagram.assetPath, fit: BoxFit.cover);
    }
    return Image.memory(
      base64Decode(imageBase64),
      fit: BoxFit.cover,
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
