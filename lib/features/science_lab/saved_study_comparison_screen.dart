import 'package:flutter/material.dart';

import 'saved_study_index.dart';
import 'saved_study_comparison.dart';
import 'study_report.dart';
import 'study_report_screen.dart';
import '../canvas/models/study_content.dart';

String _number(double? value) => value == null ? 'Undefined' : value.toString();

class SavedStudyComparisonScreen extends StatefulWidget {
  const SavedStudyComparisonScreen({
    super.key,
    required this.entries,
    this.onAddReport,
  });
  final List<SavedStudyEntry> entries;
  final Future<void> Function(StudySection)? onAddReport;
  @override
  State<SavedStudyComparisonScreen> createState() =>
      _SavedStudyComparisonScreenState();
}

class _SavedStudyComparisonScreenState
    extends State<SavedStudyComparisonScreen> {
  SavedStudyEntry? _a, _b;
  SavedStudyComparison? _comparison;
  StudyReport? _reportA, _reportB;
  void _update() {
    final a = _a, b = _b;
    _comparison = a != null && b != null
        ? SavedStudyComparison.compare(a, b)
        : null;
    _reportA = a == null ? null : StudyReport.fromEntry(a);
    _reportB = b == null ? null : StudyReport.fromEntry(b);
  }

  Future<void> _choose(bool first) async {
    final excluded = first ? _b?.pin.id : _a?.pin.id;
    final choices = widget.entries
        .where((e) => e.available && e.pin.id != excluded)
        .toList(growable: false);
    final chosen = await Navigator.of(context).push<SavedStudyEntry>(
      MaterialPageRoute(
        builder: (_) =>
            _StudyPicker(entries: choices, label: first ? 'A' : 'B'),
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      if (first) {
        _a = chosen;
      } else {
        _b = chosen;
      }
      _update();
    });
  }

  Future<void> _createReport(SavedStudyComparison comparison) async {
    final onSave = widget.onAddReport;
    if (onSave == null) return;
    final report = StudyReport.fromComparison(comparison);
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StudyReportScreen(report: report, onSave: onSave),
      ),
    );
    if (mounted && added == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Comparison report added to typed study sections.'),
        ),
      );
    }
  }

  Widget _selection(String label, SavedStudyEntry? entry, bool first) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Study $label', style: Theme.of(context).textTheme.titleMedium),
          if (entry != null) ...[
            Text(entry.title, style: Theme.of(context).textTheme.titleMedium),
            Text(entry.subtitle),
            Text(
              'Saved ${entry.pin.createdAt.toLocal().toString().split('.').first}',
            ),
          ],
          OutlinedButton.icon(
            key: ValueKey('compare-select-$label'),
            onPressed: () => _choose(first),
            icon: const Icon(Icons.search),
            label: Text(
              entry == null ? 'Choose study $label' : 'Change study $label',
            ),
          ),
        ],
      ),
    ),
  );
  Widget _row(StudyComparisonRow row) => Card(
    key: ValueKey('comparison-metric-${row.a.key}'),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(row.a.label, style: Theme.of(context).textTheme.titleMedium),
          if (row.a.unit.isNotEmpty) Text('Unit: ${row.a.unit}'),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('A'),
                    SelectableText(
                      _number(row.a.value),
                      key: ValueKey('comparison-a-${row.a.key}'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('B'),
                    SelectableText(
                      _number(row.b.value),
                      key: ValueKey('comparison-b-${row.a.key}'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            row.delta == null
                ? 'B − A: unavailable'
                : 'B − A: ${_number(row.delta)}${row.a.unit.isEmpty ? '' : ' ${row.a.unit}'}',
            key: ValueKey('comparison-delta-${row.a.key}'),
          ),
        ],
      ),
    ),
  );
  Widget _evidence(String label, StudyReport report) => Card(
    child: ExpansionTile(
      key: ValueKey('comparison-evidence-$label'),
      title: Text('Study $label: ${report.title}'),
      childrenPadding: const EdgeInsets.all(12),
      children: [SelectableText(report.evidence)],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final c = _comparison;
    return Scaffold(
      appBar: AppBar(title: const Text('Compare saved studies')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Choose two saved studies from this notebook. Their original inputs and ink stay untouched.',
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) =>
                        constraints.maxWidth >= 560
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _selection('A', _a, true)),
                              const SizedBox(width: 8),
                              Expanded(child: _selection('B', _b, false)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _selection('A', _a, true),
                              _selection('B', _b, false),
                            ],
                          ),
                  ),
                  if (c == null)
                    const Text(
                      'Select two different available studies to compare.',
                    )
                  else ...[
                    OutlinedButton.icon(
                      key: const ValueKey('compare-swap'),
                      onPressed: () => setState(() {
                        final a = _a;
                        _a = _b;
                        _b = a;
                        _update();
                      }),
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Swap A and B'),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          c.explanation,
                          key: const ValueKey('comparison-explanation'),
                        ),
                      ),
                    ),
                    if (widget.onAddReport != null)
                      FilledButton.icon(
                        key: const ValueKey('create-comparison-report'),
                        onPressed: () => _createReport(c),
                        icon: const Icon(Icons.description_outlined),
                        label: const Text('Create comparison report'),
                      ),
                    if (c.comparable) ...[
                      const Text(
                        'Differences are B minus A. Several inputs can change at once; a difference does not isolate cause or prove a relationship. Values are calculated at each saved state.',
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Saved inputs',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final row in c.rows.where((r) => !r.a.output))
                        _row(row),
                      const SizedBox(height: 12),
                      Text(
                        'Calculated results',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final row in c.rows.where((r) => r.a.output))
                        _row(row),
                    ],
                  ],
                  if (_reportA != null || _reportB != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Individual evidence',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (_reportA != null) _evidence('A', _reportA!),
                    if (_reportB != null) _evidence('B', _reportB!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StudyPicker extends StatefulWidget {
  const _StudyPicker({required this.entries, required this.label});
  final List<SavedStudyEntry> entries;
  final String label;
  @override
  State<_StudyPicker> createState() => _StudyPickerState();
}

class _StudyPickerState extends State<_StudyPicker> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = filterSavedStudies(widget.entries, query: _search.text);
    return Scaffold(
      appBar: AppBar(title: Text('Choose study ${widget.label}')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _search,
                key: const ValueKey('compare-search'),
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Search saved studies',
                  prefixIcon: Icon(Icons.search),
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? const Center(child: Text('No matching available studies.'))
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final entry = visible[index];
                        return Card(
                          child: ListTile(
                            key: ValueKey('compare-choice-${entry.pin.id}'),
                            title: Text(entry.title),
                            subtitle: Text(
                              '${entry.subject.label} · ${entry.subtitle}\nSaved ${entry.pin.createdAt.toLocal().toString().split('.').first}',
                              maxLines: 5,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => Navigator.of(context).pop(entry),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
