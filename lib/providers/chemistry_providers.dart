import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/chemistry/chemistry_feature.dart';
import '../features/chemistry/pubchem_service.dart';

final chemistryFeatureProvider = Provider<ChemistryFeature>(
  (ref) => ChemistryFeature(),
);

final pubChemServiceProvider = Provider<PubChemService>((ref) {
  final service = PubChemService();
  ref.onDispose(service.close);
  return service;
});
