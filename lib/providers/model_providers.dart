import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/model/model_service.dart';
import '../services/model/handwriting_preparation.dart';

/// Provider for the on-device model service (singleton).
final modelServiceProvider = Provider<ModelService>((ref) {
  return ModelService();
});

/// Async provider that loads the model on first access.
final modelServiceLoadedProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, key) async {
      final service = ref.watch(modelServiceProvider);
      return service.load();
    });

/// Native prose recognition is mobile-only. Bundled Dart maths OCR is separate.
final nativeHandwritingSupportedProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS),
);

final handwritingPreparationProvider = Provider<HandwritingPreparation>((ref) {
  final preparation = HandwritingPreparation(
    model: ref.watch(modelServiceProvider),
    loadPreferences: SharedPreferences.getInstance,
    supported: ref.watch(nativeHandwritingSupportedProvider),
  );
  ref.onDispose(preparation.dispose);
  return preparation;
});
