import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/startup/startup_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('SwordNote startup: Dart entry point reached.');
  // Keep the dataset notice in the APK and expose it through Settings.
  // LicenseRegistry loads only when someone opens the license page.
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'docs/recognition/third_party/BHMSDS_LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks([
      'Basic Handwritten Math Symbols Dataset (BHMSDS)',
    ], license);
  });
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'docs/recognition/third_party/FEMNIST_LEAF_LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(['Flower Labs FEMNIST / LEAF'], license);
  });
  runApp(const SwordNoteStartup());
}
