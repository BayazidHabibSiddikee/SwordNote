import 'package:flutter/material.dart';

import 'category_counts.dart';
import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';

class CategoryCountsScreen extends StatefulWidget {
  const CategoryCountsScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final CategoryCounts initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<CategoryCountsScreen> createState() => _CategoryCountsScreenState();
}

class _CategoryCountsScreenState extends State<CategoryCountsScreen> {
  late final _rows = TextEditingController(text: widget.initial.lines);
  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CategoryCounts? chart;
    String? error;
    try {
      chart = CategoryCounts.parse('Counts: ${_rows.text}');
    } on FormatException catch (e) {
      error = e.message;
    }
    final s = chart;
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Category counts')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.categoryCounts(
                          source: widget.source!,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Compare categories',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Enter labeled counts from a survey, observation or classroom exercise. Edit the names or counts to see the chart update.',
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('counts-editor'),
                  controller: _rows,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Category = count',
                    helperText: 'Separate categories with commas.',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                if (s == null)
                  Text(
                    error ?? 'Invalid counts',
                    key: const ValueKey('counts-invalid'),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.summary,
                            key: const ValueKey('counts-total'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            s.leaderDescription,
                            key: const ValueKey('counts-leader'),
                          ),
                          Text(
                            'Largest − smallest: ${s.gap}',
                            key: const ValueKey('counts-gap'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Count chart · scale 0 to ${s.largest}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final row in s.rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(row.label)),
                              const SizedBox(width: 8),
                              Text(
                                '${row.count}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            label: '${row.label}: ${row.count} responses',
                            child: ExcludeSemantics(
                              child: SizedBox(
                                height: 24,
                                width: double.infinity,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: color.surfaceContainerHighest,
                                    border: Border.all(color: color.outline),
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      key: ValueKey('counts-bar-${row.label}'),
                                      widthFactor: s.largest == 0
                                          ? 0
                                          : row.count / s.largest,
                                      heightFactor: 1,
                                      child: ColoredBox(color: color.primary),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Text(
                    'All bars start at zero on the same count scale. Responses are not necessarily distinct people. No regression or continuous x-axis is implied.',
                  ),
                  const SizedBox(height: 12),
                  if (s.total <= 50 && s.largest <= 20) ...[
                    Text(
                      'Picture chart · one dot = one response',
                      key: const ValueKey('counts-picture-chart'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final row in s.rows)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${row.label}: ${row.count}'),
                            Semantics(
                              label: '${row.count} dots for ${row.label}',
                              child: ExcludeSemantics(
                                child: Wrap(
                                  key: ValueKey('counts-dots-${row.label}'),
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: [
                                    for (var i = 0; i < row.count; i++)
                                      Icon(
                                        Icons.circle,
                                        size: 16,
                                        color: color.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    'Counts table',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final row in s.rows)
                    Row(
                      children: [
                        Expanded(child: Text(row.label)),
                        const SizedBox(width: 8),
                        Text('${row.count}'),
                      ],
                    ),
                  const Divider(),
                  Row(
                    children: [
                      const Expanded(child: Text('Total')),
                      Text('${s.total}'),
                    ],
                  ),
                ],
                if (widget.source == null || widget.onSave == null)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('Open from a notebook to save this chart.'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
