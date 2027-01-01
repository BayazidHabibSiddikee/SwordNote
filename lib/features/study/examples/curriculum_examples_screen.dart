import 'package:flutter/material.dart';

import 'curriculum_examples.dart';

class CurriculumExamplesScreen extends StatefulWidget {
  const CurriculumExamplesScreen({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  State<CurriculumExamplesScreen> createState() =>
      _CurriculumExamplesScreenState();
}

class _CurriculumExamplesScreenState extends State<CurriculumExamplesScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  final _scroll = ScrollController();
  ExampleLevel? _level;
  ExampleSubject? _subject;
  bool _modelOnly = false;
  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback fn) {
    setState(fn);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clear() => _change(() {
    _query.clear();
    _level = null;
    _subject = null;
    _modelOnly = false;
  });
  Widget _filter<T>({
    required String label,
    required String key,
    required T? value,
    required Iterable<T> choices,
    required String Function(T) format,
    required void Function(T?) choose,
  }) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T?>(
        key: ValueKey(key),
        isExpanded: true,
        value: value,
        items: [
          const DropdownMenuItem(value: null, child: Text('All')),
          for (final v in choices)
            DropdownMenuItem(
              value: v,
              child: Text(format(v), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: choose,
      ),
    ),
  );
  Future<void> _open(CurriculumExampleMatch match) async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => _ExampleDetail(match: match)),
    );
    if (mounted && selected != null) Navigator.of(context).pop(selected);
  }

  @override
  Widget build(BuildContext context) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final hasFilters =
        _query.text.trim().isNotEmpty ||
        _level != null ||
        _subject != null ||
        _modelOnly;
    final matches = CurriculumExamples.search(
      _query.text,
      level: _level,
      subject: _subject,
      modelOnly: _modelOnly,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Textbook-style examples')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.all(phoneLayout ? 12 : 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: matches.isEmpty ? 2 : matches.length + 1,
              itemBuilder: (context, i) {
                if (i == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        phoneLayout
                            ? 'Worked examples'
                            : 'Find a worked example',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        phoneLayout
                            ? 'Original STEM questions with clear worked steps.'
                            : 'Original examples across Grade 1 to introductory college. '
                                'Levels are approximate international learning stages, '
                                'not a school-specific syllabus.',
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('example-search'),
                        controller: _query,
                        decoration: InputDecoration(
                          labelText: 'Search topic, formula or question',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _query.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () => _change(_query.clear),
                                  tooltip: 'Clear example search',
                                  icon: const Icon(Icons.clear),
                                ),
                        ),
                        onChanged: (_) => _change(() {}),
                      ),
                      const SizedBox(height: 4),
                      Builder(
                        builder: (context) {
                          final level = _filter<ExampleLevel>(
                            key: 'example-level',
                            label: 'Learning level',
                            value: _level,
                            choices: ExampleLevel.values,
                            format: (v) => v.label,
                            choose: (v) => _change(() => _level = v),
                          );
                          final subject = _filter<ExampleSubject>(
                            key: 'example-subject',
                            label: 'Subject',
                            value: _subject,
                            choices: ExampleSubject.values,
                            format: (v) => v.label,
                            choose: (v) => _change(() => _subject = v),
                          );
                          final modelOnly = CheckboxListTile(
                            key: const ValueKey('examples-model-only'),
                            title: const Text(
                              'Only examples with an interactive model',
                            ),
                            contentPadding: EdgeInsets.zero,
                            value: _modelOnly,
                            onChanged: (v) =>
                                _change(() => _modelOnly = v ?? false),
                          );
                          final guidance = const Text(
                            'A matching question is the same bank question; a matching model may use different example values. Related practice is a suggestion, not an answer to your writing.',
                          );
                          if (phoneLayout) {
                            return ExpansionTile(
                              key: const ValueKey('examples-mobile-filters'),
                              initiallyExpanded: hasFilters,
                              maintainState: true,
                              tilePadding: EdgeInsets.zero,
                              title: const Text('Filters'),
                              subtitle: Text(
                                '${_level?.label ?? 'All levels'} · ${_subject?.label ?? 'All subjects'}${_modelOnly ? ' · Interactive models' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              childrenPadding: const EdgeInsets.only(bottom: 8),
                              children: [
                                level,
                                const SizedBox(height: 8),
                                subject,
                                modelOnly,
                                guidance,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LayoutBuilder(
                                builder: (context, c) => c.maxWidth >= 500
                                    ? Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(child: level),
                                          const SizedBox(width: 8),
                                          Expanded(child: subject),
                                        ],
                                      )
                                    : Column(
                                        children: [
                                          level,
                                          const SizedBox(height: 8),
                                          subject,
                                        ],
                                      ),
                              ),
                              modelOnly,
                              guidance,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          '${matches.length} examples · ${matches.where((m) => m.example.hasModel).length} with model links',
                          key: const ValueKey('example-count'),
                        ),
                      ),
                      if (_query.text.trim().isNotEmpty && matches.isNotEmpty)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            matches.any((m) => m.kind.direct)
                                ? '${matches.where((m) => m.kind == ExampleMatchKind.question).length} matching questions · ${matches.where((m) => m.kind == ExampleMatchKind.model).length} matching models · ${matches.where((m) => m.kind == ExampleMatchKind.related).length} related'
                                : 'No direct match. These are related practice suggestions only.',
                            key: const ValueKey('example-match-summary'),
                          ),
                        ),
                      if (!phoneLayout || hasFilters)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _clear,
                            child: const Text('Clear filters'),
                          ),
                        ),
                    ],
                  );
                if (matches.isEmpty)
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _query.text.length > 512
                          ? 'Search is too long. Shorten it to one topic or question.'
                          : 'No related examples found. Try a shorter topic, a formula, or clear filters.',
                      key: const ValueKey('examples-empty'),
                    ),
                  );
                final match = matches[i - 1];
                final e = match.example;
                return Card(
                  child: ListTile(
                    key: ValueKey('example-${e.id}'),
                    title: Text(
                      e.title,
                      maxLines: phoneLayout ? 2 : null,
                      overflow: phoneLayout ? TextOverflow.ellipsis : null,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${e.level.label} · ${e.subject.label}'),
                        if (match.kind != ExampleMatchKind.browse)
                          Text(
                            match.kind.label,
                            key: ValueKey('example-match-${e.id}'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        Text(
                          e.problem,
                          maxLines: phoneLayout ? 2 : 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          e.hasModel
                              ? 'Interactive model link'
                              : 'Worked example only',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(match),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ExampleDetail extends StatefulWidget {
  const _ExampleDetail({required this.match});
  final CurriculumExampleMatch match;
  @override
  State<_ExampleDetail> createState() => _ExampleDetailState();
}

class _ExampleDetailState extends State<_ExampleDetail> {
  bool _revealed = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.match.example;
    return Scaffold(
      appBar: AppBar(title: const Text('Worked example')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${e.level.label} · ${e.subject.label}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Text(e.title, style: Theme.of(context).textTheme.headlineSmall),
                if (widget.match.kind != ExampleMatchKind.browse)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(switch (widget.match.kind) {
                      ExampleMatchKind.question =>
                        'Matching question: this is the same bank question.',
                      ExampleMatchKind.model => 'Matching model: review this example’s own question and values before using its solution.',
                      _ => 'Related practice: this example may have different values or assumptions. It is not a solution to your writing.',
                    }, key: const ValueKey('example-detail-match')),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Question',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SelectableText(
                  e.problem,
                  key: const ValueKey('example-problem'),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('reveal-example-solution'),
                  onPressed: () => setState(() => _revealed = !_revealed),
                  icon: Icon(
                    _revealed ? Icons.visibility_off : Icons.visibility,
                  ),
                  label: Text(
                    _revealed
                        ? 'Hide worked solution'
                        : 'Reveal worked solution',
                  ),
                ),
                if (_revealed)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(
                        e.worked,
                        key: const ValueKey('example-solution'),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.55,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (e.hasModel) ...[
                  Text(
                    'Explore a supported model',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(e.modelInstruction!),
                  const SizedBox(height: 8),
                  SelectableText(e.modelInput!),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('load-example-model'),
                    onPressed: () => Navigator.pop(context, e.modelInput),
                    icon: const Icon(Icons.science_outlined),
                    label: const Text('Load model input'),
                  ),
                  const Text(
                    'This opens the validated model input for review; it does not replace your original notebook.',
                  ),
                ] else
                  const Text(
                    'Worked example only. An interactive model for this question is not implemented yet.',
                    key: ValueKey('example-no-model'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
