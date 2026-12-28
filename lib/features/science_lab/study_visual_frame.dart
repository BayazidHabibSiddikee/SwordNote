import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Keeps study plots compact and centered, like an illustration in a textbook.
class StudyVisualFrame extends StatelessWidget {
  const StudyVisualFrame({
    super.key,
    required this.aspectRatio,
    required this.child,
    this.maxHeight = 300,
  }) : assert(aspectRatio > 0),
       assert(maxHeight > 0);

  final double aspectRatio;
  final double maxHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final availableWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : maxHeight * aspectRatio;
      final availableHeight = constraints.maxHeight.isFinite
          ? constraints.maxHeight
          : maxHeight;
      final height = math.min(
        math.min(maxHeight, availableHeight),
        availableWidth / aspectRatio,
      );
      return Center(
        child: SizedBox(
          width: height * aspectRatio,
          height: height,
          child: child,
        ),
      );
    },
  );
}
