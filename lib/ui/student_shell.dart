import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/features/canvas/presentation/notes_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/ui/screens/home_screen.dart';

/// Four destinations retain their state after first visit. Focused note and
/// visualization routes are pushed above this shell, preserving back behavior.
class StudentShell extends ConsumerStatefulWidget {
  const StudentShell({super.key});
  @override
  ConsumerState<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends ConsumerState<StudentShell> {
  int _index = 0;
  final _pagesKey = GlobalKey();
  final List<Widget?> _pages = [const HomeScreen(), null, null, null];
  static const icons = [
    Icons.home_outlined,
    Icons.folder_open_outlined,
    Icons.auto_graph,
    Icons.settings_outlined,
  ];
  static const labels = ['Home', 'Notes', 'Visualize', 'Settings'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted)
        unawaited(ref.read(handwritingPreparationProvider).initialize());
    });
  }

  void _select(int index) {
    if (index == _index) return;
    setState(() {
      _pages[index] ??= switch (index) {
        0 => const HomeScreen(),
        1 => const NotesScreen(),
        2 => const TextVisualizationScreen(),
        _ => const StudentSettingsScreen(),
      };
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = IndexedStack(
      key: _pagesKey,
      index: _index,
      children: List.generate(
        _pages.length,
        (i) => _pages[i] ?? const SizedBox.shrink(),
      ),
    );
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          if (wide) {
            return Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _index,
                      onDestinationSelected: _select,
                      labelType: NavigationRailLabelType.all,
                      destinations: List.generate(
                        labels.length,
                        (i) => NavigationRailDestination(
                          icon: Icon(icons[i]),
                          label: Text(labels[i]),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pages),
                  ],
                ),
              ),
            );
          }
          return Scaffold(
            body: pages,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: List.generate(
                labels.length,
                (i) => NavigationDestination(
                  icon: Icon(icons[i]),
                  label: labels[i],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
