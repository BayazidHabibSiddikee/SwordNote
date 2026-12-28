import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data_csv_import.dart';

class DataCsvImportScreen extends StatefulWidget {
  const DataCsvImportScreen({super.key});
  @override
  State<DataCsvImportScreen> createState() => _DataCsvImportScreenState();
}

class _DataCsvImportScreenState extends State<DataCsvImportScreen> {
  final _text = TextEditingController();
  bool _header = false;
  DataCsvImport? _review;
  String? _error;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _invalidate() {
    setState(() {
      _review = null;
      _error = null;
    });
  }

  void _parse() {
    FocusScope.of(context).unfocus();
    setState(() {
      _review = null;
      _error = null;
      try {
        _review = DataCsvImport.parse(_text.text, hasHeader: _header);
      } on FormatException catch (e) {
        _error = e.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _review;
    return Scaffold(
      appBar: AppBar(title: const Text('Paste CSV measurements')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton.icon(
            key: const ValueKey('csv-use'),
            onPressed: r == null ? null : () => Navigator.of(context).pop(r),
            icon: const Icon(Icons.analytics_outlined),
            label: Text(
              r == null
                  ? 'Review rows first'
                  : 'Analyze ${r.study.points.length} pairs',
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text(
                  'Import paired observations',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Paste exactly two comma-separated columns from a spreadsheet. Choose whether the first row contains labels. Nothing is sent online.',
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('csv-input'),
                  controller: _text,
                  minLines: 5,
                  maxLines: 9,
                  maxLength: DataCsvImport.maxChars,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  decoration: const InputDecoration(
                    labelText: 'CSV text',
                    hintText: DataCsvImport.example,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => _invalidate(),
                ),
                CheckboxListTile(
                  key: const ValueKey('csv-header'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('First row contains column labels'),
                  value: _header,
                  onChanged: (value) {
                    _header = value ?? false;
                    _invalidate();
                  },
                ),
                const Text(
                  '2–80 complete data rows; decimal numbers only. A malformed, missing or extra cell blocks the whole import. No automatic header guessing, unit conversion or row omission.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('csv-review'),
                  onPressed: _parse,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Review parsed rows'),
                ),
                if (_error != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      key: const ValueKey('csv-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (r != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${r.study.points.length} valid pairs',
                    key: const ValueKey('csv-count'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Horizontal: ${r.xLabel.isEmpty ? '(unlabelled x)' : r.xLabel} · Vertical: ${r.yLabel.isEmpty ? '(unlabelled y)' : r.yLabel}',
                  ),
                  const Text(
                    'Check every row. Original order and duplicate observations are kept.',
                  ),
                  for (final (i, p) in r.study.points.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Text('${i + 1 + (r.hasHeader ? 1 : 0)}'),
                      title: Text(
                        '(${p.x}, ${p.y})',
                        key: ValueKey('csv-point-$i'),
                      ),
                    ),
                  const Text(
                    'Analyze creates a separate study. The existing notebook and any previous study draft stay unchanged.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
