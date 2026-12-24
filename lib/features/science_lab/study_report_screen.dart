import 'package:flutter/material.dart';

import '../canvas/models/study_content.dart';
import 'study_report.dart';

class StudyReportScreen extends StatefulWidget {
  const StudyReportScreen({
    super.key,
    required this.report,
    required this.onSave,
  });

  final StudyReport report;
  final Future<void> Function(StudySection) onSave;

  @override
  State<StudyReportScreen> createState() => _StudyReportScreenState();
}

class _StudyReportScreenState extends State<StudyReportScreen> {
  final _reflection = TextEditingController();
  bool _saving = false, _confirming = false;
  String? _error;

  @override
  void dispose() {
    _reflection.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !widget.report.fitsSection) return;
    final StudySection section;
    try {
      section = widget.report.section(_reflection.text);
    } on FormatException {
      setState(
        () => _error = 'The report is too long for one section. Shorten your reflection; the evidence is retained.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(section);
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not add report. Check notebook storage and retry. Your reflection is retained.';
        });
      }
    }
  }

  Future<void> _leave(bool didPop, Object? _) async {
    if (didPop || _saving || _confirming || _reflection.text.isEmpty) return;
    _confirming = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved reflection?'),
        content: const Text('Your saved visualization stays unchanged.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (mounted && discard == true) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && _reflection.text.isEmpty,
    onPopInvokedWithResult: _leave,
    child: Scaffold(
      appBar: AppBar(title: const Text('Study report')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.report.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Computed from saved inputs, not new experimental measurements. Add your own interpretation below.',
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('report-reflection'),
                  controller: _reflection,
                  onChanged: (_) => setState(() {}),
                  enabled: !_saving && widget.report.fitsSection,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: widget.report.reflectionLimit == 0
                      ? null
                      : widget.report.reflectionLimit,
                  decoration: const InputDecoration(
                    labelText: 'Your observations and conclusion',
                    hintText: 'What changed? Why? What would you test next?',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const ValueKey('save-study-report'),
                  onPressed: _saving || !widget.report.fitsSection
                      ? null
                      : _save,
                  icon: const Icon(Icons.note_add_outlined),
                  label: Text(_saving ? 'Adding…' : 'Add to notebook'),
                ),
                if (!widget.report.fitsSection)
                  const Text(
                    'The full evidence cannot fit one notebook section. Create reports for each study separately; nothing has been shortened or saved.',
                  ),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  'Saved evidence',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SelectableText(widget.report.evidence),
                const SizedBox(height: 16),
                const Text(
                  'The report becomes an editable typed section. Your original visualization and handwriting are unchanged.',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
