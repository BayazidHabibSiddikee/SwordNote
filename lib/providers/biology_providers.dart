import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/biology/biology_feature.dart';

final biologyFeatureProvider = Provider<BiologyFeature>((ref) => BiologyFeature());
