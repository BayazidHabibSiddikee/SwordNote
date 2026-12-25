import 'package:flutter/material.dart';

import 'written_chemistry_problem.dart';

/// Original data is read-only; worksheet inputs remain independently editable.
class OriginalChemistryQuestion extends StatelessWidget {
  const OriginalChemistryQuestion({
    super.key,
    required this.problem,
    required this.onReset,
  });
  final WrittenChemistryProblem problem;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Original question',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SelectableText(
            problem.source,
            key: const ValueKey('original-chemistry-question'),
          ),
          Text(
            problem.request,
            key: const ValueKey('original-chemistry-values'),
          ),
          const Text(
            'The calculation uses the editable values below. Reset to restore the exact original question values.',
          ),
          TextButton(
            key: const ValueKey('reset-written-chemistry-values'),
            onPressed: onReset,
            child: const Text('Reset question values'),
          ),
        ],
      ),
    ),
  );
}
