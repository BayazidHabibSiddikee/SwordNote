import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:swordnote/features/canvas/domain/ink_region.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/services/model/models.dart';

class DiagnosticPrompt {
  const DiagnosticPrompt(
    this.id,
    this.expected,
    this.instruction, {
    this.paired = false,
  });
  final String id, expected, instruction;
  final bool paired;
  List<String> get scopes =>
      paired ? const ['whole-page', 'selected-line'] : const ['whole-page'];

  static const all = [
    DiagnosticPrompt(
      'weight',
      'F = mg',
      'Write the weight formula on one line.',
    ),
    DiagnosticPrompt(
      'work',
      'W = ½mv²',
      'Write the net work from rest formula on one line.',
    ),
    DiagnosticPrompt('ohm', 'V = IR', "Write Ohm’s law with a capital I."),
    DiagnosticPrompt(
      'quadratic',
      'y = x² − 1',
      'Write a quadratic equation on one line.',
    ),
    DiagnosticPrompt(
      'stacked',
      'W = ½mv²',
      'Write 1 over 2 vertically, followed by the rest of the equation.',
    ),
    DiagnosticPrompt(
      'wavelength',
      'v = fλ',
      'Write the wave equation using Greek lambda.',
    ),
    DiagnosticPrompt(
      'mixed-prose',
      'F = mg',
      'Write two short, invented prose lines surrounding this equation.',
      paired: true,
    ),
    DiagnosticPrompt(
      'mixed-diagram',
      'V = IR',
      'Write this equation alongside a small circuit diagram and another equation.',
      paired: true,
    ),
  ];
}

String diagnosticNormalize(String text) {
  const symbols = {
    '−': '-',
    '×': '*',
    '÷': '/',
    '²': '^2',
    '³': '^3',
    '½': '1/2',
  };
  return text
      .split('')
      .map((c) => symbols[c] ?? c)
      .join()
      .replaceAll(RegExp(r'[ \t\u00a0]'), '');
}

bool diagnosticLineMatches(String candidate, String expected) => candidate
    .split(RegExp(r'\r\n|\n|\r'))
    .any((line) => diagnosticNormalize(line) == diagnosticNormalize(expected));

String diagnosticInkId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

/// Same ordered, timestamped samples and padding as the notebook recognizer.
/// Selected scope must contain only complete strokes.
InkRegionCapture diagnosticCapture(
  List<List<InkSample>> strokes, {
  Rect? region,
}) {
  final chosen = region == null ? strokes : _selected(strokes, region);
  final points = chosen.expand((stroke) => stroke).toList();
  if (points.isEmpty) throw const FormatException('Write a test sample first.');
  final bounds = Rect.fromLTRB(
    points.map((p) => p.x).reduce(min),
    points.map((p) => p.y).reduce(min),
    points.map((p) => p.x).reduce(max),
    points.map((p) => p.y).reduce(max),
  ).inflate(24);
  return InkRegionCapture(
    strokes: chosen.map(
      (stroke) => stroke.map(
        (p) => InkSample(p.x - bounds.left, p.y - bounds.top, p.timestamp),
      ),
    ),
    writingArea: bounds.size,
  );
}

List<List<InkSample>> _selected(List<List<InkSample>> strokes, Rect region) {
  final selection = InkRegionSelection.fromStrokes(
    region,
    strokes.map((s) => s.map((p) => Offset(p.x, p.y)).toList()),
  );
  if (selection.hasCrossingStroke) {
    throw const FormatException(
      'Enlarge the selection to include whole strokes.',
    );
  }
  if (selection.indices.isEmpty)
    throw const FormatException('Select handwriting first.');
  return selection.indices.map((i) => strokes[i]).toList();
}

