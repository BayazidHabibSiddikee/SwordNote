import 'dart:convert';

/// Builds a minimal Desmos API page for an already parsed graph expression.
class DesmosGraphEmbed {
  const DesmosGraphEmbed._();

  static String buildHtml({
    required String apiKey,
    required String expression,
  }) {
    final key = Uri.encodeQueryComponent(apiKey.trim());
    final latex = jsonEncode(
      'y = ${expression.trim()}',
    ).replaceAll('<', r'\u003C');
    return '''
<!doctype html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
    <style>
      html, body, #calculator { margin: 0; width: 100%; height: 100%; overflow: hidden; }
      body { background: #0b1220; }
    </style>
    <script src="https://www.desmos.com/api/v1.13/calculator.js?apiKey=$key"></script>
  </head>
  <body>
    <div id="calculator"></div>
    <script>
      const calculator = Desmos.GraphingCalculator(
        document.getElementById('calculator'),
        { expressions: true, keypad: true, settingsMenu: true }
      );
      calculator.setExpression({ id: 'swordnote-function', latex: $latex });
    </script>
  </body>
</html>
''';
  }
}
