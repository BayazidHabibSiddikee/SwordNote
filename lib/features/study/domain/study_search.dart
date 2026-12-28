import '../../canvas/data/canvas_repository.dart';
import '../../canvas/domain/note_library.dart';
import '../../science_lab/saved_study_index.dart';

enum StudyMatchKind {
  notebook('Notebook'),
  typed('Typed section'),
  handwriting('Recognized ink'),
  card('Card prompt'),
  source('Reading source'),
  visual('Saved visualization');

  const StudyMatchKind(this.label);
  final String label;
}

class StudyMatch {
  const StudyMatch({
    required this.noteId,
    required this.noteTitle,
    required this.kind,
    required this.label,
    required this.excerpt,
    this.pinId,
  });
  final String noteId, noteTitle, label, excerpt;
  final StudyMatchKind kind;
  final String? pinId;
}

class StudySearchResult {
  const StudySearchResult(
    this.matches,
    this.scanned,
    this.totalNotes,
    this.unavailable,
    this.limited,
  );
  final List<StudyMatch> matches;
  final int scanned, totalNotes, unavailable;
  final bool limited;
}

class StudySearch {
  const StudySearch(this.repository);
  final CanvasRepository repository;
  static const maxNotes = 100, maxResults = 100;

  /// Scope each read using the same authenticated owner. No data is fetched
  /// from remote sources or scanned from raw PDF bytes. Card answers excluded.
  Future<StudySearchResult?> run(
    String query,
    String? owner, {
    required bool Function() current,
    StudyMatchKind? kind,
  }) async {
    final needle = normalizeNoteSearch(query);
    if (needle.isEmpty || query.length > 120) {
      throw const FormatException('Enter 1–120 characters.');
    }
    final page = await repository.listStudySearchPage(owner, limit: maxNotes);
    if (!current()) return null;
    final notes = sortedNotes(
      page.notes.where((n) => noteVisibleTo(n, owner)).toList(),
    );
    final results = <StudyMatch>[];
    var scanned = 0, unavailable = 0;
    bool limited = page.total > notes.length;
    bool matches(String text) => normalizeNoteSearch(text).contains(needle);
    bool enabled(StudyMatchKind k) => kind == null || kind == k;

    for (final note in notes.take(maxNotes)) {
      if (!current()) return null;
      scanned++;
      void add(
        StudyMatchKind k,
        String label,
        String value, {
        bool matchLabel = false,
        String? pinId,
      }) {
        if (!enabled(k) || !matches(value) && !(matchLabel && matches(label)))
          return;
        if (results.length >= maxResults) {
          limited = true;
          return;
        }
        results.add(
          StudyMatch(
            noteId: note.id,
            noteTitle: note.title,
            kind: k,
            label: label,
            excerpt: _excerpt(value, needle),
            pinId: pinId,
          ),
        );
      }

      if (enabled(StudyMatchKind.notebook)) {
        add(
          StudyMatchKind.notebook,
          note.title,
          noteSubjectLabels(note).join(' · '),
          matchLabel: true,
        );
      }
      if (enabled(StudyMatchKind.typed)) {
        if (note.studyContent.unavailable) unavailable++;
        for (final section in note.studyContent.sections) {
          add(
            StudyMatchKind.typed,
            section.title,
            section.text,
            matchLabel: true,
          );
        }
      }
      if (enabled(StudyMatchKind.handwriting)) {
        for (final line in note.recognizedText.split('\n').indexed) {
          add(
            StudyMatchKind.handwriting,
            'Recognized line ${line.$1 + 1}',
            line.$2,
          );
        }
      }
      if (enabled(StudyMatchKind.card)) {
        for (final card in note.flashcards) {
          add(StudyMatchKind.card, 'Card prompt', card.front);
        }
      }
      if (enabled(StudyMatchKind.source)) {
        try {
          final sources = await repository.listReadingSources(note.id, owner);
          if (!current()) return null;
          for (final source in sources.where((s) => s.noteId == note.id)) {
            if (matches(source.draft.title) || matches(source.draft.origin)) {
              add(
                StudyMatchKind.source,
                source.draft.title,
                source.draft.origin,
                matchLabel: true,
              );
            }
            for (final line in source.lines) {
              if (matches(line.text)) {
                add(
                  StudyMatchKind.source,
                  '${source.draft.title} · line ${line.number}',
                  line.text,
                );
              }
              if (results.length >= maxResults) {
                limited = true;
                break;
              }
            }
            if (results.length >= maxResults) break;
          }
        } catch (_) {
          if (!current()) return null;
          unavailable++;
        }
      }
      if (enabled(StudyMatchKind.visual) && results.length < maxResults) {
        try {
          final pins = await repository.listFormulaPins(note.id, owner);
          if (!current()) return null;
          for (final (index, pin) in pins.indexed) {
            if (index > 0 && index % 8 == 0) {
              // Give cancellation and account-change events a chance to run
              // between groups of potentially expensive exact-model decodes.
              await Future<void>.delayed(Duration.zero);
            }
            if (!current()) return null;
            if (results.length >= maxResults) {
              limited = true;
              break;
            }
            final entry = SavedStudyEntry.fromPin(pin);
            if (!entry.available) {
              unavailable++;
              continue;
            }
            final searchable = entry.searchable;
            add(StudyMatchKind.visual, entry.title, searchable, pinId: pin.id);
          }
        } catch (_) {
          if (!current()) return null;
          unavailable++;
        }
      }
      if (results.length >= maxResults) {
        limited = true;
        break;
      }
    }
    if (!current()) return null;
    return StudySearchResult(
      List.unmodifiable(results),
      scanned,
      page.total,
      unavailable,
      limited,
    );
  }

  static String _excerpt(String value, String needle) {
    // Preserve the original glyphs, including superscripts and Unicode minus.
    // Map normalized search offsets back to original code points; otherwise a
    // normalized match late in a long formula can show completely unrelated text.
    final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    final runes = clean.runes.toList(growable: false);
    if (runes.length <= 220) return clean;
    final normalized = StringBuffer();
    final offsets = <int>[];
    for (var i = 0; i < runes.length; i++) {
      final glyph = String.fromCharCode(runes[i]);
      final part = glyph == ' ' ? glyph : normalizeNoteSearch(glyph);
      normalized.write(part);
      offsets.addAll(List.filled(part.length, i));
    }
    final index = normalized.toString().indexOf(needle);
    final before = index < 0 ? 0 : offsets[index];
    final start = before > 64 ? before - 64 : 0;
    final end = (start + 220).clamp(0, runes.length);
    return '${start == 0 ? '' : '…'}${String.fromCharCodes(runes.sublist(start, end))}${end == runes.length ? '' : '…'}';
  }
}
