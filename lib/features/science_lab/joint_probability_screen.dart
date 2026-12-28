import 'package:flutter/material.dart';

import 'joint_probability_study.dart';
import 'vector_span_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class JointProbabilityScreen extends StatefulWidget {
  const JointProbabilityScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final JointProbabilityStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<JointProbabilityScreen> createState() => _JointProbabilityState();
}

class _JointProbabilityState extends State<JointProbabilityScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  JointProbabilityStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _calculate() {
    _study = null;
    _snapshot = null;
    _error = null;
    try {
      final s = JointProbabilityStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.jointProbability(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Joint probability')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: _snapshot,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Two discrete random variables',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Rows are X values; columns are Y values. Enter exact probabilities summing to 1, or explicitly enter nonnegative integer counts to study empirical relative frequencies. Select a cell to inspect its joint and conditional probabilities.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('joint-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Joint probability request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('joint-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Calculate probability table'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            if (s.kind == JointInputKind.counts)
              SelectableText(
                'Original observation count: ${s.total}. Heatmap displays count / total, not raw counts.',
                key: const ValueKey('joint-counts'),
              ),
            const Text(
              'Darker cells represent larger probabilities on a fixed 0–1 scale. Scroll horizontally if needed. Exact fractions remain visible; outlined cell is selected.',
            ),
            SingleChildScrollView(
              key: const ValueKey('joint-heatmap-scroll'),
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const FixedColumnWidth(90),
                border: TableBorder.all(color: colors.outlineVariant),
                children: [
                  TableRow(
                    children: [
                      _header('X ↓ / Y →'),
                      for (final y in s.y) _header('$y'),
                      _header('P(X)'),
                    ],
                  ),
                  for (var i = 0; i < s.x.length; i++)
                    TableRow(
                      children: [
                        _header('${s.x[i]}'),
                        for (var j = 0; j < s.y.length; j++)
                          Semantics(
                            button: true,
                            selected: i == s.row && j == s.column,
                            label:
                                'X ${s.x[i]}, Y ${s.y[j]}, joint probability ${s.probabilities[i][j]}',
                            child: InkWell(
                              key: ValueKey('joint-cell-$i-$j'),
                              onTap: () => setState(() {
                                _input.text = s.select(i, j).request;
                                _calculate();
                              }),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Color.lerp(
                                    colors.surface,
                                    colors.primaryContainer,
                                    probabilityNumber(s.probabilities[i][j])
                                        .clamp(0.0, 1.0),
                                  ),
                                  border: i == s.row && j == s.column
                                      ? Border.all(
                                          color: colors.primary,
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: Text(
                                  '${s.probabilities[i][j]}',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        _header('${s.marginalX[i]}'),
                      ],
                    ),
                  TableRow(
                    children: [
                      _header('P(Y)'),
                      for (final p in s.marginalY) _header('$p'),
                      _header('1'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Selected cell: X = ${s.x[s.row]}, Y = ${s.y[s.column]}',
              key: const ValueKey('joint-selected'),
            ),
            if (s.kind == JointInputKind.counts)
              SelectableText(
                'Original selected count: ${s.cells[s.row][s.column]}',
              ),
            SelectableText(
              'P(X,Y) = ${s.selected}; P(X)P(Y) = ${s.independentProduct}',
              key: const ValueKey('joint-product'),
            ),
            SelectableText(
              'P(Y | selected X) = ${s.conditionalY == null ? "undefined: zero evidence" : s.conditionalY![s.column]}',
              key: const ValueKey('joint-conditional-y'),
            ),
            SelectableText(
              'P(X | selected Y) = ${s.conditionalX == null ? "undefined: zero evidence" : s.conditionalX![s.row]}',
              key: const ValueKey('joint-conditional-x'),
            ),
            Text(
              s.independent
                  ? 'Independent: every cell equals its marginal product.'
                  : 'Dependent: at least one cell differs from its marginal product.',
              key: const ValueKey('joint-independence'),
            ),
            Text('Marginal distributions', style: theme.textTheme.titleMedium),
            for (var i = 0; i < s.x.length; i++)
              _bar('X = ${s.x[i]}', s.marginalX[i]),
            for (var j = 0; j < s.y.length; j++)
              _bar('Y = ${s.y[j]}', s.marginalY[j]),
            Text(
              'Conditional distributions',
              style: theme.textTheme.titleMedium,
            ),
            if (s.conditionalY == null)
              const Text('Y | X unavailable because P(X)=0.')
            else
              for (var j = 0; j < s.y.length; j++)
                _bar('Y = ${s.y[j]} | selected X', s.conditionalY![j]),
            if (s.conditionalX == null)
              const Text('X | Y unavailable because P(Y)=0.')
            else
              for (var i = 0; i < s.x.length; i++)
                _bar('X = ${s.x[i]} | selected Y', s.conditionalX![i]),
            Text('Exact moments', style: theme.textTheme.titleMedium),
            SelectableText(
              'E[X] = ${s.meanX}; E[Y] = ${s.meanY}; E[XY] = ${s.crossMean}',
            ),
            SelectableText('Var(X) = ${s.varianceX}; Var(Y) = ${s.varianceY}'),
            SelectableText(
              'Cov(X,Y) = ${s.covariance}',
              key: const ValueKey('joint-covariance'),
            ),
            Text(
              s.correlation == null
                  ? (s.varianceX.isZero || s.varianceY.isZero
                        ? 'Correlation undefined: zero variance.'
                        : 'Correlation numeric display withheld.')
                  : s.covariance.isZero
                  ? 'Correlation = 0'
                  : 'Correlation ≈ ${s.correlation!.toStringAsPrecision(8)}',
              key: const ValueKey('joint-correlation'),
            ),
            const Text(
              'Covariance uses the distribution (not a sample n−1 estimator). Zero covariance does not imply independence. An empirical table describes these observations, not proof about an unobserved population.',
            ),
          ],
        ],
      ),
    );
  }

  Widget _header(String text) => Padding(
    padding: const EdgeInsets.all(8),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
  );
  Widget _bar(String label, SpanFraction value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: $value'),
        LinearProgressIndicator(
          value: probabilityNumber(value).clamp(0.0, 1.0),
        ),
      ],
    ),
  );
}
