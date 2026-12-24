import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/settings/data/diagnostic_files.dart';
import 'package:swordnote/features/settings/domain/handwriting_diagnostics.dart';
import 'package:swordnote/features/settings/presentation/handwriting_diagnostics_screen.dart';
import 'package:swordnote/providers/model_providers.dart';

DiagnosticRun makeRun(
  String ink,
  List<String> candidates, {
  String status = 'ok',
  String build = 'SwordNote old build',
  bool? correction,
  String visual = 'not-attempted',
  String evidence = '',
}) => DiagnosticRun(
  inkId: ink,
  device: 'Android',
  build: build,
  model: 'ML Kit Digital Ink en',
  elapsedMs: 13.5,
  status: status,
  candidates: candidates,
  correctionNeeded: correction,
  visualCheck: visual,
  visualEvidence: evidence,
);

DiagnosticSession fixture() {
  final session = DiagnosticSession();
  final weight = DiagnosticPrompt.all[0], mixed = DiagnosticPrompt.all[6];
  session.record(
    1,
    weight,
    'whole-page',
    makeRun('weight', ['F = ma', 'F = mg'], correction: true),
  );
  session.record(
    1,
    mixed,
    'whole-page',
    makeRun('pair', ['F = ma'], correction: true),
  );
  session.record(
    1,
    mixed,
    'selected-line',
    makeRun(
      'pair',
      ['F = mg'],
      correction: false,
      visual: 'correct',
      evidence: '49.05 N',
    ),
  );
  session.record(
    2,
    weight,
    'whole-page',
    makeRun('unavailable', [], status: 'unavailable'),
  );
  return session;
}

class _Files extends DiagnosticFiles {
  DiagnosticSession? incoming;
  bool broken = false;
  String? saved;
  @override
  bool get canUseFiles => true;
  @override
  Future<DiagnosticSession?> chooseAndRead() async {
    if (broken) throw const FormatException('bad file');
    return incoming;
  }

  @override
  Future<bool> save(String json) async {
    saved = json;
    return true;
  }
}

