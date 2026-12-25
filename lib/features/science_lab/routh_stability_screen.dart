import 'package:flutter/material.dart';

import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'routh_stability_study.dart';

class RouthStabilityScreen extends StatefulWidget {
  const RouthStabilityScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final RouthStabilityStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RouthStabilityScreen> createState() => _RouthStabilityScreenState();
}

class _RouthStabilityScreenState extends State<RouthStabilityScreen> {
  late final _coefficients = TextEditingController(
    text: '[${widget.initial.coefficients.join(',')}]',
  );
  RouthStabilityStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  bool _dirty = false;
  int _row = 0;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _coefficients.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _snapshot = null;
    _dirty = true;
    _error = null;
    _row = 0;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = RouthStabilityStudy.parse('Routh: ${_coefficients.text}');
      s.analysis;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.routhStability(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  String _signs(List<int> signs) =>
      signs.map((s) => s > 0 ? '+' : '−').join(' → ');
  @override
  Widget build(BuildContext context) {
    final s = _study,
        a = s?.analysis,
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Routh–Hurwitz stability')),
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
            'Characteristic polynomial root counts',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Degree 1–8. Enter descending coefficients, including zeros (e.g. [1,2,0,3]). Integers and fractions are exact; decimal/scientific inputs use canonical stored decimals. The leading coefficient is normalized positive without changing roots.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('routh-coefficients'),
            controller: _coefficients,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Polynomial coefficient list',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('routh-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Build Routh table'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Calculate again to update counts and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && a != null) ...[
            const SizedBox(height: 16),
            SelectableText(
              s.expression,
              key: const ValueKey('routh-polynomial'),
            ),
            Text(
              a.classification,
              key: const ValueKey('routh-classification'),
              style: title,
            ),
            SelectableText(
              'Left: ${a.left} · Imaginary axis (including origin): ${a.axis} · Right: ${a.right}',
              key: const ValueKey('routh-counts'),
            ),
            _countBar(a, s.degree, c),
            const Text(
              'Counts only, including multiplicity; the bars are not pole locations. Boundary roots are not strictly Hurwitz; boundedness additionally depends on multiplicity/realization.',
            ),
            if (a.origin > 0)
              Text(
                'Separated ${a.origin} root(s) at s=0 by factoring s^${a.origin}. The table reduces the remaining polynomial.',
              ),
            const SizedBox(height: 16),
            Text('Exact Routh array', style: title),
            const Text(
              'Tap a row to see how it was produced. ε represents a positive infinitesimal (not a tiny decimal).',
            ),
            _grid(a, c),
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous row',
                  key: const ValueKey('routh-prev'),
                  onPressed: _row > 0 ? () => setState(() => _row--) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    'Selected row s^${a.rows[_row].power}',
                    key: const ValueKey('routh-selected-row'),
                  ),
                ),
                IconButton(
                  tooltip: 'Next row',
                  key: const ValueKey('routh-next'),
                  onPressed: _row + 1 < a.rows.length
                      ? () => setState(() => _row++)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            SelectableText(
              a.rows[_row].explanation,
              key: const ValueKey('routh-explanation'),
            ),
            SelectableText(
              'Row: [${a.rows[_row].cells.join(', ')}]; first sign: ${a.rows[_row].firstSign > 0 ? "+" : "−"}',
            ),
            const SizedBox(height: 12),
            Text('First-column sign sequence', style: title),
            SelectableText(
              '${_signs(a.rows.map((r) => r.firstSign).toList())} · ${a.originalSignChanges} sign change(s)',
              key: const ValueKey('routh-signs'),
            ),
            if (a.zeroPivots > 0 || a.zeroRows > 0) ...[
              Text(
                'Special cases: ${a.zeroPivots} zero pivot(s), ${a.zeroRows} entire zero row(s).',
                key: const ValueKey('routh-special'),
              ),
              const Text(
                'Independent exact shifted-polynomial check: P(s+ε) moves roots slightly left, so its sign changes count original strict right-half-plane roots. P(s−ε) moves roots slightly right; the difference counts non-origin imaginary-axis roots. The origin factors were counted separately.',
              ),
              SelectableText(
                'P(s+ε): ${_signs(a.shiftLeftSigns!)}; P(s−ε): ${_signs(a.shiftRightSigns!)}',
                key: const ValueKey('routh-shift-check'),
              ),
              if (a.originalSignChanges != a.right)
                const Text(
                  'The shifted-polynomial count is authoritative for strict right-half-plane roots in this special case.',
                ),
            ] else
              const Text(
                'All pivots and rows are regular. The number of sign changes equals the number of strict right-half-plane roots.',
              ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  Widget _countBar(RouthAnalysis a, int degree, ColorScheme c) {
    final values = [a.left, a.axis, a.right],
        colors = [
          const Color(0xff279b63),
          const Color(0xffdc9737),
          const Color(0xffcf5252),
        ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 24,
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  if (values[i] > 0)
                    Expanded(
                      flex: values[i],
                      child: Container(
                        color: colors[i],
                        alignment: Alignment.center,
                        child: Text(
                          '${values[i]}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          Wrap(
            spacing: 12,
            children: [
              for (var i = 0; i < 3; i++)
                Text(
                  '${["Left", "Axis", "Right"][i]} ${values[i]}/$degree',
                  style: TextStyle(color: c.onSurface),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _grid(RouthAnalysis a, ColorScheme c) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        children: [
          for (final (i, r) in a.rows.indexed)
            InkWell(
              key: ValueKey('routh-row-$i'),
              onTap: () => setState(() => _row = i),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == _row
                          ? c.secondaryContainer
                          : c.surfaceContainerHighest,
                      border: Border.all(color: c.outlineVariant),
                    ),
                    child: Text('s^${r.power}'),
                  ),
                  for (final (j, v) in r.cells.indexed)
                    Tooltip(
                      message: 's^${r.power}, column ${j + 1}: $v',
                      child: Container(
                        width: 108,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: j == 0
                              ? (r.firstSign > 0
                                    ? c.primaryContainer
                                    : c.errorContainer)
                              : i == _row
                              ? c.secondaryContainer
                              : c.surfaceContainerHighest,
                          border: Border.all(
                            color: i == _row ? c.primary : c.outlineVariant,
                            width: i == _row ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          v,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
