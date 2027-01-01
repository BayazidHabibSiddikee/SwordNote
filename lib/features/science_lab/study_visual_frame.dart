import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Keeps study plots compact and centered, like an illustration in a textbook.
class StudyVisualFrame extends StatelessWidget {
  const StudyVisualFrame({
    super.key,
    required this.aspectRatio,
    required this.child,
    this.maxHeight = 160,
    this.compactMaxHeight = 104,
  });

  final double aspectRatio;
  final double maxHeight;
  final double compactMaxHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final availableWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : maxHeight * aspectRatio;
      final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
      final screenMaxHeight = phoneLayout
          ? math.min(maxHeight, compactMaxHeight)
          : maxHeight;
      final height = math.min(screenMaxHeight, availableWidth / aspectRatio);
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
