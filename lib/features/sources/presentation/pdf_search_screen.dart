import 'package:flutter/material.dart';

import '../data/pdf_source_importer.dart';
import '../data/pdf_text_search.dart';

class PdfSearchScreen extends StatefulWidget {
  const PdfSearchScreen({super.key, required this.session});
  final PdfStudySession session;

  @override
  State<PdfSearchScreen> createState() => _PdfSearchScreenState();
}

class _PdfSearchScreenState extends State<PdfSearchScreen> {
  final _query = TextEditingController();
  bool _busy = false, _cancel = false;
  int _completed = 0;
  PdfSearchResult? _result;
  String? _error;

  @override
  void dispose() {
    _cancel = true;
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _cancel = false;
      _completed = 0;
      _result = null;
      _error = null;
    });
    try {
      final result = await searchStudyPdf(
        widget.session,
        _query.text,
        isCancelled: () => _cancel || !mounted,
        onProgress: (n) {
          if (mounted) setState(() => _completed = n);
        },
      );
      if (mounted) setState(() => _result = result);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Search failed. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final count = widget.session.pageCount;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Search PDF')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.session.filename),
            const Text(
              'Searches extracted text on each physical page, offline. No OCR or cross-line matching.',
            ),
            TextField(
              key: const ValueKey('pdf-search-query'),
              controller: _query,
              enabled: !_busy,
              maxLength: 120,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Find a word or phrase',
              ),
              onChanged: (_) => setState(() {
                _result = null;
                _error = null;
              }),
              onSubmitted: (_) => _search(),
            ),
            if (_busy) ...[
              LinearProgressIndicator(value: _completed / count),
              Text('Checked $_completed of $count pages'),
              OutlinedButton(
                onPressed: _cancel
                    ? null
                    : () => setState(() => _cancel = true),
                child: Text(
                  _cancel ? 'Stopping after current page…' : 'Cancel search',
                ),
              ),
            ] else
              FilledButton.icon(
                onPressed: _search,
                icon: const Icon(Icons.search),
                label: const Text('Search all pages'),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (result != null) ...[
              const SizedBox(height: 12),
              Text(
                '${result.matchingLines} matching lines · ${result.pagesRead} of $count pages checked',
              ),
              if (result.cancelled)
                const Text('Search stopped. Results are partial.'),
              if (result.noTextPages.isNotEmpty)
                Text(
                  'No extractable text on pages: ${result.noTextPages.join(', ')}. Scanned pages need OCR.',
                ),
              if (result.failedPages.isNotEmpty)
                Text(
                  'Could not search pages: ${result.failedPages.join(', ')}. Results may be incomplete.',
                ),
              if (result.matchingLines > result.hits.length)
                const Text(
                  'Showing the first 100 matching lines. Refine your search for more specific results.',
                ),
              if (result.hits.isEmpty)
                const Text('No matches in searched text.'),
              for (final hit in result.hits)
                Card(
                  child: ListTile(
                    title: Text(
                      'Page ${hit.page} · extracted line ${hit.line}',
                    ),
                    subtitle: Text(hit.snippet),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).pop(hit),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
