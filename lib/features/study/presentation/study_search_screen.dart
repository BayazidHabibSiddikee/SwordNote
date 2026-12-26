import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../../canvas/presentation/canvas_screen.dart';
import '../../../providers/canvas_providers.dart';
import '../domain/study_search.dart';

class StudySearchScreen extends ConsumerWidget {
  const StudySearchScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authUserProvider);
    return account.when(
      skipLoadingOnReload: false,
      skipLoadingOnRefresh: false,
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Study search')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Study search')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(authUserProvider),
            child: const Text('Could not confirm account. Retry'),
          ),
        ),
      ),
      data: (user) => _ScopedSearch(key: ValueKey(user?.id), owner: user?.id),
    );
  }
}

class _ScopedSearch extends ConsumerStatefulWidget {
  const _ScopedSearch({super.key, required this.owner});
  final String? owner;
  @override
  ConsumerState<_ScopedSearch> createState() => _ScopedSearchState();
}

class _ScopedSearchState extends ConsumerState<_ScopedSearch> {
  final _query = TextEditingController();
  StudyMatchKind? _kind;
  StudySearchResult? _result;
  String? _error;
  bool _busy = false;
  int _generation = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _current(int token) =>
      mounted &&
      token == _generation &&
      ref.read(authUserProvider).asData != null &&
      ref.read(authUserProvider).asData?.value?.id == widget.owner;

  void _clear() => setState(() {
    _generation++;
    _busy = false;
    _result = null;
    _error = null;
  });

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    _clear();
    final token = _generation;
    final query = _query.text.trim();
    if (query.isEmpty) return;
    setState(() => _busy = true);
    try {
      final result = await StudySearch(
        ref.read(canvasRepositoryProvider),
      ).run(query, widget.owner, kind: _kind, current: () => _current(token));
      if (_current(token))
        setState(() {
          _result = result;
          _busy = false;
        });
    } catch (_) {
      if (_current(token))
        setState(() {
          _error = 'Could not search local notebooks. Try again.';
          _busy = false;
        });
    }
  }

  Future<void> _open(StudyMatch match) async {
    final token = _generation;
    try {
      final note = await ref
          .read(canvasRepositoryProvider)
          .getById(match.noteId, ownerId: widget.owner);
      if (!_current(token)) return;
      if (note == null ||
          (note.ownerUserId != null && note.ownerUserId != widget.owner)) {
        _clear();
        setState(
          () => _error = 'That notebook is no longer available. Search again.',
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              CanvasScreen(noteId: note.id, initialVisualPinId: match.pinId),
        ),
      );
      if (_current(token)) await _search();
    } catch (_) {
      if (_current(token)) {
        _clear();
        setState(() => _error = 'Could not open notebook. Search again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Study search')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Find a concept across notebooks',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Search saved titles, subjects, typed sections, recognized ink, card prompts, reading-source text and saved visualizations. Card answers and unextracted PDF pages are not searched. Everything stays on this device.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _query,
                  key: const ValueKey('study-search-query'),
                  maxLength: 120,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Keywords or formula',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => _clear(),
                  onSubmitted: (_) => _search(),
                ),
                DropdownButtonFormField<StudyMatchKind>(
                  initialValue: _kind,
                  hint: const Text('All study material'),
                  decoration: const InputDecoration(
                    labelText: 'Search category',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All study material'),
                    ),
                    for (final kind in StudyMatchKind.values)
                      DropdownMenuItem(value: kind, child: Text(kind.label)),
                  ],
                  onChanged: (kind) {
                    _clear();
                    setState(() => _kind = kind);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('study-search-submit'),
                  onPressed: _busy
                      ? _clear
                      : (_query.text.trim().isEmpty ? null : _search),
                  icon: Icon(_busy ? Icons.stop : Icons.search),
                  label: Text(_busy ? 'Cancel search' : 'Search'),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (result != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${result.matches.length} ${result.matches.length == 1 ? 'match' : 'matches'} · ${result.scanned} of ${result.totalNotes} notebooks checked',
                    key: const ValueKey('study-search-count'),
                  ),
                  if (result.limited)
                    const Text(
                      'Search limit reached: up to 100 newest notebooks and 100 matches. Older notebooks may not have been checked.',
                    ),
                  if (result.unavailable > 0)
                    Text(
                      '${result.unavailable} saved material reads unavailable; results may be incomplete.',
                    ),
                  if (result.matches.isEmpty)
                    const Text(
                      'No matching saved material in the checked notebooks.',
                    ),
                  for (final match in result.matches)
                    Card(
                      child: ListTile(
                        title: Text(
                          '${match.kind.label} · ${match.label}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              match.noteTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              match.excerpt,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              match.pinId == null
                                  ? 'Open containing notebook'
                                  : 'Find this saved visualization',
                            ),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(match),
                      ),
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
