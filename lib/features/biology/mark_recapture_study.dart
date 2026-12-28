/// Simple Lincoln–Petersen population estimate for a classroom study.
class MarkRecaptureStudy {
  MarkRecaptureStudy({
    required this.marked,
    required this.caught,
    required this.recaptured,
  }) {
    if (marked < 5 || caught < 5 || marked > 1000 || caught > 1000) {
      throw const FormatException(
        'Both catch counts must be from 5 to 1000.',
      );
    }
    if (recaptured < 1) {
      throw const FormatException('The recaptured marked count must be positive.');
    }
    if (recaptured > marked || recaptured > caught) {
      throw const FormatException(
        'Recaptured marked fish cannot exceed either catch.',
      );
    }
  }

  final int marked;
  final int caught;
  final int recaptured;

  double get populationEstimate => marked * caught / recaptured;
  double get markedFractionInSecondCatch => recaptured / caught;

  static const example =
      'Mark-recapture: marked=40, caught=50, recaptured=10';
  static final _prefix = RegExp(
    r'^\s*mark\s*[-–]?\s*recapture\b',
    caseSensitive: false,
  );

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static MarkRecaptureStudy parse(String input) {
    final match = RegExp(
      r'^\s*mark\s*[-–]?\s*recapture\s*:\s*marked\s*=\s*(\d+)\s*,\s*caught\s*=\s*(\d+)\s*,\s*recaptured\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 512 || match == null) {
      throw const FormatException(
        'Use: Mark-recapture: marked=40, caught=50, recaptured=10.',
      );
    }
    return MarkRecaptureStudy(
      marked: int.parse(match[1]!),
      caught: int.parse(match[2]!),
      recaptured: int.parse(match[3]!),
    );
  }
}
