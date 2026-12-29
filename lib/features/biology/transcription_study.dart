/// Transcribes a DNA template written 3′ to 5′ into mRNA written 5′ to 3′.
class TranscriptionStudy {
  TranscriptionStudy({required String template})
    : template = template.toUpperCase() {
    if (template.isEmpty || template.length > 120 ||
        !RegExp(r'^[ACGT]+$', caseSensitive: false).hasMatch(template)) {
      throw const FormatException(
        'Enter 1–120 DNA bases using A, C, G and T only.',
      );
    }
  }

  final String template;

  String get mrna => template.split('').map((base) => switch (base) {
    'A' => 'U',
    'T' => 'A',
    'C' => 'G',
    'G' => 'C',
    _ => '',
  }).join();

  static const example = 'Transcription: template=3-TAC-5';
  static final _prefix = RegExp(r'^\s*transcription\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static TranscriptionStudy parse(String input) {
    final match = RegExp(
      r"^\s*transcription\s*:\s*template\s*=\s*3\s*[-′']?\s*([ACGT]+)\s*[-′']?\s*5\s*$",
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Transcription: template=3-TAC-5.',
      );
    }
    return TranscriptionStudy(template: match[1]!);
  }
}
