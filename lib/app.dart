import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'features/cad/presentation/cad_screen.dart';
import 'features/science_lab/science_lab_screen.dart';
import 'features/science_lab/text_visualization_screen.dart';
import 'features/canvas/presentation/canvas_screen.dart';
import 'features/canvas/presentation/notes_screen.dart';
import 'features/auth/presentation/account_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';

class SwordNoteApp extends ConsumerWidget {
  const SwordNoteApp({super.key});

  static final colorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0EA5E9), // sky-500
    brightness: Brightness.dark,
    surface: const Color(0xFF0F172A), // slate-900
    onSurface: const Color(0xFFE2E8F0), // slate-200
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
      scaffoldBackgroundColor: const Color(0xFF0F172A),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0F172A),
        elevation: 0,
        centerTitle: true,
      ),
    );
    return MaterialApp(
      title: 'SwordNote',
      debugShowCheckedModeBanner: false,
      theme: theme,
      initialRoute: '/',
      routes: {
        '/': (_) => const OnboardingGate(),
        '/canvas': (_) => const CanvasScreen(),
        '/science-lab': (_) => const ScienceLabScreen(),
        '/visualize': (context) {
          final text = ModalRoute.of(context)?.settings.arguments;
          return TextVisualizationScreen(initialText: text is String ? text : '');
        },
        '/cad': (context) {
          final argument = ModalRoute.of(context)?.settings.arguments;
          return CadScreen(
            initialSketch: argument is Uint8List ? argument : null,
          );
        },
        '/notes': (_) => const NotesScreen(),
        '/account': (_) => const AccountScreen(),
      },
    );
  }
}
