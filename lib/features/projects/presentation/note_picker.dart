import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';

Future<CanvasNote?> pickStudyNote(
  BuildContext context,
  List<CanvasNote> notes,
) => showDialog<CanvasNote>(
  context: context,
  builder: (_) => _NotePicker(notes: notes),
);

class _NotePicker extends StatefulWidget {
  const _NotePicker({required this.notes});
  final List<CanvasNote> notes;
  @override
  State<_NotePicker> createState() => _NotePickerState();
}

class _NotePickerState extends State<_NotePicker> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final results = filterNotes(widget.notes, query: query);
    final size = MediaQuery.sizeOf(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      scrollable: true,
      title: const Text('Choose notebook'),
      content: SizedBox(
        width: math.min(420.0, size.width - 80),
        height: math.max(160.0, math.min(360.0, size.height - 200)),
        child: Column(
          children: [
            TextField(
              key: const ValueKey('project-note-search'),
              decoration: const InputDecoration(
                labelText: 'Search saved notes',
              ),
              onChanged: (v) => setState(() => query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('No matching available notes.'))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final n = results[i];
                        return ListTile(
                          title: Text(
                            n.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            noteSubjectLabels(n).join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, n),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
