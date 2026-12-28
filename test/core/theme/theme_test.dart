import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/theme/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'offline theme fonts include math and supported writing scripts',
    () async {
      final theme = AppTheme.studentTheme();

      expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
      expect(
        theme.textTheme.bodyMedium?.fontFamilyFallback,
        AppTheme.fontFallback,
      );

      for (final font in [
        'assets/fonts/NotoSans-Regular.ttf',
        'assets/fonts/NotoSansMath-Regular.ttf',
        'assets/fonts/NotoSansBengali-Regular.ttf',
        'assets/fonts/NotoSansTamil-Regular.ttf',
      ]) {
        expect(
          (await rootBundle.load(font)).lengthInBytes,
          greaterThan(0),
          reason: font,
        );
      }
    },
  );
}