class DiagnosticRun {
  DiagnosticRun({
    required this.inkId,
    required this.device,
    required this.elapsedMs,
    required this.status,
    required Iterable<String> candidates,
    this.build = 'SwordNote 1.0.0+1 diagnostics-stage51',
    this.model = 'ML Kit Digital Ink en',
    this.visualCheck = 'not-attempted',
    this.visualEvidence = '',
    this.correctionNeeded,
  }) : candidates = List.unmodifiable(
         candidates
             .where((c) => c.trim().isNotEmpty && c.length <= 12000)
             .toSet()
             .take(5),
       ) {
    if ([
          inkId,
          device,
          build,
          model,
        ].any((s) => s.trim().isEmpty || s.length > 160) ||
        !elapsedMs.isFinite ||
        elapsedMs < 0 ||
        !const [
          'not-attempted',
          'correct',
          'wrong-but-valid',
          'unsupported',
          'invalid',
          'not-checked',
        ].contains(visualCheck) ||
        visualEvidence.length > 1000 ||
        (const [
              'correct',
              'wrong-but-valid',
              'unsupported',
              'invalid',
            ].contains(visualCheck) &&
            visualEvidence.trim().isEmpty) ||
        !const [
          'ok',
          'unavailable',
          'failed',
          'no-candidate',
        ].contains(status) ||
        (status == 'ok') != this.candidates.isNotEmpty) {
      throw const FormatException('Invalid diagnostic measurement.');
    }
  }
  final String inkId, device, status, build, model, visualCheck, visualEvidence;
  final num elapsedMs;
  final List<String> candidates;
  bool? correctionNeeded;

  Map<String, Object?> toJson(String id, String scope) => {
    'case_id': id,
    'scope': scope,
    'status': 'native',
    'ink_id': inkId,
    'build': build,
    'device': device,
    'model': model,
    'offline': true,
    'elapsed_ms': elapsedMs,
    'candidates': candidates,
    'recognition_status': status,
    'correction_needed': correctionNeeded,
    'visual_check': visualCheck,
    'visual_evidence': visualEvidence,
  };
}

/// In-memory only. Unmeasured rows remain pending; no student data is fetched.
class DiagnosticSession {
  final Map<String, DiagnosticRun> _runs = {};
  String caseId(int writer, DiagnosticPrompt prompt) =>
      'writer-$writer-${prompt.id}';
  String _key(int writer, DiagnosticPrompt prompt, String scope) =>
      '${caseId(writer, prompt)}/$scope';
  DiagnosticRun? run(int writer, DiagnosticPrompt prompt, String scope) =>
      _runs[_key(writer, prompt, scope)];
  int get count => _runs.length;
  void record(
    int writer,
    DiagnosticPrompt prompt,
    String scope,
    DiagnosticRun run,
  ) {
    if (writer < 1 || writer > 3 || !prompt.scopes.contains(scope)) {
      throw const FormatException('Unknown benchmark row.');
    }
    if (scope == 'selected-line') {
      final whole = this.run(writer, prompt, 'whole-page');
      if (whole == null ||
          whole.inkId != run.inkId ||
          whole.device != run.device ||
          whole.build != run.build ||
          whole.model != run.model) {
        throw const FormatException(
          'Use the same frozen sample for the paired run.',
        );
      }
    } else {
      _runs.remove(_key(writer, prompt, 'selected-line'));
    }
    _runs[_key(writer, prompt, scope)] = run;
  }

  void clearCase(int writer, DiagnosticPrompt prompt) {
    for (final scope in prompt.scopes) {
      _runs.remove(_key(writer, prompt, scope));
    }
  }

