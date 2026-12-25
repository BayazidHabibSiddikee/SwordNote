import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/model/model_service.dart';
import '../data/ink_training_files.dart';
import '../domain/ink_baseline.dart';

final inkBaselinePlatformProvider = Provider<bool>(
  (_) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS),
);
final inkBaselineModelFactoryProvider =
    Provider<ModelService Function(InkBaselineLanguage)>(
      (_) =>
          (language) => ModelService(languageCode: language.code),
    );

class InkBaselineScreen extends ConsumerStatefulWidget {
  const InkBaselineScreen({super.key});
  @override
  ConsumerState<InkBaselineScreen> createState() => _InkBaselineScreenState();
}

class _InkBaselineScreenState extends ConsumerState<InkBaselineScreen> {
  InkBaseline? _baseline;
  final _results = <InkBaselineResult>[];
  final _ready = <InkBaselineLanguage, bool>{};
  bool _busy = false, _offline = false, _exported = false;
  String? _message;
  bool get _unsaved => _results.isNotEmpty && !_exported;

  Future<bool> _confirmDiscard() async {
    if (!_unsaved) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard unsaved measurements?'),
            content: const Text(
              'The imported sample file is unchanged. Export the measurements first if you need them.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep results'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _import() async {
    if (_busy || !await _confirmDiscard() || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final batch = await ref.read(inkTrainingFilesProvider).chooseAndRead();
      if (!mounted || batch == null) return;
      setState(() {
        _baseline = InkBaseline(batch);
        _results.clear();
        _ready.clear();
        _offline = false;
        _exported = false;
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Could not import a valid private ink sample file.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepare(InkBaselineLanguage language) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _offline = false;
      _message = null;
    });
    ModelService? model;
    try {
      model = ref.read(inkBaselineModelFactoryProvider)(language);
      final ready = await model.load();
      if (mounted)
        setState(() {
          _ready[language] = ready;
          _message = ready
              ? '${language.label} model ready. Disconnect networking before measuring.'
              : 'Model setup failed. Retry on Wi-Fi.';
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _ready[language] = false;
          _message = 'Model setup unavailable.';
        });
    } finally {
      try {
        await model?.unload();
      } catch (_) {}
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(InkBaselineLanguage language) async {
    final baseline = _baseline;
    if (_busy || !_offline || baseline == null) return;
    final samples = baseline.matching(language);
    if (samples.isEmpty) return;
    setState(() {
      _busy = true;
      _message = 'Measuring ${language.label}…';
    });
    ModelService? model;
    try {
      model = ref.read(inkBaselineModelFactoryProvider)(language);
      if (!await model.isModelReady()) {
        if (mounted)
          setState(() {
            _ready[language] = false;
            _message = 'Model is missing. Set it up on Wi-Fi; no download was started.';
          });
        return;
      }
      final run = <InkBaselineResult>[];
      for (final sample in samples) {
        if (!mounted) return;
        run.add(await baseline.measure(sample, language, model));
      }
      if (mounted)
        setState(() {
          _results.removeWhere((r) => r.language == language);
          _results.addAll(run);
          _exported = false;
          _message = '${run.length} attempts completed for ${language.label}.';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _message =
              'Recognition unavailable. Previous measurements preserved.',
        );
    } finally {
      try {
        await model?.unload();
      } catch (_) {}
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    final baseline = _baseline;
    if (_busy || baseline == null || _results.isEmpty) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save private measurements?'),
        content: const Text(
          'This JSON contains writer/sample codes, reviewed texts, recognized candidates and timings, but no pen strokes. Text may still identify you. Save only if you agree; do not publish it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save private results'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final saved = await ref
          .read(inkTrainingFilesProvider)
          .saveBenchmark(baseline.report(_results));
      if (mounted)
        setState(() {
          if (saved) _exported = true;
          _message = saved
              ? 'Private measurements saved.'
              : 'Export canceled. Results kept.';
        });
    } catch (_) {
      if (mounted) setState(() => _message = 'Export failed. Results kept.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final native = ref.watch(inkBaselinePlatformProvider);
    final files = ref.watch(inkTrainingFilesProvider);
    final baseline = _baseline;
    return PopScope(
      canPop: !_busy && !_unsaved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _busy) return;
        if (await _confirmDiscard() && mounted) {
          setState(() => _exported = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.of(context).pop();
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Private ink baseline')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Compare reviewed handwriting against the matching pretrained model. This is a touchscreen-stroke test, not photo OCR or model training.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Import only your own consented practice samples. No uploads or automatic model downloads; notebook recognition is unchanged.',
            ),
            if (!native)
              const Text(
                'Actual recognition requires Android or iOS. File preview works without the model.',
              ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const ValueKey('baseline-import'),
              onPressed: !_busy && files.available ? _import : null,
              child: const Text('Import private ink JSON'),
            ),
            if (baseline != null) ...[
              Text(
                '${baseline.batch.samples.length} reviewed samples · ${baseline.unsupported} mixed/unknown excluded',
              ),
              for (final sample in baseline.batch.samples)
                Text('${sample.script.label}: ${sample.transcription}'),
              CheckboxListTile(
                key: const ValueKey('baseline-offline'),
                contentPadding: EdgeInsets.zero,
                value: _offline,
                onChanged: native && !_busy
                    ? (v) => setState(() => _offline = v ?? false)
                    : null,
                title: const Text('Networking is off for this measurement'),
                subtitle: const Text(
                  'Self-reported; set up the model on Wi-Fi first.',
                ),
              ),
              for (final language in InkBaselineLanguage.values)
                _lane(baseline, language, native),
              if (_results.isNotEmpty)
                FilledButton(
                  key: const ValueKey('baseline-export'),
                  onPressed: !_busy && files.available ? _export : null,
                  child: const Text('Export private measurements'),
                ),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Text(_message!),
          ],
        ),
      ),
    );
  }

  Widget _lane(
    InkBaseline baseline,
    InkBaselineLanguage language,
    bool native,
  ) {
    final samples = baseline.matching(language);
    final results = _results.where((r) => r.language == language).toList();
    final valid = results.where((r) => r.measured).toList();
    final edits = valid.fold(0, (n, r) => n + r.edits!);
    final length = valid.fold(0, (n, r) => n + r.referenceLength);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${language.label} (${language.code}) · ${samples.length} samples',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (samples.isNotEmpty) ...[
              OutlinedButton(
                key: ValueKey('baseline-setup-${language.code}'),
                onPressed: native && !_busy ? () => _prepare(language) : null,
                child: Text(
                  _ready[language] == true
                      ? 'Check / prepare on Wi-Fi'
                      : 'Set up model on Wi-Fi',
                ),
              ),
              FilledButton(
                key: ValueKey('baseline-run-${language.code}'),
                onPressed: native && !_busy && _offline
                    ? () => _run(language)
                    : null,
                child: const Text('Measure matching samples'),
              ),
            ],
            if (results.isNotEmpty) ...[
              Text(
                '${valid.length}/${results.length} usable · ${results.length - valid.length} unavailable',
              ),
              if (valid.isNotEmpty) ...[
                Text(
                  'Exact first: ${valid.where((r) => r.exactFirst).length}/${valid.length}',
                ),
                Text(
                  'Exact top five: ${valid.where((r) => r.exactTopFive).length}/${valid.length}',
                ),
                Text(
                  'Code point error rate: ${(100 * edits / length).toStringAsFixed(1)}% (usable only)',
                ),
              ],
              for (final result in results)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(result.sample.transcription),
                  subtitle: Text(
                    result.measured
                        ? '${result.exactFirst ? 'Exact' : 'Different'} · ${result.elapsedMs} ms'
                        : 'No usable candidate / unavailable',
                  ),
                  children: [
                    for (final candidate in result.candidates)
                      ListTile(title: Text(candidate)),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
