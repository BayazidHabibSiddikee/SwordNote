import 'arithmetic_study.dart';
import 'bangla_numerals.dart';
import 'fraction_study.dart';
import 'numeracy_study.dart';

/// One supported, complete English question with the student's actual values.
/// This is a bounded grammar, not general language understanding or OCR.
class WrittenMathProblem {
  const WrittenMathProblem._({
    required this.source,
    required this.intent,
    required this.request,
    this.arithmetic,
    this.fractions,
    this.numeracy,
  });

  final String source, intent, request;
  final ArithmeticStudy? arithmetic;
  final FractionStudy? fractions;
  final NumeracyStudy? numeracy;

  static const _whole = r'([0-9]{1,3})';
  static const _fraction = r'([0-9]{1,3} */ *[0-9]{1,3})';
  static const _objects =
      r'(apples|pencils|counters|books|marbles|stickers|blocks)';
  static const _decimal = r'([0-9]{1,6}(?:\.[0-9]{1,6})?)';

  /// Validate the entire sentence and delegate numerical limits to the actual
  /// worksheet. Do not extract arbitrary numbers, strip units/nouns, infer
  /// an answer from related examples, or accept extra conditions.
  static WrittenMathProblem? tryParse(String source) {
    if (source.length > 256 ||
        RegExp(r'[\r\n\x00-\x08\x0b-\x1f\x7f]').hasMatch(source)) {
      return null;
    }
    final text = normalizeBanglaNumerals(source)
        .trim()
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceFirst(RegExp(r'[.?]$'), '')
        .trim();

    RegExpMatch? match(String pattern) {
      final m = RegExp('^$pattern\$', caseSensitive: false).firstMatch(text);
      return m != null && m.end == text.length ? m : null;
    }

    WrittenMathProblem whole(String a, String op, String b, String intent) {
      final request = 'Arithmetic: $a $op $b';
      final study = ArithmeticStudy.parse(request);
      // Unqualified division is not necessarily integer quotient/remainder.
      // Only accept exact whole quotients in this lane.
      if (study.operation == ArithmeticOperation.divide &&
          study.remainder != 0) {
        throw const FormatException(
          'This division requires a fractional answer.',
        );
      }
      return WrittenMathProblem._(
        source: source,
        intent: intent,
        request: request,
        arithmetic: study,
      );
    }

    WrittenMathProblem fraction(String a, String op, String b, String intent) {
      final request = 'Fraction: $a $op $b';
      return WrittenMathProblem._(
        source: source,
        intent: intent,
        request: request,
        fractions: FractionStudy.parse(request),
      );
    }

    WrittenMathProblem number(String request, String intent) =>
        WrittenMathProblem._(
          source: source,
          intent: intent,
          request: request,
          numeracy: NumeracyStudy.parse(request),
        );

    try {
      if (match('add $_whole and $_whole') case final m?) {
        return whole(m[1]!, '+', m[2]!, 'Add the two whole numbers');
      }
      if (match('subtract $_whole from $_whole') case final m?) {
        return whole(
          m[2]!,
          '−',
          m[1]!,
          'Starting amount minus the amount removed',
        );
      }
      if (match('multiply $_whole by $_whole') case final m?) {
        return whole(m[1]!, '×', m[2]!, 'Multiply the two whole numbers');
      }
      if (match('divide $_whole by $_whole') case final m?) {
        return whole(
          m[1]!,
          '÷',
          m[2]!,
          'Dividend divided by divisor (exact whole quotient)',
        );
      }
      if (match('add $_fraction and $_fraction') case final m?) {
        return fraction(m[1]!, '+', m[2]!, 'Add fractions of the same whole');
      }
      if (match('subtract $_fraction from $_fraction') case final m?) {
        return fraction(
          m[2]!,
          '−',
          m[1]!,
          'Starting fraction minus the fraction removed',
        );
      }
      // Same explicitly named countable object throughout the problem.
      // No unit conversions or mixed categories are inferred.
      if (match(
            'there are $_whole $_objects\\. $_whole more $_objects are added\\. how many $_objects are there now',
          )
          case final m?) {
        final noun = m[2]!.toLowerCase();
        if (m[4]!.toLowerCase() != noun || m[5]!.toLowerCase() != noun)
          return null;
        return whole(
          m[1]!,
          '+',
          m[3]!,
          'Count $noun initially present and added',
        );
      }
      if (match(
            'there are $_whole $_objects\\. $_whole $_objects are removed\\. how many $_objects remain',
          )
          case final m?) {
        final noun = m[2]!.toLowerCase();
        if (m[4]!.toLowerCase() != noun || m[5]!.toLowerCase() != noun)
          return null;
        return whole(
          m[1]!,
          '−',
          m[3]!,
          'Count $noun initially present minus those removed',
        );
      }
      if (match('what is $_decimal *% of $_decimal') case final m?) {
        return number(
          'Percentage: ${m[1]}% of ${m[2]}',
          'Percentage of the given whole, not its change',
        );
      }
      if (match(
            '(?:what is the )?percentage change from $_decimal to $_decimal',
          )
          case final m?) {
        return number(
          'Percentage change: ${m[1]} to ${m[2]}',
          'Original value to new value; relative change using the original as base',
        );
      }
      if (match(
            '(?:a )?price (rises|falls) from $_decimal to $_decimal\\. (?:find|calculate) the percentage (increase|decrease)',
          )
          case final m?) {
        final study = number(
          'Percentage change: ${m[2]} to ${m[3]}',
          'Original price to new price; signed relative change (negative means a decrease)',
        );
        final rise = m[1]!.toLowerCase() == 'rises';
        final increase = m[4]!.toLowerCase() == 'increase';
        final sign = study.numeracy!.result!.n.sign;
        if (rise != increase || (rise ? sign <= 0 : sign >= 0)) return null;
        return study;
      }
      if (match(
            '(?:divide|share) $_decimal in the ratio $_decimal *: *$_decimal',
          )
          case final m?) {
        return number(
          'Ratio: ${m[2]}:${m[3]}, total=${m[1]}',
          'Split a divisible quantity into the stated ratio (not whole-object counts)',
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
