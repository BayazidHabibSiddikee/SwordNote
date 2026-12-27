import 'package:flutter/material.dart';

/// Common result surface for a graph-first study. Keep the main sections
/// in reading order: graph, equation, explanation, then exploratory tools.
class StudyResultSection extends StatelessWidget {
  const StudyResultSection({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}
