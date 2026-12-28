import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/theme.dart';
import 'features/settings/presentation/student_settings_screen.dart';

import 'features/cad/presentation/cad_screen.dart';
import 'features/science_lab/science_lab_screen.dart';
import 'features/science_lab/text_visualization_screen.dart';
import 'features/canvas/presentation/canvas_screen.dart';
import 'features/canvas/presentation/notes_screen.dart';
import 'features/auth/presentation/account_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';

class SwordNoteApp extends ConsumerWidget {
  const SwordNoteApp({super.key});

  static final colorScheme = AppTheme.colorScheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = AppTheme.studentTheme();
    return MaterialApp(
      title: 'SwordNote',
      debugShowCheckedModeBanner: false,
      theme: theme,
      initialRoute: '/',
      routes: {
        '/': (_) => const OnboardingGate(),
        '/canvas': (_) => const CanvasScreen(),
        '/solve': (_) => const TextVisualizationScreen(mathSolver: true),
        '/chemistry': (_) => const ScienceLabScreen.chemistry(),
        '/science-lab': (_) => const ScienceLabScreen(),
        '/visualize': (context) {
          final text = ModalRoute.of(context)?.settings.arguments;
          return TextVisualizationScreen(
            initialText: text is String ? text : '',
          );
        },
        '/cad': (context) {
          final argument = ModalRoute.of(context)?.settings.arguments;
          return CadScreen(
            initialSketch: argument is Uint8List ? argument : null,
          );
        },
        '/notes': (_) => const NotesScreen(),
        '/settings': (_) => const StudentSettingsScreen(),
        '/account': (_) => const AccountScreen(),
      },
    );
  }
}
