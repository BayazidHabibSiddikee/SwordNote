class BiologyTopic {
  const BiologyTopic({
    required this.title,
    required this.summary,
    required this.assetPath,
    required this.author,
    required this.sourceUrl,
    required this.license,
    required this.licenseUrl,
    required this.width,
    required this.height,
  });

  final String title;
  final String summary;
  final String assetPath;
  final String author;
  final String sourceUrl;
  final String license;
  final String licenseUrl;
  final double width;
  final double height;
}

class BiologyFeature {
  static const _topics = [
    BiologyTopic(
      title: 'Krebs cycle',
      summary: 'Citric acid cycle pathway and its intermediates.',
      assetPath: 'assets/images/biology_krebs_cycle.png',
      author: 'Mplanine',
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Krebs_cycle.png',
      license: 'CC BY 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
      width: 560,
      height: 547,
    ),
    BiologyTopic(
      title: 'Mitochondrion',
      summary: 'Cross-section showing the membranes, cristae, matrix, and DNA.',
      assetPath: 'assets/images/biology_mitochondrion.png',
      author: 'Pschemp, based on Mariana Ruiz Villarreal (LadyofHats)',
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Diagram_of_a_human_mitochondrion.png',
      license: 'CC BY-SA 3.0',
      licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
      width: 620,
      height: 460,
    ),
  ];

  BiologyTopic? detectTopic(String recognizedText) {
    final text = recognizedText.toLowerCase();
    if (RegExp(r'\b(?:krebs|citric acid|tricarboxylic acid|tca) cycle\b').hasMatch(text)) {
      return _topics.first;
    }
    if (RegExp(r'\bmitochond(?:ria|rion|rial)\b').hasMatch(text)) {
      return _topics.last;
    }
    return null;
  }
}
