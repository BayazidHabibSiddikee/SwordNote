/// One sampled point from a pen stroke. Timestamp is milliseconds since epoch.
class InkSample {
  final double x;
  final double y;
  final int timestamp;

  const InkSample(this.x, this.y, this.timestamp);
}

/// Model output: recognized text, alternative hypotheses or a separate error.
class RecognitionResult {
  final String text;
  final ChartOutput? chart;
  final List<String> alternatives;
  final List<String?> alternativeSources;
  final String? error;
  final String? source;
  final bool needsModelSetup;
  const RecognitionResult({
    required this.text,
    this.chart,
    this.alternatives = const [],
    this.alternativeSources = const [],
    this.error,
    this.source,
    this.needsModelSetup = false,
  });
  const RecognitionResult.failure(
    String message, {
    this.needsModelSetup = false,
    this.source,
  }) : text = '',
       chart = null,
       alternatives = const [],
       alternativeSources = const [],
       error = message;

  /// Preserve the SDK ranking and exact strings; scores are not confidence percentages.
  factory RecognitionResult.fromCandidates(
    Iterable<String> candidates, {
    Iterable<String?>? candidateSources,
    bool needsModelSetup = false,
    String? source,
  }) {
    final usable = <String>[];
    final usableSources = <String?>[];
    final seen = <String>{};
    final sourceList =
        candidateSources?.toList(growable: false) ?? const <String?>[];
    var index = 0;
    for (final text in candidates) {
      final candidateSource = index < sourceList.length
          ? sourceList[index]
          : source;
      index++;
      if (text.trim().isEmpty || text.length > 12000 || !seen.add(text))
        continue;
      usable.add(text);
      usableSources.add(candidateSource);
      if (usable.length == 5) break;
    }
    if (usable.isEmpty)
      return RecognitionResult.failure(
        'No usable handwriting was recognized. Try a smaller or clearer sample.',
        needsModelSetup: needsModelSetup,
      );
    return RecognitionResult(
      text: usable.first,
      alternatives: List.unmodifiable(usable.skip(1)),
      alternativeSources: List.unmodifiable(usableSources.skip(1)),
      source: source,
      needsModelSetup: needsModelSetup,
    );
  }
}

/// Data class for rendered chart output
class ChartOutput {
  final List<ChartSpot> spots;
  final String latex;
  const ChartOutput({required this.spots, required this.latex});
}

/// Minimal (x, y) point — avoids depending on fl_chart in the service layer.
class ChartSpot {
  final double x;
  final double y;
  const ChartSpot(this.x, this.y);
}
