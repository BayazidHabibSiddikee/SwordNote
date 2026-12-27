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

  /// Optional, exact character alternatives from the local one-line OCR.
  /// Positions are zero based in [text], not offsets into the original ink.
  final Map<int, List<String>> symbolAlternatives;
  final String? error;
  final bool needsModelSetup;

  /// A geometrically detected operator conflict must be reviewed, not flattened by prose OCR.
  final bool requiresLayoutReview;
  const RecognitionResult({
    required this.text,
    this.chart,
    this.alternatives = const [],
    this.symbolAlternatives = const {},
    this.error,
    this.needsModelSetup = false,
    this.requiresLayoutReview = false,
  });
  const RecognitionResult.failure(
    String message, {
    this.needsModelSetup = false,
    this.requiresLayoutReview = false,
  }) : text = '',
       chart = null,
       alternatives = const [],
       symbolAlternatives = const {},
       error = message;

  /// Preserve the SDK ranking and exact strings; scores are not confidence percentages.
  factory RecognitionResult.fromCandidates(
    Iterable<String> candidates, {
    Map<int, List<String>> symbolAlternatives = const {},
    bool requiresLayoutReview = false,
  }) {
    final usable = <String>[];
    final seen = <String>{};
    for (final text in candidates) {
      if (text.trim().isEmpty || text.length > 12000 || !seen.add(text))
        continue;
      usable.add(text);
      if (usable.length == 5) break;
    }
    if (usable.isEmpty)
      return const RecognitionResult.failure(
        'No usable handwriting was recognized. Try a smaller or clearer sample.',
      );
    return RecognitionResult(
      text: usable.first,
      requiresLayoutReview: requiresLayoutReview,
      alternatives: List.unmodifiable(usable.skip(1)),
      symbolAlternatives: Map.unmodifiable({
        for (final entry in symbolAlternatives.entries)
          entry.key: List<String>.unmodifiable(entry.value),
      }),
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
