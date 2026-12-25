import 'package:flutter/material.dart';

import 'written_measurement_problem.dart';

class OriginalMeasurementQuestion extends StatelessWidget {
  const OriginalMeasurementQuestion({super.key, required this.problem});
  final WrittenMeasurementProblem problem;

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
            key: const ValueKey('original-measurement-question'),
          ),
          Text(
            problem.request,
            key: const ValueKey('original-measurement-values'),
          ),
          const Text(
            'The live calculation uses editable values. Reset original restores the written question inputs.',
          ),
        ],
      ),
    ),
  );
}
