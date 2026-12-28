/// Converts amount of substance to molecules and total constituent atoms.
class ParticleCountStudy {
  ParticleCountStudy({required this.amountMoles, required this.atomsPerMolecule}) {
    if (!amountMoles.isFinite || amountMoles < 0.01 || amountMoles > 10) {
      throw const FormatException('Amount must be from 0.01 to 10 mol.');
    }
    if (atomsPerMolecule < 1 || atomsPerMolecule > 50) {
      throw const FormatException('Atoms per molecule must be from 1 to 50.');
    }
  }

  static const avogadroConstant = 6.022e23;
  final double amountMoles;
  final int atomsPerMolecule;
  double get molecules => amountMoles * avogadroConstant;
  double get totalAtoms => molecules * atomsPerMolecule;

  static const example = 'Particles: amount=0.25 mol, atomsPerMolecule=3';
  static final _prefix = RegExp(r'^\s*particles\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static ParticleCountStudy parse(String input) {
    final match = RegExp(
      r'^\s*particles\s*:\s*amount\s*=\s*(\d+(?:\.\d+)?)\s*mol\s*,\s*atomsPerMolecule\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Particles: amount=0.25 mol, atomsPerMolecule=3.',
      );
    }
    return ParticleCountStudy(
      amountMoles: double.parse(match[1]!),
      atomsPerMolecule: int.parse(match[2]!),
    );
  }
}