void main() {
  test(
    'reopens all fields and produces exact counts without scoring pending rows',
    () {
      final original = fixture();
      final reopened = DiagnosticSession.fromJson(original.exportJson());
      expect(
        jsonDecode(reopened.exportJson()),
        jsonDecode(original.exportJson()),
      );
      final summary = reopened.summarize();
      expect(summary.measured, 4);
      expect(summary.pending, 26);
      expect(summary.whole.measured, 3);
      expect(summary.whole.top, 0);
      expect(summary.whole.retained, 1);
      expect(summary.whole.unavailable, 1);
      expect(summary.whole.correctNeeded, 2);
      expect(summary.whole.correctionUnknown, 1);
      expect(summary.selected.top, 1);
      expect(summary.selected.retained, 1);
      expect(summary.pairs, 1);
      expect(summary.improved, 1);
      expect(summary.lost, 0);
      final empty = DiagnosticSession().summarize();
      expect(empty.measured, 0);
      expect(empty.pending, 30);
    },
  );

  test('reordered rows import; malformed, duplicate, fabricated and mismatched records reject', () {
    Map<String, dynamic> fresh() =>
        jsonDecode(fixture().exportJson()) as Map<String, dynamic>;
    final ordered = fresh();
    ordered['runs'] = (ordered['runs'] as List).reversed.toList();
    expect(DiagnosticSession.fromJson(jsonEncode(ordered)).count, 4);
    void reject(void Function(Map<String, dynamic>, List<dynamic>) alter) {
      final doc = fresh();
      final rows = doc['runs'] as List;
      alter(doc, rows);
      expect(
        () => DiagnosticSession.fromJson(jsonEncode(doc)),
        throwsFormatException,
      );
    }

    Map<String, dynamic> selected(List rows) => rows.firstWhere(
      (r) =>
          r['case_id'] == 'writer-1-mixed-prose' &&
          r['scope'] == 'selected-line',
    );
    reject((d, r) => d['version'] = 2);
    reject((d, r) => r.removeLast());
    reject((d, r) => r[0] = r[1]);
    reject((d, r) => r[0]['scope'] = 'unknown');
    reject(
      (d, r) => r.firstWhere((r) => r['status'] == 'pending')['elapsed_ms'] = 1,
    );
    reject((d, r) => r[0]['offline'] = false);
    reject((d, r) => r[0]['elapsed_ms'] = -1);
    reject((d, r) => r[0]['recognition_status'] = 'failed');
    reject((d, r) => r[0]['candidates'] = ['F = mg', 'F = mg']);
    reject((d, r) => r[0]['candidates'] = ['x' * 12001]);
    reject((d, r) => r[0]['correction_needed'] = 'yes');
    reject((d, r) => selected(r)['ink_id'] = 'other');
    reject((d, r) => selected(r)['build'] = 'different');
    reject((d, r) => selected(r)['model'] = 'different');
    reject((d, r) => selected(r)['visual_evidence'] = '');
    reject((d, r) {
      final w = r.firstWhere(
        (x) =>
            x['case_id'] == 'writer-1-mixed-prose' &&
            x['scope'] == 'whole-page',
      );
      final id = w['case_id'];
      w.clear();
      w.addAll({'case_id': id, 'scope': 'whole-page', 'status': 'pending'});
    });
  });

  test('file reader accepts only chosen bounded UTF-8 JSON', () async {
    final dir = await Directory.systemTemp.createTemp(
      'swordnote-diagnostics-test',
    );
    try {
      Future<XFile> file(String name, List<int> bytes) async {
        final f = File('${dir.path}/$name');
        await f.writeAsBytes(bytes);
        return XFile(f.path);
      }

      final bytes = utf8.encode(fixture().exportJson());
      final loaded = await DiagnosticFiles.readFile(
        await file('results.json', bytes),
      );
      expect(loaded.count, 4);
      await expectLater(
        DiagnosticFiles.readFile(await file('results.txt', bytes)),
        throwsFormatException,
      );
      await expectLater(
        DiagnosticFiles.readFile(await file('empty.json', [])),
        throwsFormatException,
      );
      await expectLater(
        DiagnosticFiles.readFile(await file('bad.json', [255])),
        throwsFormatException,
      );
      final big = File('${dir.path}/large.json');
      final handle = await big.open(mode: FileMode.write);
      await handle.truncate(DiagnosticFiles.maxBytes + 1);
      await handle.close();
      await expectLater(
        DiagnosticFiles.readFile(XFile(big.path)),
        throwsFormatException,
      );
    } finally {
      await dir.delete(recursive: true);
    }
  });

  testWidgets(
    'reopen previews and preserves session on cancel or failure; summary and re-export preserve reported rows',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final files = _Files()..incoming = fixture();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            diagnosticFilesProvider.overrideWithValue(files),
            modelServiceProvider.overrideWith(
              (_) => throw StateError('Review must not call model'),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HandwritingDiagnosticsScreen(),
                      ),
                    ),
                    child: const Text('Open diagnostics'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open diagnostics'));
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await Scrollable.ensureVisible(tester.element(f), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Reopen saved results');
      expect(find.text('Reopen diagnostic results?'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(find.text('0 reported runs · 30 pending'), findsOneWidget);
      await tap('Reopen saved results');
      await tester.tap(find.text('Open results'));
      await tester.pumpAndSettle();
      expect(find.text('4 reported runs · 26 pending'), findsOneWidget);
      await tap('Results summary');
      expect(find.text('Top candidate match: 0 / 3'), findsOneWidget);
      expect(find.text('Top candidate match: 1 / 1'), findsOneWidget);
      expect(find.text('Top candidate recovered: 1 · Lost: 0'), findsOneWidget);
      files.broken = true;
      await tap('Reopen saved results');
      expect(find.text('4 reported runs · 26 pending'), findsOneWidget);
      expect(
        find.textContaining('Current results were not changed'),
        findsOneWidget,
      );
      await tap('Review & export JSON');
      await tester.tap(find.text('Save JSON'));
      await tester.pumpAndSettle();
      expect(jsonDecode(files.saved!), jsonDecode(fixture().exportJson()));
      files.broken = false;
      files.incoming = DiagnosticSession();
      await tap('Reopen saved results');
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(find.text('4 reported runs · 26 pending'), findsOneWidget);
      await tap('No');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Leave unsaved results?'), findsOneWidget);
      await tester.tap(find.text('Keep working'));
      await tester.pumpAndSettle();
      expect(find.byType(HandwritingDiagnosticsScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard and leave'));
      await tester.pumpAndSettle();
      expect(find.text('Open diagnostics'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
