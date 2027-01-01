import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data_study.dart';
import 'data_number_format.dart';

String _n(double? value) => value == null
    ? 'Unavailable'
    : value == 0
    ? '0'
    : value.abs() < .001 || value.abs() >= 1e6
    ? value.toStringAsExponential(6)
    : double.parse(value.toStringAsPrecision(8)).toString();

/// Immutable view of the currently entered values, not a separate dataset.
class DataDiagnosticsScreen extends StatelessWidget {
  const DataDiagnosticsScreen({
    super.key,
    required this.study,
    required this.xLabel,
    required this.yLabel,
  });
  final DataStudy study;
  final String xLabel, yLabel;
  Widget _summary(
    BuildContext context,
    String label,
    DescriptiveSummary s,
    String key,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          Text('Mean: ${dataCoordinate(s.mean)}'),
          Text('Median: ${dataCoordinate(s.median)}'),
          Text(
            'Minimum: ${dataCoordinate(s.minimum)} · maximum: ${dataCoordinate(s.maximum)}',
          ),
          Text('Range: ${_n(s.range)}'),
          Text('Sample variance (n−1): ${_n(s.sampleVariance)}'),
          Text(
            'Sample standard deviation: ${_n(s.sampleStandardDeviation)}',
            key: ValueKey('diagnostics-sd-$key'),
          ),
        ],
      ),
    ),
  );
  Future<void> _previewCsv(BuildContext context) async {
    final csv = study.diagnostics.toCsv();
    final dialogWidth = math.max(
      0.0,
      math.min(500.0, MediaQuery.sizeOf(context).width - 80),
    );
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        scrollable: true,
        title: const Text('Preview analysis CSV'),
        content: SizedBox(
          width: dialogWidth,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'X observed: $xLabel; Y observed: $yLabel. Fixed CSV column names; blank calculated cells mean unavailable. Residuals use centered arithmetic; subtracting the rounded fitted value can differ slightly.',
                ),
                const SizedBox(height: 8),
                SelectableText(
                  csv,
                  key: const ValueKey('diagnostics-csv-preview'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('diagnostics-copy-csv'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Copy CSV'),
          ),
        ],
      ),
    );
    if (approved != true || !context.mounted) return;
    try {
      await Clipboard.setData(ClipboardData(text: csv));
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Analysis CSV copied to clipboard.')),
        );
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Clipboard unavailable. Reopen the preview to copy manually.',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = study.diagnostics, fit = d.fit;
    return Scaffold(
      appBar: AppBar(title: const Text('Data diagnostics')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Describe your observations',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  '${d.rows.length} paired observations. Sample variance divides by n−1. No uncertainty, population inference or causal conclusion is calculated.',
                ),
                LayoutBuilder(
                  builder: (context, c) => c.maxWidth >= 560
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _summary(context, xLabel, d.x, 'x'),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _summary(context, yLabel, d.y, 'y'),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _summary(context, xLabel, d.x, 'x'),
                            _summary(context, yLabel, d.y, 'y'),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Fit diagnostics',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (fit == null)
                  const Text(
                    'No linear fit: all observed X values are identical. Fitted values and residuals are unavailable.',
                    key: ValueKey('diagnostics-no-fit'),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Pearson r: ${_n(fit.correlation)}',
                            key: const ValueKey('diagnostics-correlation'),
                          ),
                          Text('R²: ${_n(fit.rSquared)}'),
                          if (fit.correlation == null)
                            const Text(
                              'Correlation and R² are undefined when observed Y is constant.',
                            ),
                          Text(
                            'Sum of squared residuals: ${_n(d.sumSquaredErrors)}',
                          ),
                          Text(
                            'RMSE: ${_n(d.rootMeanSquaredError)}',
                            key: const ValueKey('diagnostics-rmse'),
                          ),
                          Text(
                            'Mean absolute residual: ${_n(d.meanAbsoluteError)}',
                          ),
                          Text(
                            'Largest absolute residual: ${_n(d.maxAbsoluteResidual)}',
                          ),
                          const Text(
                            'Residual = observed Y − fitted Y, computed in centered coordinates before rounding the fitted value. RMSE uses n, not n−2; it describes in-sample error, not future accuracy.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Residual versus observed $xLabel',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Residual range shown: ±${_n(residualPlotLimit(d))} (units of $yLabel). Dashed horizontal line = zero.',
                  ),
                  Semantics(
                    label:
                        'Residual plot of ${d.rows.length} observed X positions, maximum absolute residual ${_n(d.maxAbsoluteResidual)}.',
                    child: SizedBox(
                      height: 150,
                      child: CustomPaint(
                        key: const ValueKey('diagnostics-residual-plot'),
                        painter: ResidualPlot(d, Theme.of(context).colorScheme),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: Text(dataCoordinate(d.x.minimum))),
                      const Text('X →'),
                      Flexible(
                        child: Text(
                          dataCoordinate(d.x.maximum),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const Text(
                    'Look for systematic patterns around zero. A small residual does not prove that a model is correct.',
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('diagnostics-export'),
                  onPressed: () => _previewCsv(context),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Preview analysis CSV'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Observed and calculated values',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  'Original row order, including duplicate observations. Fitted and residual values are calculated only at the observed X positions.',
                ),
                for (final (i, r) in d.rows.indexed)
                  Card(
                    child: ListTile(
                      key: ValueKey('diagnostics-row-$i'),
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      title: Text(
                        '${i + 1}. Observed X: ${r.x} · Y: ${r.observedY}',
                      ),
                      subtitle: Text(
                        'Fitted Y: ${r.fittedY ?? 'Unavailable'}\nResidual: ${r.residual ?? 'Unavailable'}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double residualPlotLimit(DataDiagnostics d) {
  final max = d.maxAbsoluteResidual ?? 0;
  return max == 0 ? 1 : max;
}

class ResidualPlot extends CustomPainter {
  const ResidualPlot(this.d, this.colors);
  final DataDiagnostics d;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (r.width <= 0 || r.height <= 0 || d.fit == null) return;
    final lo = d.x.minimum, hi = d.x.maximum, limit = residualPlotLimit(d);
    Offset map(double x, double y) => Offset(
      r.left + r.width * ((x - lo) / (hi - lo)),
      r.center.dy - r.height * .44 * y / limit,
    );
    canvas.drawRect(r, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(r);
    for (double x = r.left; x < r.right; x += 10) {
      canvas.drawLine(
        Offset(x, r.center.dy),
        Offset(math.min(x + 6, r.right), r.center.dy),
        Paint()
          ..color = colors.outline
          ..strokeWidth = 1.5,
      );
    }
    for (final p in d.rows) {
      canvas.drawCircle(
        map(p.x, p.residual!),
        4,
        Paint()..color = colors.primary,
      );
    }
    canvas.restore();
    canvas.drawRect(
      r,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant ResidualPlot old) =>
      old.d != d || old.colors != colors;
}
