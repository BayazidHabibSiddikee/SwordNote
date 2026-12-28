import '../../science_lab/written_solve_problem.dart';

/// Candidate-only normalization of a narrowly supported formula OCR result.
/// This does not validate the image transcription and never executes a solve.
/// A caller must keep the original crop and raw text next to an editable draft.
class ScanFormulaDraft {
  const ScanFormulaDraft._(this.raw, this.reviewText);
  final String raw, reviewText;

  static ScanFormulaDraft? tryFromOcr(String raw) {
    if (raw.length > 256 || RegExp(r'[\r\n\x00-\x1f\x7f]').hasMatch(raw)) {
      return null;
    }
    var body = raw.trim();
    if (body.startsWith(r'$$') && body.endsWith(r'$$') && body.length > 4) {
      body = body.substring(2, body.length - 2).trim();
    }
    if (body.contains(r'$') || '='.allMatches(body).length != 1) return null;
    try {
      final sides = body.split('=');
      final left = _FormulaScanConverter(sides.first).convert();
      final right = _FormulaScanConverter(sides.last).convert();
      final reviewed = 'solve $left=$right';
      if (reviewed.length > 256 ||
          WrittenSolveProblem.tryParse(reviewed) == null) {
        return null;
      }
      return ScanFormulaDraft._(raw, reviewed);
    } on FormatException {
      return null;
    }
  }
}

class _FormulaScanConverter {
  _FormulaScanConverter(this.input);
  final String input;
  int _i = 0;
  static final _variable = RegExp(r'^[aAbBcCxXyYzZ]$');
  static final _ordinary = RegExp(r'^[0-9aAbBcCxXyYzZ+\-*/().]$');
  static final _decimal = RegExp(r'^[0-9]{1,6}(?:\.[0-9]{1,6})?$');

  Never _reject() => throw const FormatException('Unsupported OCR formula');

  bool _take(String token) {
    if (!input.startsWith(token, _i)) return false;
    _i += token.length;
    return true;
  }

  String _group(int depth) {
    if (!_take('{')) _reject();
    return _read(depth + 1, group: true);
  }

  String convert() {
    final output = _read(0);
    if (_i != input.length || output.isEmpty) _reject();
    return output;
  }

  String _read(int depth, {bool group = false}) {
    if (depth > 4) _reject();
    final out = StringBuffer();
    bool ended = !group;
    String previous = '';
    bool gap = false;
    void emit(String value) {
      // Do not silently concatenate OCR-separated numbers or variables.
      if (gap &&
          previous.isNotEmpty &&
          RegExp(r'[0-9.]$').hasMatch(previous) &&
          RegExp(r'^[0-9.]').hasMatch(value))
        _reject();
      if (previous.isNotEmpty &&
          _variable.hasMatch(previous[previous.length - 1]) &&
          (_variable.hasMatch(value[0]) || RegExp(r'^[0-9.]').hasMatch(value)))
        _reject();
      out.write(value);
      previous = value;
      gap = false;
    }

    while (_i < input.length) {
      final c = input[_i];
      if (c == ' ') {
        gap = true;
        _i++;
        continue;
      }
      if (c == '}') {
        if (!group) _reject();
        _i++;
        ended = true;
        break;
      }
      if (_take(r'\frac')) {
        // Decline adjacency to another atom: e.g. 2 1/3 may mean a mixed
        // number, not multiplication. Require an explicit operator.
        if (previous.isNotEmpty &&
            RegExp(r'[0-9.aAbBcCxXyYzZ)]$').hasMatch(previous))
          _reject();
        final numerator = _group(depth);
        final denominator = _group(depth);
        if (numerator.isEmpty ||
            !_decimal.hasMatch(denominator) ||
            double.parse(denominator) == 0)
          _reject();
        // Parenthesize the entire fraction, including the numerator. No
        // adjoining operation can accidentally change the intended scope.
        final remaining = input.substring(_i).trimLeft();
        final coefficient = RegExp(r'^(?:[aAbBcCxXyYzZ])(?=$|[+\-−*/)^} ])')
            .hasMatch(remaining);
        if (remaining.isNotEmpty &&
            !coefficient &&
            !RegExp(r'^[+\-−*/)}]').hasMatch(remaining)) {
          _reject();
        }
        emit('(($numerator)/$denominator)');
        // A stacked fractional coefficient immediately before a single
        // variable is multiplication, not an ambiguous mixed number.
        if (coefficient) emit('*');
      } else if (_take(r'\,')) {
        // TeX thin space is allowed only in a numeric coefficient, never
        // between digits or arbitrary atoms.
        if (!RegExp(r'[0-9]$').hasMatch(previous) ||
            !RegExp(r'^[aAbBcCxXyYzZ](?=$|[+\-−*/)^} ])')
                .hasMatch(input.substring(_i))) {
          _reject();
        }
      } else if (_take(r'\text') || _take(r'\mathrm')) {
        // Only a single math variable, never arbitrary prose or units.
        if (!_take('{') || _i >= input.length) _reject();
        final variable = input[_i++];
        if (!_variable.hasMatch(variable) || !_take('}')) _reject();
        emit(variable);
      } else if (_take('^')) {
        String exponent;
        if (_take('{')) {
          if (_i >= input.length) _reject();
          exponent = input[_i++];
          if (!_take('}')) _reject();
        } else {
          if (_i >= input.length) _reject();
          exponent = input[_i++];
        }
        if (!RegExp(r'^[012]$').hasMatch(exponent)) _reject();
        emit('^$exponent');
      } else if (_ordinary.hasMatch(c)) {
        emit(c);
        _i++;
      } else if (c == '−') {
        emit('-');
        _i++;
      } else {
        // Includes em/en dashes, unknown commands, braces, prose, multiple
        // equations, subscript, hidden expression separators and punctuation.
        _reject();
      }
    }
    if (!ended) _reject();
    final result = out.toString();
    return result;
  }
}
