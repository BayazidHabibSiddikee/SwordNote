import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data_study.dart';
import 'data_number_format.dart';
import 'data_diagnostics_screen.dart';
import 'linear_regression_lesson_screen.dart';
import 'data_csv_import.dart';
import 'data_csv_import_screen.dart';
import '../../science_lab/experiment_snapshot.dart';
import '../../science_lab/experiment_save_action.dart';

String _number(double value) {
  if (value == 0) return '0';
  if (value.abs() >= 1e6 || value.abs() < .001)
    return value.toStringAsExponential(5);
  return double.parse(value.toStringAsPrecision(6))
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '');
}

class DataStudyScreen extends StatefulWidget {
  const DataStudyScreen({
    super.key,
    required this.source,
    this.initialSnapshot,
    this.csvImport,
    this.onSave,
  });
  final String source;
  final ExperimentSnapshot? initialSnapshot;
  final DataCsvImport? csvImport;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<DataStudyScreen> createState() => _DataStudyScreenState();
}

class _DataStudyScreenState extends State<DataStudyScreen> {
  late final DataCsvImport? _csv =
      widget.csvImport ??
      (widget.initialSnapshot?.csvHeader == null
          ? null
          : DataCsvImport.parse(
              widget.source,
              hasHeader: widget.initialSnapshot!.csvHeader!,
            ));
  late final _pairs = TextEditingController(
    text: widget.initialSnapshot?.pairs ?? _csv?.pairs ?? widget.source,
  );
  late final _x = TextEditingController(
    text: widget.initialSnapshot?.xLabel ?? _csv?.xLabel ?? 'x',
  );
  late final _y = TextEditingController(
    text: widget.initialSnapshot?.yLabel ?? _csv?.yLabel ?? 'y',
  );
  late bool _showFit = widget.initialSnapshot?.showFit ?? true;

