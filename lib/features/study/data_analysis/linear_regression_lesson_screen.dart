import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data_study.dart';
import 'data_number_format.dart';
import 'linear_regression_lesson.dart';

String _value(double v) {
  if (v == 0) return '0';
  if (v.abs() < .001 || v.abs() >= 1e6) return v.toStringAsExponential(4);
  return double.parse(v.toStringAsPrecision(6)).toString();
}

class LinearRegressionLessonScreen extends StatefulWidget {
  const LinearRegressionLessonScreen({super.key, required this.data});
  final DataStudy data;
  @override
  State<LinearRegressionLessonScreen> createState() => _LessonState();
}

class _LessonState extends State<LinearRegressionLessonScreen> {
  late int _trainingCount = widget.data.points.length - 1;
  double _rate = .1;
  LinearRegressionLesson? _lesson;
  String? _issue;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    try {
      _lesson = LinearRegressionLesson(
        data: widget.data,
        trainingCount: _trainingCount,
        learningRate: _rate,
      );
      _issue = null;
    } on FormatException catch (e) {
      _lesson = null;
      _issue = e.message;
    }
  }

  void _train(int count) => setState(() {
    try {
      _lesson?.train(count);
    } on StateError catch (e) {
      _issue = e.message.toString();
    }
  });

  @override
  Widget build(BuildContext context) {
    final model = _lesson;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Learn linear regression')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Train a model yourself',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Learn supervised regression using your paired observations. Start from zero scaled weights at the response origin and use gradient descent to minimize mean squared error. No network or AI provider is used.',
                ),
                const SizedBox(height: 12),
                Text(
                  'Split: first $_trainingCount training rows · last ${widget.data.points.length - _trainingCount} held-out rows',
                  key: const ValueKey('ml-split'),
                ),
                Slider(
                  key: const ValueKey('ml-train-count'),
                  min: 2,
                  max: (widget.data.points.length - 1).toDouble(),
                  divisions: widget.data.points.length > 3
                      ? widget.data.points.length - 3
                      : null,
                  value: _trainingCount.toDouble(),
                  onChanged: widget.data.points.length <= 3
                      ? null
                      : (v) => setState(() {
                          _trainingCount = v.round();
                          _reset();
                        }),
                ),
                const Text(
                  'Only training rows determine the scaling and parameter updates. The held-out rows are evaluation examples, never training inputs. Changing the split or learning rate resets this temporary lesson.',
                ),
                DropdownButtonFormField<double>(
                  key: const ValueKey('ml-learning-rate'),
                  initialValue: _rate,
                  decoration: const InputDecoration(
                    labelText: 'Learning rate η',
                  ),
                  items: [
                    for (final r in LinearRegressionLesson.rates)
                      DropdownMenuItem(value: r, child: Text('$r')),
                  ],
                  onChanged: (r) {
                    if (r != null)
                      setState(() {
                        _rate = r;
                        _reset();
                      });
                  },
                ),
                const SizedBox(height: 10),
                if (_issue != null)
                  Text(
                    _issue!,
                    key: const ValueKey('ml-error'),
                    style: TextStyle(color: colors.error),
                  ),
                if (model != null) ...[
                  Text(
                    'Gradient descent step ${model.steps} / ${LinearRegressionLesson.maxSteps}',
                    key: const ValueKey('ml-step'),
                  ),
                  Text(
                    'Prediction (centered): ŷ = ${dataCoordinate(model.yOrigin)} + ${dataCoordinate(model.yScale)} × (${dataCoordinate(model.weight)} × z + ${dataCoordinate(model.bias)}). Approximate original-coordinate slope: ${_value(model.slope)}',
                    key: const ValueKey('ml-prediction'),
                  ),
                  Text(
                    'z = ((x − ${dataCoordinate(model.xOrigin)}) − ${dataCoordinate(model.xOffset)}) / ${dataCoordinate(model.xScale)}',
                    key: const ValueKey('ml-centered-x'),
                  ),
                  Text(
                    'Scaled weight w = ${_value(model.weight)}; bias b = ${_value(model.bias)}',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        key: const ValueKey('ml-step-once'),
                        onPressed: model.steps < LinearRegressionLesson.maxSteps
                            ? () => _train(1)
                            : null,
                        child: const Text('Train 1 step'),
                      ),
                      FilledButton.tonal(
                        key: const ValueKey('ml-step-ten'),
                        onPressed: model.steps < LinearRegressionLesson.maxSteps
                            ? () => _train(10)
                            : null,
                        child: const Text('Train 10 steps'),
                      ),
                      OutlinedButton(
                        key: const ValueKey('ml-reset'),
                        onPressed: () => setState(_reset),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Training MSE: ${_value(model.trainingMse)}',
                            key: const ValueKey('ml-train-mse'),
                          ),
                          Text(
                            'Held-out MSE: ${_value(model.holdoutMse)}',
                            key: const ValueKey('ml-holdout-mse'),
                          ),
                          const Text(
                            'Both MSE values use original y² units. A low training loss alone does not establish good generalization.',
                          ),
                          const Divider(),
                          const Text(
                            'Analytical least-squares reference (training rows only)',
                          ),
                          Text(
                            'Reference training MSE: ${_value(model.referenceTrainingMse)}',
                            key: const ValueKey('ml-reference-training'),
                          ),
                          Text(
                            'Reference held-out MSE: ${_value(model.referenceHoldoutMse)}',
                            key: const ValueKey('ml-reference-holdout'),
                          ),
                          Text(
                            'Reference slope: ${_value(model.referenceFit.slope)}',
                          ),
                          const Text(
                            'The reference fit does not use held-out rows. It is a comparison, not a training shortcut.',
                          ),

                          const SizedBox(height: 10),
                          const Text('Training loss curve (scaled MSE)'),
                          Semantics(
                            label:
                                'Training loss from ${_value(model.lossHistory.first)} to ${_value(model.lossHistory.last)} after ${model.steps} gradient updates',
                            child: SizedBox(
                              height: 170,
                              width: double.infinity,
                              child: CustomPaint(
                                key: const ValueKey('ml-loss-curve'),
                                painter: _LossCurve(
                                  model.lossHistory,
                                  colors.primary,
                                  colors.outline,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            'Initial: ${_value(model.lossHistory.first)} · Current: ${_value(model.lossHistory.last)}',
                            key: const ValueKey('ml-loss-values'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ExpansionTile(
                    title: const Text('How the updates work'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'z = ((x − ${dataCoordinate(model.xOrigin)}) − ${dataCoordinate(model.xOffset)}) / ${dataCoordinate(model.xScale)}',
                            ),
                            Text(
                              'scaled y = (y − ${dataCoordinate(model.yOrigin)}) / ${dataCoordinate(model.yScale)}',
                            ),
                            const Text(
                              'prediction = wz + b\nloss = mean((prediction − scaled y)²)\n∂L/∂w = 2 mean(error × z)\n∂L/∂b = 2 mean(error)\nEach step updates w and b together by subtracting η times their gradient.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Observed vs predicted values',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    'Plot offsets: Δx = x − ${dataCoordinate(model.xOrigin)}; Δy = y − ${dataCoordinate(model.yOrigin)}',
                    key: const ValueKey('ml-plot-origin'),
                  ),
                  const Text(
                    'Training observations: filled circles; held-out: outlined circles; predictions: crosses. Connecting fit line is omitted to keep evaluation points distinct.',
                  ),
                  Semantics(
                    label: 'Training and held-out observations with centered model predictions',
                    child: SizedBox(
                      height: 220,
                      child: CustomPaint(
                        key: const ValueKey('ml-prediction-plot'),
                        painter: _PredictionPlot(model, colors, model.steps),
                      ),
                    ),
                  ),
                  for (final (i, p) in model.points.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      key: ValueKey('ml-row-$i'),
                      title: Text(
                        '${i + 1}. ${i < model.trainingCount ? "Training" : "Held-out"} · x=${dataCoordinate(p.x)}',
                      ),
                      subtitle: Text(
                        'Observed y=${dataCoordinate(p.y)} · Predicted y≈${dataCoordinate(model.predict(p.x))}\nCentered residual: ${_value(model.residual(p))}',
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                const Text(
                  'This is a temporary lesson using the current data, not a production model or a statistically independent research experiment. Return to the data worksheet to save the original observations.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LossCurve extends CustomPainter {
  const _LossCurve(this.loss, this.line, this.axis);
  final List<double> loss;
  final Color line, axis;

  @override
  void paint(Canvas c, Size s) {
    final plot = Rect.fromLTWH(
      12,
      12,
      math.max(1, s.width - 24),
      math.max(1, s.height - 24),
    );
    final axes = Paint()
      ..color = axis
      ..strokeWidth = 1;
    c.drawLine(plot.bottomLeft, plot.topLeft, axes);
    c.drawLine(plot.bottomLeft, plot.bottomRight, axes);
    final high = math.max(loss.reduce(math.max), 1e-12);
    Offset point(int i) => Offset(
      plot.left + plot.width * i / math.max(1, loss.length - 1),
      plot.bottom - plot.height * loss[i] / high,
    );
    final p = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < loss.length; i++) {
      final a = point(i);
      p.lineTo(a.dx, a.dy);
    }
    c.drawPath(
      p,
      Paint()
        ..color = line
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    c.drawCircle(point(loss.length - 1), 3, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _LossCurve old) =>
      old.loss != loss || old.line != line || old.axis != axis;
}

class _PredictionPlot extends CustomPainter {
  const _PredictionPlot(this.model, this.colors, this.steps);
  final LinearRegressionLesson model;
  final ColorScheme colors;
  final int steps;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 60 || size.height < 60) return;
    final x = model.points.map((p) => p.x - model.xOrigin).toList(),
        y = model.points.map((p) => p.y - model.yOrigin).toList(),
        preds = model.points.map((p) => model.predictRelative(p.x)).toList();
    double loX = x.reduce(math.min),
        hiX = x.reduce(math.max),
        loY = [...y, ...preds].reduce(math.min),
        hiY = [...y, ...preds].reduce(math.max);
    if (loX == hiX) {
      loX -= 1;
      hiX += 1;
    }
    if (loY == hiY) {
      loY -= 1;
      hiY += 1;
    }
    final plot = Rect.fromLTRB(28, 20, size.width - 20, size.height - 30);
    Offset at(double a, double b) => Offset(
      plot.left + plot.width * ((a - loX) / (hiX - loX)),
      plot.bottom - plot.height * ((b - loY) / (hiY - loY)),
    );
    canvas.drawRect(
      plot,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
    for (var i = 0; i < x.length; i++) {
      final obs = at(x[i], y[i]),
          pred = at(x[i], preds[i]),
          training = i < model.trainingCount;
      final paint = Paint()
        ..color = (training ? colors.primary : colors.tertiary)
        ..strokeWidth = 2
        ..style = (training ? PaintingStyle.fill : PaintingStyle.stroke);
      canvas.drawCircle(obs, 4, paint);
      final cross = Paint()
        ..color = paint.color
        ..strokeWidth = 2;
      canvas.drawLine(
        pred - const Offset(4, 4),
        pred + const Offset(4, 4),
        cross,
      );
      canvas.drawLine(
        pred - const Offset(4, -4),
        pred + const Offset(4, -4),
        cross,
      );
    }
    void tick(String label, Offset o) {
      final t = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: colors.onSurface, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width * .45);
      t.paint(
        canvas,
        Offset(o.dx.clamp(0.0, math.max(0, size.width - t.width)), o.dy),
      );
    }

    tick(_value(hiY), const Offset(1, 1));
    tick(_value(loY), Offset(1, plot.bottom + 1));
    tick(_value(loX), Offset(plot.left, plot.bottom + 14));
    tick(_value(hiX), Offset(size.width * .6, plot.bottom + 14));
  }

  @override
  bool shouldRepaint(covariant _PredictionPlot old) =>
      old.model != model || old.steps != steps || old.colors != colors;
}
