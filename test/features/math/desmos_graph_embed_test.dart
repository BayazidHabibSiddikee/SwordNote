import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/math/desmos_graph_embed.dart';

void main() {
  test('loads the current Desmos API and sets the recognized expression', () {
    final html = DesmosGraphEmbed.buildHtml(
      apiKey: 'public-key',
      expression: 'x^2 + 1',
    );

    expect(
      html,
      contains(
        'https://www.desmos.com/api/v1.13/calculator.js?apiKey=public-key',
      ),
    );
    expect(html, contains("id: 'swordnote-function'"));
    expect(html, contains(r'"y = x^2 + 1"'));
  });

  test(
    'encodes API key parameters and prevents closing the script element',
    () {
      final html = DesmosGraphEmbed.buildHtml(
        apiKey: 'key&mode=unexpected',
        expression: 'x</script><script>alert(1)</script>',
      );

      expect(html, contains('apiKey=key%26mode%3Dunexpected'));
      expect(html, isNot(contains('y = x</script>')));
      expect(html, contains(r'\u003C/script>'));
    },
  );
}
