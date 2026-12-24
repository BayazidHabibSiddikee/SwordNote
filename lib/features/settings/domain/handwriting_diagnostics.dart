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
  }) : candidates = List.unmodifiable(
         candidates
             .where((c) => c.trim().isNotEmpty && c.length <= 12000)
             .toSet()
             .take(5),
       ) {
    if (inkId.isEmpty ||
        device.isEmpty ||
        elapsedMs < 0 ||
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
  final String inkId, device, status;
  final int elapsedMs;
  final List<String> candidates;
  bool? correctionNeeded;

  Map<String, Object?> toJson(String id, String scope) => {
    'case_id': id,
    'scope': scope,
    'status': 'native',
    'ink_id': inkId,
    'build': 'SwordNote 1.0.0+1 diagnostics-stage51',
    'device': device,
    'model': 'ML Kit Digital Ink en',
    'offline': true,
    'elapsed_ms': elapsedMs,
    'candidates': candidates,
    'recognition_status': status,
    'correction_needed': correctionNeeded,
    'visual_check': 'not-attempted',
    'visual_evidence': '',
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
          whole.device != run.device) {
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
