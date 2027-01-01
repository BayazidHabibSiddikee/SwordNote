import 'package:flutter/material.dart';

import 'visualization_catalog.dart';

class VisualizationCatalogScreen extends StatefulWidget {
  const VisualizationCatalogScreen({super.key});
  @override
  State<VisualizationCatalogScreen> createState() =>
      _VisualizationCatalogScreenState();
}

class _VisualizationCatalogScreenState
    extends State<VisualizationCatalogScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  VisualSubject? _subject;
  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  IconData _icon(VisualSubject subject) => switch (subject) {
    VisualSubject.physics => Icons.science_outlined,
    VisualSubject.electrical => Icons.electrical_services_outlined,
    VisualSubject.chemistry => Icons.biotech_outlined,
    VisualSubject.biology => Icons.eco_outlined,
    VisualSubject.mathematics => Icons.functions,
    VisualSubject.data => Icons.scatter_plot_outlined,
    VisualSubject.measurement => Icons.straighten,
  };
  @override
  Widget build(BuildContext context) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final matches = VisualizationCatalog.find(_search.text, _subject);
    return Scaffold(
      appBar: AppBar(title: const Text('Visualization library')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              itemCount: matches.isEmpty ? 2 : matches.length + 1,
              itemBuilder: (context, i) {
                if (i == 0)
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          phoneLayout
                              ? 'Choose an offline model and adapt its example to your values.'
                              : 'Choose a supported model, then edit the example using your own values. Every model works offline.',
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          key: const ValueKey('catalog-search'),
                          controller: _search,
                          onChanged: (_) => _change(() {}),
                          decoration: InputDecoration(
                            labelText: phoneLayout
                                ? 'Search models'
                                : 'Search topics, formulas or model names',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () => _change(_search.clear),
                                    icon: const Icon(Icons.clear),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: const Text('All'),
                                  selected: _subject == null,
                                  onSelected: (_) =>
                                      _change(() => _subject = null),
                                ),
                              ),
                              for (final subject in VisualSubject.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    key: ValueKey('catalog-${subject.name}'),
                                    label: Text(subject.label),
                                    selected: _subject == subject,
                                    onSelected: (_) =>
                                        _change(() => _subject = subject),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            '${matches.length} supported ${matches.length == 1 ? 'model' : 'models'}',
                          ),
                        ),
                      ],
                    ),
                  );
                if (matches.isEmpty)
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No supported model matches this search.'),
                          const Text(
                            'Try a different topic or clear the filters. Unsupported questions are not automatically simulated.',
                          ),
                          TextButton(
                            onPressed: () => _change(() {
                              _search.clear();
                              _subject = null;
                            }),
                            child: const Text('Reset filters'),
                          ),
                        ],
                      ),
                    ),
                  );
                final entry = matches[i - 1];
                return Card(
                  child: Padding(
                    padding: EdgeInsets.all(phoneLayout ? 10 : 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_icon(entry.subject)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${entry.subject.label} · ${entry.saveable ? 'Saveable from a notebook' : 'Explore only'}',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.description,
                          maxLines: phoneLayout ? 2 : null,
                          overflow:
                              phoneLayout ? TextOverflow.ellipsis : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.example,
                          maxLines: phoneLayout ? 2 : null,
                          overflow:
                              phoneLayout ? TextOverflow.ellipsis : null,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton.tonal(
                            key: ValueKey('catalog-use-${entry.id}'),
                            onPressed: () =>
                                Navigator.pop(context, entry.example),
                            child: const Text('Use example'),
                          ),
                        ),
                      ],
                    ),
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
