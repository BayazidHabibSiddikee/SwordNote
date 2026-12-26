import 'package:flutter/material.dart';

import 'core/startup/startup_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('SwordNote startup: Dart entry point reached.');
  runApp(const SwordNoteStartup());
}
