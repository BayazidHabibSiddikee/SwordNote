import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data_study.dart';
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
                  'Learn supervised regression using your paired observations. Start from zero weights and use gradient descent to minimize mean squared error. No network or AI provider is used.',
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
                    'Prediction = ${_value(model.slope)} × x + ${_value(model.intercept)}',
                    key: const ValueKey('ml-prediction'),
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
                              'z = (x − ${_value(model.xCenter)}) / ${_value(model.xScale)}',
                            ),
                            Text('scaled y = y / ${_value(model.yScale)}'),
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
                  for (final (i, p) in model.points.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      key: ValueKey('ml-row-$i'),
                      title: Text(
                        '${i + 1}. ${i < model.trainingCount ? "Training" : "Held-out"} · x=${_value(p.x)}',
                      ),
                      subtitle: Text(
                        'Observed y=${_value(p.y)} · Predicted y=${_value(model.predict(p.x))}',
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
