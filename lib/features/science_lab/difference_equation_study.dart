import 'block_algebra_study.dart';
import 'exact_control_coefficient.dart';
import 'transfer_response_study.dart' show polynomial;
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction _sum(Iterable<SpanFraction> xs) => xs.fold(_zero, (a, b) => a + b);
BlockPolynomial _q(Iterable<SpanFraction> ascending) =>
    BlockPolynomial(ascending.toList().reversed);
String _qt(BlockPolynomial p) => polynomial(p.coefficients, variable: 'q');

enum DifferenceInput { step, impulse, finite }

class DifferenceSample {
  const DifferenceSample(
    this.k,
    this.input,
    this.impulse,
    this.zeroInput,
    this.zeroState,
    this.total,
  );
  final int k;
  final SpanFraction input, impulse, zeroInput, zeroState, total;
}

/// Abstract causal scalar recurrence, exact rational arithmetic. Prior input
/// is zero; output history is explicitly ordered y[-1],y[-2],....
class DifferenceEquationStudy {
  DifferenceEquationStudy._(
    Iterable<SpanFraction> a,
    Iterable<SpanFraction> b,
    Iterable<SpanFraction> history,
    this.inputKind,
    Iterable<SpanFraction> input,
    this.horizon,
    this.index,
  ) : a = List.unmodifiable(a),
      b = List.unmodifiable(b),
      history = List.unmodifiable(history),
      input = List.unmodifiable(input) {
    if (this.a.length > 4 ||
        this.b.isEmpty ||
        this.b.length > 5 ||
        this.history.length != this.a.length ||
        (this.a.isNotEmpty && this.a.last.isZero) ||
        horizon < 1 ||
        horizon > 40 ||
        index < 0 ||
        index > horizon ||
        this.input.isEmpty ||
        this.input.length > 24 ||
        (inputKind != DifferenceInput.finite && this.input.length != 1) ||
        [...this.a, ...this.b, ...this.history, ...this.input].any(
          (v) =>
              v.n.abs().toString().length > 5 ||
              v.d.toString().length > 5 ||
              v.n.abs() > v.d * BigInt.from(100),
        )) {
      throw const FormatException(
        'Use 0–4 recurrence coefficients (last nonzero if any), 1–5 input coefficients, matching history, bounded fractions (five digits per part, magnitude ≤100), horizon 1–40 and index within it.',
      );
    }
    steps;
    initialTerm;
    reducedB;
    reducedA;
  }
  final List<SpanFraction> a, b, history, input;
  final DifferenceInput inputKind;
  final int horizon, index;
  static const maxSourceLength = 4096;
  static const stepExample =
      'Difference: a=[1/2]; b=[1]; history=[0]; input=step(1); n=8; index=2';
  static const mixedExample =
      'Difference: a=[1/2]; b=[1]; history=[2]; input=step(1); n=8; index=2';
  static const delayExample =
      'Difference: a=[1/2]; b=[0,1]; history=[0]; input=impulse(1); n=8; index=2';
  static const secondExample =
      'Difference: a=[1,-1/4]; b=[1]; history=[0,0]; input=impulse(1); n=10; index=3';
  static const finiteExample =
      'Difference: a=[-1/2]; b=[1,1/2]; history=[0]; input=[1,2,-1]; n=8; index=2';
  static const cancellationExample =
      'Difference: a=[2]; b=[1,-2]; history=[1]; input=impulse(1); n=8; index=2';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*difference\s*:', caseSensitive: false).hasMatch(s);
  static DifferenceEquationStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*difference\s*:\s*a\s*=\s*\[([^\[\]]*)\]\s*;\s*b\s*=\s*\[([^\[\]]+)\]\s*;\s*history\s*=\s*\[([^\[\]]*)\]\s*;\s*input\s*=\s*(?:(step|impulse)\s*\(([^()]+)\)|\[([^\[\]]+)\])\s*;\s*n\s*=\s*(\d+)\s*;\s*index\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Difference: a=[1/2]; b=[1]; history=[0]; input=step(1); n=8; index=2.',
      );
    List<SpanFraction> list(String v) => v.trim().isEmpty
        ? []
        : v.split(',').map(parseExactControlCoefficient).toList();
    final n = int.tryParse(m[7]!), i = int.tryParse(m[8]!);
    if (n == null || i == null)
      throw const FormatException('Use bounded integer indices.');
    final kind = m[4] == null
        ? DifferenceInput.finite
        : m[4]!.toLowerCase() == 'step'
        ? DifferenceInput.step
        : DifferenceInput.impulse;
    return DifferenceEquationStudy._(
      list(m[1]!),
      list(m[2]!),
      list(m[3]!),
      kind,
      kind == DifferenceInput.finite
          ? list(m[6]!)
          : [parseExactControlCoefficient(m[5]!)],
      n,
      i,
    );
  }

  String get request =>
      'Difference: a=[${a.join(",")}]; b=[${b.join(",")}]; history=[${history.join(",")}]; input=${inputKind == DifferenceInput.finite ? '[${input.join(",")}]' : '${inputKind.name}(${input.single})'}; n=$horizon; index=$index';
  String get summary =>
      'Order ${a.length} · ${inputKind.name} input · k=0…$horizon';
  SpanFraction inputAt(int k) => k < 0
      ? _zero
      : switch (inputKind) {
          DifferenceInput.step => input.single,
          DifferenceInput.impulse => k == 0 ? input.single : _zero,
          DifferenceInput.finite => k < input.length ? input[k] : _zero,
        };
  String get equation =>
      'y[k] = ${[for (var i = 0; i < a.length; i++) '(${a[i]})y[k−${i + 1}]', for (var j = 0; j < b.length; j++) '(${b[j]})u[k−$j]'].join(" + ")}';
  String get characteristic =>
      polynomial([_one, ...a.map((v) => _zero - v)], variable: 'z');
  late final denominator = _q([_one, ...a.map((v) => _zero - v)]),
      numerator = _q(b);
  late final common = BlockPolynomial.gcd(denominator, numerator),
      reducedA = denominator.exactDivide(common),
      reducedB = numerator.exactDivide(common);
  bool get canceled => common.degree > 0;
  late final initialTerm = a.isEmpty
      ? BlockPolynomial.zero
      : _q(
          List.generate(
            a.length,
            (k) => _sum([
              for (var i = k + 1; i <= a.length; i++)
                a[i - 1] * history[i - k - 1],
            ]),
          ),
        );
  String get transformRelation =>
      '(${_qt(denominator)})Y(q) = (${_qt(numerator)})U(q) + (${_qt(initialTerm)})';
  String get transfer => 'H(q) = (${_qt(numerator)}) / (${_qt(denominator)})';
  String get reducedTransfer =>
      'H(q) = (${_qt(reducedB)}) / (${_qt(reducedA)})';
  List<SpanFraction> _recurrence(
    List<SpanFraction> prior,
    SpanFraction Function(int) u,
  ) {
    final y = <SpanFraction>[];
    for (var k = 0; k <= horizon; k++) {
      y.add(
        _sum([
          for (var i = 1; i <= a.length; i++)
            a[i - 1] * (k - i >= 0 ? y[k - i] : prior[i - k - 1]),
          for (var j = 0; j < b.length; j++) b[j] * u(k - j),
        ]),
      );
    }
    return y;
  }

  late final steps = () {
    final rest = List.filled(a.length, _zero),
        h = _recurrence(rest, (k) => k == 0 ? _one : _zero),
        zi = _recurrence(history, (_) => _zero),
        zs = _recurrence(rest, inputAt),
        total = _recurrence(history, inputAt);
    return List<DifferenceSample>.unmodifiable(
      List.generate(horizon + 1, (k) {
        final convolution = _sum([
          for (var j = 0; j <= k; j++) h[j] * inputAt(k - j),
        ]);
        if (convolution != zs[k] || zi[k] + zs[k] != total[k])
          throw const FormatException(
            'Exact convolution/superposition verification failed.',
          );
        return DifferenceSample(k, inputAt(k), h[k], zi[k], zs[k], total[k]);
      }),
    );
  }();
  DifferenceSample get selected => steps[index];
  DifferenceEquationStudy withIndex(int k) =>
      DifferenceEquationStudy._(a, b, history, inputKind, input, horizon, k);
}
