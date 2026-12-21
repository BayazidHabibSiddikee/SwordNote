import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../features/math/math_feature.dart';

final mathFeatureProvider = Provider<MathFeature>((ref) => MathFeature());