  @override
  void dispose() {
    _pairs.dispose();
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  Future<void> _importCsv() async {
    final imported = await Navigator.of(context).push<DataCsvImport>(
      MaterialPageRoute(builder: (_) => const DataCsvImportScreen()),
    );
    if (!mounted || imported == null) return;
    // A fresh analysis route preserves the previous draft and its provenance.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DataStudyScreen(
          source: imported.raw,
          csvImport: imported,
          onSave: widget.onSave,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    DataStudy? study;
    String? issue;
    try {
      study = DataStudy.parse(_pairs.text);
    } on FormatException catch (error) {
      issue = error.message;
    }
    final x = _x.text.trim().isEmpty ? 'x' : _x.text.trim();
    final y = _y.text.trim().isEmpty ? 'y' : _y.text.trim();
    ExperimentSnapshot? pin;
    String? saveIssue;
    if (study != null && widget.onSave != null) {
      try {
        pin = ExperimentSnapshot.data(
          source: widget.source,
          pairs: _pairs.text,
          xLabel: _x.text,
          yLabel: _y.text,
          showFit: _showFit,
          csvHeader: _csv?.hasHeader,
        );
      } on FormatException {
        saveIssue =
            'Check axis labels and the local study size limits before saving.';
      }
    }
    final fit = study?.fit;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Data analysis')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text(
                  'Turn observations into evidence',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Compare paired observations from any subject. Use consistent units and label them yourself. No points or units are inferred.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('data-import-csv'),
                  onPressed: _importCsv,
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Paste CSV as a new study'),
                ),
                if (_csv != null)
                  Card(
                    child: ExpansionTile(
                      key: const ValueKey('data-csv-source'),
                      title: const Text('Original CSV (unchanged)'),
                      subtitle: Text(
                        '${_csv.study.points.length} imported observations · ${_csv.hasHeader ? 'header selected' : 'no header'}',
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: SelectableText(_csv.raw),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _pairs,
                  key: const ValueKey('data-pairs'),
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 4096,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  decoration: InputDecoration(
                    labelText: 'Observed (x, y) pairs',
                    errorText: issue,
                    errorMaxLines: 4,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _x,
                  maxLength: 40,
                  key: const ValueKey('data-x-label'),
                  decoration: const InputDecoration(
                    labelText: 'Horizontal variable and unit',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: _y,
                  maxLength: 40,
                  key: const ValueKey('data-y-label'),
                  decoration: const InputDecoration(
                    labelText: 'Vertical variable and unit',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _pairs.text = _csv?.pairs ?? widget.source;
                    _x.text = _csv?.xLabel ?? 'x';
                    _y.text = _csv?.yLabel ?? 'y';
                    _showFit = true;
                  }),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reset to original data'),
                ),
                if (widget.onSave != null) ...[
                  ExperimentSaveAction(snapshot: pin, onSave: widget.onSave!),
                  if (saveIssue != null) Text(saveIssue),
                ],
                if (study != null) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show least-squares line'),
                    value: _showFit && fit != null,
                    onChanged: fit == null
                        ? null
                        : (value) => setState(() => _showFit = value),
                  ),
                  Text(
                    '$y versus $x',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Observed $y: ${dataCoordinate(study.minY)} to ${dataCoordinate(study.maxY)}',
                  ),
                  Semantics(
                    label:
                        'Scatter plot with ${study.points.length} observed pairs. ${_showFit && fit != null ? "Least-squares line shown within observed x range." : "No fitted line shown."}',
                    child: SizedBox(
                      height: 230,
                      child: CustomPaint(
                        key: const ValueKey('data-scatter'),
                        painter: _Scatter(
                          study,
                          _showFit,
                          colors.primary,
                          colors.tertiary,
                          colors.outline,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    'Observed $x: ${dataCoordinate(study.minX)} to ${dataCoordinate(study.maxX)}',
                  ),
                  Text(
                    'Plot offsets: Δx = x − ${dataCoordinate(study.minX)}; Δy = y − ${dataCoordinate(study.points.first.y)}',
                    key: const ValueKey('data-plot-origin'),
                  ),
                  const Text('Dots = observations · Line = fit (when enabled)'),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${study.points.length} observations',
                            key: const ValueKey('data-count'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text('Mean $x = ${dataCoordinate(study.meanX)}'),
                          Text('Mean $y = ${dataCoordinate(study.meanY)}'),
                          if (fit == null)
                            const Text(
                              'Linear fit undefined: all x values are equal.',
                            )
                          else ...[
                            Text(
                              'Slope: ${_number(fit.slope)}',
                              key: const ValueKey('data-slope'),
                            ),
                            Text(
                              'Intercept (approx.): ${_number(fit.intercept)}',
                            ),
                            Text(
                              'Centered fit: ŷ = ${dataCoordinate(fit.originY)} + (${dataCoordinate(fit.offsetY)} + ${dataCoordinate(fit.slope)} × ((x − ${dataCoordinate(fit.originX)}) − ${dataCoordinate(fit.offsetX)}))',
                              key: const ValueKey('data-centered-fit'),
                            ),
                            Text(
                              fit.rSquared == null
                                  ? 'R² undefined: all y values are equal.'
                                  : 'R²: ${_number(fit.rSquared!)}',
                              key: const ValueKey('data-r2'),
                            ),
                          ],
                          const Text(
                            'Least-squares fit describes only the entered pairs; association does not establish causation. No extrapolation, uncertainty estimate, or significance test.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('open-data-diagnostics'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DataDiagnosticsScreen(
                          study: study!,
                          xLabel: x,
                          yLabel: y,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.analytics_outlined),
                    label: const Text('Explore statistics and residuals'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('open-ml-regression-lesson'),
                    onPressed: study.points.length < 3
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  LinearRegressionLessonScreen(data: study!),
                            ),
                          ),
                    icon: const Icon(Icons.school_outlined),
                    label: const Text('Learn ML: train a regression model'),
                  ),
                  if (study.points.length < 3)
                    const Text(
                      'Add at least three observations to make training and held-out groups.',
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Original order (including duplicates)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (var i = 0; i < study.points.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Text('${i + 1}'),
                      title: Text(
                        '(${study.points[i].x}, ${study.points[i].y})',
                      ),
                    ),
                ],
                Text(
                  widget.onSave == null
                      ? 'Changes are temporary. Open from a notebook to save the experiment.'
                      : 'Save current values as a new experiment. Your source note stays unchanged.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Scatter extends CustomPainter {
  const _Scatter(this.study, this.showFit, this.dot, this.line, this.axis);
  final DataStudy study;
  final bool showFit;
  final Color dot, line, axis;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTWH(
      64,
      12,
      math.max(1, size.width - 88),
      math.max(1, size.height - 42),
    );
    final fit = study.fit;
    final xOrigin = study.minX, yOrigin = study.points.first.y;
    const lowX = 0.0;
    final highX = study.maxX - xOrigin;
    var lowY = study.minY - yOrigin, highY = study.maxY - yOrigin;
    if (showFit && fit != null) {
      lowY = math.min(
        lowY,
        math.min(
          fit.relativePrediction(study.minX),
          fit.relativePrediction(study.maxX),
        ),
      );
      highY = math.max(
        highY,
        math.max(
          fit.relativePrediction(study.minX),
          fit.relativePrediction(study.maxX),
        ),
      );
    }
    final dx = highX == lowX
        ? math.max(1.0, lowX.abs() * .05)
        : (highX - lowX) * .08;
    final dy = highY == lowY
        ? math.max(1.0, lowY.abs() * .05)
        : (highY - lowY) * .08;
    Offset at(double x, double y) => Offset(
      plot.left + plot.width * ((x - lowX + dx) / (highX - lowX + 2 * dx)),
      plot.bottom - plot.height * ((y - lowY + dy) / (highY - lowY + 2 * dy)),
    );
    void tick(String text, Offset position, {bool vertical = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: axis, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: vertical ? 60 : 64);
      tp.paint(
        canvas,
        vertical
            ? Offset(position.dx - tp.width - 4, position.dy - tp.height / 2)
            : Offset(position.dx - tp.width / 2, position.dy + 4),
      );
    }

    for (var i = 0; i <= 2; i++) {
      final t = i / 2;
      tick(
        _number(lowY - dy + (highY - lowY + 2 * dy) * t),
        Offset(plot.left, plot.bottom - plot.height * t),
        vertical: true,
      );
      tick(
        _number(lowX - dx + (highX - lowX + 2 * dx) * t),
        Offset(plot.left + plot.width * t, plot.bottom),
      );
    }
    final grid = Paint()
      ..color = axis
      ..style = PaintingStyle.stroke;
    canvas.drawRect(plot, grid);
    for (var i = 1; i < 4; i++) {
      final x = plot.left + plot.width * i / 4;
      final y = plot.top + plot.height * i / 4;
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        grid..color = axis.withAlpha(75),
      );
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
    if (showFit && fit != null) {
      canvas.drawLine(
        at(lowX, fit.relativePrediction(study.minX)),
        at(highX, fit.relativePrediction(study.maxX)),
        Paint()
          ..color = line
          ..strokeWidth = 2.5,
      );
    }
    for (final p in study.points) {
      canvas.drawCircle(
        at(p.x - xOrigin, p.y - yOrigin),
        4,
        Paint()..color = dot,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Scatter oldDelegate) =>
      oldDelegate.study != study ||
      oldDelegate.showFit != showFit ||
      oldDelegate.dot != dot ||
      oldDelegate.line != line ||
      oldDelegate.axis != axis;
}