  /// Strict, transactional reader for the existing version-1 benchmark format.
  /// Imported rows are reported measurements, not independently verified results.
  static DiagnosticSession fromJson(String text) {
    if (text.length > 16 * 1024 * 1024)
      throw const FormatException('Diagnostic file exceeds the size limit.');
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] is! int ||
        decoded['version'] != 1 ||
        decoded['runs'] is! List ||
        (decoded['runs'] as List).length != 30) {
      throw const FormatException('Expected all 30 version-1 benchmark rows.');
    }
    final rows = <String, Map<String, dynamic>>{};
    for (final row in decoded['runs'] as List) {
      if (row is! Map<String, dynamic> ||
          row['case_id'] is! String ||
          row['scope'] is! String) {
        throw const FormatException('Invalid benchmark row.');
      }
      final key = "${row['case_id']}/${row['scope']}";
      if (rows.containsKey(key))
        throw const FormatException('Duplicate benchmark row.');
      rows[key] = row;
    }
    final result = DiagnosticSession();
    for (var writer = 1; writer <= 3; writer++) {
      for (final prompt in DiagnosticPrompt.all) {
        for (final scope in prompt.scopes) {
          final row = rows.remove(result._key(writer, prompt, scope));
          if (row == null)
            throw const FormatException('Missing or unknown benchmark row.');
          if (row['status'] == 'pending') {
            if (row.length != 3)
              throw const FormatException(
                'Pending rows cannot contain measurements.',
              );
            continue;
          }
          if (row['status'] != 'native' ||
              !_nativeKeys.every(row.containsKey) ||
              row.length != _nativeKeys.length ||
              row['offline'] != true ||
              row['ink_id'] is! String ||
              row['device'] is! String ||
              row['build'] is! String ||
              row['model'] is! String ||
              row['recognition_status'] is! String ||
              row['elapsed_ms'] is! num ||
              row['visual_check'] is! String ||
              row['visual_evidence'] is! String ||
              (row['correction_needed'] != null &&
                  row['correction_needed'] is! bool) ||
              row['candidates'] is! List) {
            throw const FormatException('Invalid measured benchmark row.');
          }
          final raw = row['candidates'] as List;
          if (raw.length > 5 ||
              raw.any(
                (c) => c is! String || c.trim().isEmpty || c.length > 12000,
              ) ||
              raw.toSet().length != raw.length) {
            throw const FormatException(
              'Invalid or repeated recognition candidates.',
            );
          }
          result.record(
            writer,
            prompt,
            scope,
            DiagnosticRun(
              inkId: row['ink_id'],
              device: row['device'],
              build: row['build'],
              model: row['model'],
              elapsedMs: row['elapsed_ms'],
              status: row['recognition_status'],
              candidates: raw.cast<String>(),
              correctionNeeded: row['correction_needed'],
              visualCheck: row['visual_check'],
              visualEvidence: row['visual_evidence'],
            ),
          );
        }
      }
    }
    if (rows.isNotEmpty) throw const FormatException('Unknown benchmark rows.');
    return result;
  }

  static const _nativeKeys = {
    'case_id',
    'scope',
    'status',
    'ink_id',
    'build',
    'device',
    'model',
    'offline',
    'elapsed_ms',
    'candidates',
    'recognition_status',
    'correction_needed',
    'visual_check',
    'visual_evidence',
  };

  DiagnosticSummary summarize() {
    final whole = DiagnosticScopeSummary(), selected = DiagnosticScopeSummary();
    var pairs = 0, improved = 0, lost = 0;
    for (var writer = 1; writer <= 3; writer++) {
      for (final prompt in DiagnosticPrompt.all) {
        final w = run(writer, prompt, 'whole-page');
        final s = run(writer, prompt, 'selected-line');
        if (w != null) whole.add(w, prompt.expected);
        if (s != null) selected.add(s, prompt.expected);
        if (w != null && s != null) {
          pairs++;
          final before =
              w.candidates.isNotEmpty &&
              diagnosticLineMatches(w.candidates.first, prompt.expected);
          final after =
              s.candidates.isNotEmpty &&
              diagnosticLineMatches(s.candidates.first, prompt.expected);
          if (!before && after) improved++;
          if (before && !after) lost++;
        }
      }
    }
    return DiagnosticSummary(whole, selected, pairs, improved, lost);
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'purpose': 'diagnostic, not a representative accuracy estimate',
    'runs': [
      for (var writer = 1; writer <= 3; writer++)
        for (final prompt in DiagnosticPrompt.all)
          for (final scope in prompt.scopes)
            run(writer, prompt, scope)?.toJson(caseId(writer, prompt), scope) ??
                {
                  'case_id': caseId(writer, prompt),
                  'scope': scope,
                  'status': 'pending',
                },
    ],
  });
}

/// Counts only reported measurements. Unavailable/failed/no-candidate attempts
/// remain in the denominator; unmeasured rows are never scored.
class DiagnosticScopeSummary {
  int measured = 0,
      top = 0,
      retained = 0,
      correctNeeded = 0,
      correctionUnknown = 0,
      unavailable = 0,
      failed = 0,
      noCandidate = 0;
  void add(DiagnosticRun run, String expected) {
    measured++;
    if (run.candidates.isNotEmpty &&
        diagnosticLineMatches(run.candidates.first, expected))
      top++;
    if (run.candidates.any((c) => diagnosticLineMatches(c, expected)))
      retained++;
    if (run.correctionNeeded == true) correctNeeded++;
    if (run.correctionNeeded == null) correctionUnknown++;
    if (run.status == 'unavailable') unavailable++;
    if (run.status == 'failed') failed++;
    if (run.status == 'no-candidate') noCandidate++;
  }
}

class DiagnosticSummary {
  const DiagnosticSummary(
    this.whole,
    this.selected,
    this.pairs,
    this.improved,
    this.lost,
  );
  final DiagnosticScopeSummary whole, selected;
  final int pairs, improved, lost;
  int get measured => whole.measured + selected.measured;
  int get pending => 30 - measured;
}
