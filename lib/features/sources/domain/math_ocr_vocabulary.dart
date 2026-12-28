/// Decodes Math1D v2 byte-pair tokens into the recognizer's raw LaTeX.
///
/// The vocabulary must be the matching model's trusted, pinned vocabulary.
/// Decoding does not validate a transcription or authorize solving it.
class MathOcrVocabulary {
  MathOcrVocabulary._(this._expanded, this._ids);

  final List<List<String>> _expanded;
  final Map<String, int> _ids;

  int? tokenId(String value) => _ids[value];

  factory MathOcrVocabulary.fromJson(Map<String, dynamic> json) {
    final base = json['base_itos'];
    final itos = json['itos'];
    final merges = json['merges'];
    if (base is! List ||
        itos is! List ||
        merges is! List ||
        base.length < 4 ||
        itos.length > 4096 ||
        base.length + merges.length != itos.length ||
        base.any((token) => token is! String || token.length > 256) ||
        itos.any((token) => token is! String || token.length > 256)) {
      throw const FormatException('Invalid math OCR vocabulary.');
    }
    final expanded = <List<String>>[
      for (final token in base) [token as String],
    ];
    for (final merge in merges) {
      if (merge is! List ||
          merge.length != 3 ||
          merge[0] is! int ||
          merge[1] is! int ||
          merge[2] is! int) {
        throw const FormatException('Invalid math OCR merge.');
      }
      final a = merge[0] as int, b = merge[1] as int, id = merge[2] as int;
      if (id != expanded.length ||
          a < 0 ||
          b < 0 ||
          a >= id ||
          b >= id ||
          expanded[a].length + expanded[b].length > 256) {
        throw const FormatException('Invalid math OCR merge.');
      }
      expanded.add([...expanded[a], ...expanded[b]]);
    }
    return MathOcrVocabulary._(expanded, {
      for (var i = 0; i < itos.length; i++) itos[i] as String: i,
    });
  }

  /// Reconstruct the line-math form emitted by the upstream decoder.
  String decode(List<int> ids) {
    if (ids.length > 320) {
      throw const FormatException('Math OCR output is too long.');
    }
    final tokens = <String>[];
    const close = {
      '}1',
      ')1',
      ']1',
      r'\right)1',
      r'\right]1',
      r'\right}1',
      r'\right|1',
    };
    for (final id in ids) {
      if (id < 0 || id >= _expanded.length) {
        throw const FormatException('Unknown math OCR token.');
      }
      if (id <= 3) continue;
      for (var token in _expanded[id]) {
        if (token == r'\cont') continue;
        if (close.contains(token)) token = token.substring(0, token.length - 1);
        tokens.add(token);
      }
    }
    final out = StringBuffer();
    var inMath = false, inText = false;
    var previous = '';
    for (final token in tokens) {
      if (token == r'$' || token == r'$$') {
        out.write(token);
        inMath = !inMath;
        inText = false;
      } else if (inMath && token == r'\text{') {
        out.write(token);
        inText = true;
      } else if (inMath && inText && token == '}') {
        out.write(token);
        inText = false;
      } else {
        if (!(inMath && inText) &&
            RegExp(r'^\\[A-Za-z]+$').hasMatch(previous) &&
            RegExp(r'^[A-Za-z]').hasMatch(token)) {
          out.write(' ');
        }
        out.write(token == '␣' ? ' ' : token);
      }
      previous = token;
    }
    if (inMath) throw const FormatException('Unclosed math OCR delimiter.');
    return out.toString();
  }
}
