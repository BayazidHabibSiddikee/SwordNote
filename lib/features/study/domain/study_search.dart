import '../../canvas/data/canvas_repository.dart';
import '../../canvas/domain/note_library.dart';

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
  });
  final String noteId, noteTitle, label, excerpt;
  final StudyMatchKind kind;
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
    final notes = sortedNotes(
      (await repository.listNotes(ownerId: owner))
          .where((n) => noteVisibleTo(n, owner))
          .toList(),
    );
    final results = <StudyMatch>[];
    var scanned = 0, unavailable = 0;
    bool limited = notes.length > maxNotes;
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
            excerpt: _excerpt(value, query),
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
          for (final pin in pins) {
            final experiment = pin.experimentSnapshot;
            final source =
                pin.snapshot?.source ??
                pin.vectorSnapshot?.source ??
                pin.chemistrySnapshot?.source ??
                experiment?.source;
            if (source == null) {
              unavailable++;
              continue;
            }
            final searchable = experiment?.isEnzyme == true
                ? '$source\nEnzyme saturation S = ${experiment!.enzyme!.substrate} mM, Km = ${experiment.enzyme!.km} mM, Vmax = ${experiment.enzyme!.vmax} mM/s, range ${experiment.enzyme!.range} mM'
                : experiment?.isKinetics == true
                ? '$source\nReaction kinetics ${experiment!.kinetics!.order.label} A0 = ${experiment.kinetics!.initialConcentration} mol/L, k = ${experiment.kinetics!.rateConstant} ${experiment.kinetics!.order.rateConstantUnit}, time = ${experiment.kinetics!.duration} s'
                : experiment?.isIntegral == true
                ? '$source\nDefinite integral study ${experiment!.integral!.formula.axis}: ${experiment.integral!.start} to ${experiment.integral!.end} · ${experiment.integral!.rectangles} rectangles\n${experiment.integral!.formula.values.entries.map((v) => '${v.key} = ${v.value}').join(' · ')}'
                : experiment?.isBinomial == true
                ? '$source\nbinomial probability n = ${experiment!.binomial!.trials}, p = ${experiment.binomial!.probability}, interval ${experiment.binomial!.lower}–${experiment.binomial!.upper}'
                : experiment?.isPh == true
                ? '$source\npH dilution ${experiment!.ph!.kind.label}, c = ${experiment.ph!.concentration} mol/L, factor = ${experiment.ph!.dilution}'
                : experiment?.isGas == true
                ? '$source\nIdeal gas n = ${experiment!.gas!.amount} mol, T = ${experiment.gas!.temperature} K, V = ${experiment.gas!.volume} L'
                : experiment?.isRc == true
                ? '$source\nRC charging V = ${experiment!.rc!.voltage} V, R = ${experiment.rc!.resistance} ohm, C = ${experiment.rc!.capacitanceUf} uF'
                : experiment?.isSpring == true
                ? '$source\nSpring oscillator m = ${experiment!.spring!.mass} kg, k = ${experiment.spring!.stiffness} N/m, A = ${experiment.spring!.amplitude} m'
                : experiment == null || experiment.isDiffusion
                ? source
                : '$source\n${experiment.xLabel} · ${experiment.yLabel}\n${experiment.pairs}';
            add(StudyMatchKind.visual, 'Saved study', searchable);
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
      notes.length,
      unavailable,
      limited,
    );
  }

  static String _excerpt(String value, String query) {
    // Preserve actual text. Place literal match near the middle when possible.
    final clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.runes.length <= 220) return clean;
    final index = clean.toLowerCase().indexOf(query.trim().toLowerCase());
    final runes = clean.runes.toList(growable: false);
    final before = index < 0 ? 0 : clean.substring(0, index).runes.length;
    final start = before > 64 ? before - 64 : 0;
    final end = (start + 220).clamp(0, runes.length);
    return '${start == 0 ? '' : '…'}${String.fromCharCodes(runes.sublist(start, end))}${end == runes.length ? '' : '…'}';
  }
}
