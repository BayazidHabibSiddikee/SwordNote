/// Detects a possible compound term locally for optional, explicit online lookup.
class ChemistryFeature {
  static const Map<String, String> _commonCompounds = {
    'aspirin': 'aspirin',
    'benzene': 'benzene',
    'caffeine': 'caffeine',
    'carbon dioxide': 'carbon dioxide',
    'co2': 'carbon dioxide',
    'ethanol': 'ethanol',
    'glucose': 'glucose',
    'h2o': 'water',
    'methane': 'methane',
    'nh3': 'ammonia',
    'sodium chloride': 'sodium chloride',
    'water': 'water',
  };

  String? detectCompoundName(String recognizedText) {
    final candidate = recognizedText
        .trim()
        .replaceFirst(
          RegExp(r'^(?:chemistry|compound|molecule)\s*:\s*', caseSensitive: false),
          '',
        )
        .trim()
        .replaceFirst(RegExp(r'[.!?;:]+$'), '');
    if (candidate.isEmpty || candidate.length > 120) return null;

    final normalized = candidate.toLowerCase();
    final common = _commonCompounds[normalized];
    if (common != null) return common;

    final hasExplicitLabel = RegExp(
      r'^(?:chemistry|compound|molecule)\s*:',
      caseSensitive: false,
    ).hasMatch(recognizedText.trim());
    if (hasExplicitLabel &&
        RegExp(r'^[A-Za-z0-9][A-Za-z0-9 (),.+-]*$').hasMatch(candidate)) {
      return candidate;
    }

    return null;
  }
}
