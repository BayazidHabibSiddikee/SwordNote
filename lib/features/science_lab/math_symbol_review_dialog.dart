import 'package:flutter/material.dart';

/// Combines only the model's reported glyph options. No guessed substitutions,
/// case normalization, re-recognition or automatic formula acceptance.
class MathSymbolReviewDialog extends StatefulWidget {
  const MathSymbolReviewDialog({
    super.key,
    required this.original,
    required this.reviewed,
    required this.alternatives,
  });
  final String original;
  final String reviewed;
  final Map<int, List<String>> alternatives;

  @override
  State<MathSymbolReviewDialog> createState() => _MathSymbolReviewDialogState();
}

class _MathSymbolReviewDialogState extends State<MathSymbolReviewDialog> {
  late final Map<int, List<String>> _options;
  late final List<String> _draft;

  @override
  void initState() {
    super.initState();
    final positions = widget.alternatives.keys.toList()..sort();
    _options = {
      for (final index in positions)
        if (index >= 0 && index < widget.original.length)
          index: [
            widget.original[index],
            ...widget.alternatives[index]!
                .where(
                  (value) =>
                      value.length == 1 &&
                      RegExp(r'^[0-9A-Za-z+\-/]$').hasMatch(value) &&
                      value != widget.original[index],
                )
                .toSet(),
          ],
    }..removeWhere((_, choices) => choices.length < 2);
    final original = widget.original.split('');
    final reviewed = widget.reviewed.split('');
    final matching =
        reviewed.length == original.length &&
        original.asMap().entries.every(
          (e) => (_options[e.key] ?? [e.value]).contains(reviewed[e.key]),
        );
    _draft = matching ? reviewed : original;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Correct individual symbols'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose each unclear character. These are model suggestions, not confirmed readings.',
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            _draft.join(),
            key: const ValueKey('math-symbol-review-preview'),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 20),
          ),
        ),
        const SizedBox(height: 12),
        for (final entry in _options.entries) ...[
          Text('Symbol ${entry.key + 1}'),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final value in entry.value)
                ChoiceChip(
                  key: ValueKey('math-symbol-${entry.key}-$value'),
                  label: Text(value),
                  selected: _draft[entry.key] == value,
                  onSelected: (_) => setState(() => _draft[entry.key] = value),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const ValueKey('apply-math-symbol-review'),
        onPressed: _options.isEmpty
            ? null
            : () => Navigator.pop(context, _draft.join()),
        child: const Text('Use reading'),
      ),
    ],
  );
}
