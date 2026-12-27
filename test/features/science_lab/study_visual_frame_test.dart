import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/study_visual_frame.dart';

void main() {
  testWidgets('wide study visual is capped and centered', (tester) async {
    const key = ValueKey('plot');
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 700,
            height: 400,
            child: StudyVisualFrame(aspectRatio: 2, child: SizedBox(key: key)),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(key)), const Size(600, 300));
    expect(tester.takeException(), isNull);
  });
  testWidgets('narrow and short viewports preserve the aspect ratio', (
    tester,
  ) async {
    const key = ValueKey('plot');
    for (final (width, height, expected) in [
      (240.0, 300.0, const Size(240, 120)),
      (700.0, 100.0, const Size(200, 100)),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              height: height,
              child: const StudyVisualFrame(
                aspectRatio: 2,
                child: SizedBox(key: key),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(key)), expected);
      expect(tester.takeException(), isNull);
    }
  });
}
