import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'math_symbol_weights.dart';
import 'math_symbol_weights_v3.dart' as v3;
import 'models.dart';

/// Tiny local OCR for a deliberately bounded alphabet and one-line ink.
/// It is not a full mathematical expression recognizer. Only narrowly
/// validated decimal points and single-digit superscripts are supported;
/// stacked fractions, parentheses, non-Latin symbols and matrices still
/// require a different recognizer.
class MathSymbolOcr {
  const MathSymbolOcr();

  static const int maxPoints = 4000;
  static const int maxRawPoints = 40000;
  static const int maxStrokes = 128;
  static const int maxGlyphs = 32;
  static const _minimumMargin = 1.2;
  static const _minimumScore = .75;
  static const _unsupported =
      'Math OCR could not read this safely. Use a smaller single-line selection '
      'with digits, Latin letters and supported operators; review or enter the text manually.';

  static final _w1 = _decode(mathSymbolLayer1Weights);
  static final _w2 = _decode(mathSymbolLayer2Weights);
  static final _newW1 = _decode(v3.mathSymbolLayer1Weights);
  static final _newW2 = _decode(v3.mathSymbolLayer2Weights);

  static Int8List _decode(String packed) {
    final bytes = base64Decode(packed);
    return Int8List.view(bytes.buffer, bytes.offsetInBytes, bytes.length);
  }

  RecognitionResult recognize(
    List<List<InkSample>> input, {
    bool expanded = true,
    bool allowPartial = false,
  }) {
    if (input.isEmpty ||
        input.length > maxStrokes ||
        input.any((s) => s.isEmpty)) {
      return const RecognitionResult.failure(_unsupported);
    }
    var count = 0;
    for (final stroke in input) {
      count += stroke.length;
      if (count > maxRawPoints ||
          stroke.any(
            (p) =>
                !p.x.isFinite ||
                !p.y.isFinite ||
                p.x.abs() > 1e8 ||
                p.y.abs() > 1e8,
          )) {
        return const RecognitionResult.failure(_unsupported);
      }
    }
    // Stylus hardware can send thousands of samples for a small equation.
    // Reduce only oversampled strokes, never the original saved notebook ink.
    final bounded = count <= maxPoints ? input : _reduceDenseInk(input);
    if (bounded == null) return const RecognitionResult.failure(_unsupported);
    final original = _recognizeValidated(
      bounded,
      expanded: expanded,
      allowPartial: expanded && allowPartial,
    );
    // A separate layout pass runs only after a failed ordinary reading.
    // It must prove a complete equality and explicit decimal/exponent
    // geometry before inserting any notation. No trained-symbol thresholds
    // are relaxed, and existing accepted baseline readings are unchanged.
    if (original.error != null || original.text.contains('□')) {
      final structured = _structuredEquality(
        bounded,
        expanded: expanded,
        allowPartial: expanded && allowPartial,
      );
      if (structured != null) return structured;
    }
    // A merged pair may be confidently misclassified as one symbol.
    // A unique, non-touching two-glyph partition supplies independent
    // layout evidence; preserve the previous reading for explicit review.
    final separated = _separateWeakOverlap(bounded, expanded: expanded);
    if (separated != null) {
      if (original.error != null || original.text.contains('□'))
        return separated;
      if (original.text != separated.text) {
        return RecognitionResult.fromCandidates([
          separated.text,
          ...separated.alternatives.take(3),
          original.text,
        ], symbolAlternatives: separated.symbolAlternatives);
      }
    }
    // An operator-shaped pair embedded in a wider merged glyph can
    // disappear from a confidently accepted reading. If it cannot be
    // safely separated, block solver use until the student reviews it.
    if (separated == null) {
      final conflict = _embeddedOperatorConflict(
        bounded,
        original,
        allowPartial: expanded && allowPartial,
      );
      if (conflict != null) return conflict;
    }
    // Keep the expanded Latin model's accuracy/decline boundary unchanged
    // until the retrained candidate passes independent glyph validation.
    if (expanded || original.error != _unsupported) return original;
    // A classroom equation often slopes across the page. Retry only a
    // geometrically coherent, gently sloped line that the same recognizer
    // declined; never replace an existing accepted reading or ambiguity.
    final corrected = _deskewLine(bounded);
    if (corrected == null) return original;
    final retry = _recognizeValidated(corrected, expanded: false);
    return retry.error == null ? retry : original;
  }

  /// Iterative bounded polyline simplification. Error tolerance is relative
  /// to each stroke, not the page, so small dots and symbols are not erased.
  /// No arbitrary downsampling or relaxed model acceptance thresholds.
  static List<List<InkSample>>? _reduceDenseInk(List<List<InkSample>> input) {
    final output = <List<InkSample>>[];
    var total = 0;
    var work = 0;
    const maxWork = 2000000;
    for (final stroke in input) {
      if (stroke.length <= 2) {
        output.add(stroke);
        total += stroke.length;
      } else {
        final box = _Box.fromStrokes([stroke]);
        final tolerance = math.max(box.width, box.height) / 512;
        final keep = Uint8List(stroke.length);
        keep[0] = keep[stroke.length - 1] = 1;
        final spans = <(int, int)>[(0, stroke.length - 1)];
        while (spans.isNotEmpty) {
          final (start, end) = spans.removeLast();
          final a = stroke[start], b = stroke[end];
          final dx = b.x - a.x, dy = b.y - a.y;
          final length2 = dx * dx + dy * dy;
          var farthest = -1;
          var maxDistance2 = tolerance * tolerance;
          for (var i = start + 1; i < end; i++) {
            if (++work > maxWork) return null;
            final point = stroke[i];
            final t = length2 == 0
                ? 0.0
                : (((point.x - a.x) * dx + (point.y - a.y) * dy) / length2)
                      .clamp(0.0, 1.0);
            final ex = point.x - (a.x + t * dx);
            final ey = point.y - (a.y + t * dy);
            final distance2 = ex * ex + ey * ey;
            if (distance2 > maxDistance2) {
              maxDistance2 = distance2;
              farthest = i;
            }
          }
          if (farthest >= 0) {
            keep[farthest] = 1;
            spans.add((start, farthest));
            spans.add((farthest, end));
          }
        }
        final reduced = [
          for (var i = 0; i < stroke.length; i++)
            if (keep[i] == 1) stroke[i],
        ];
        output.add(reduced);
        total += reduced.length;
      }
      if (total > maxPoints) return null;
    }
    return output;
  }

  RecognitionResult _recognizeValidated(
    List<List<InkSample>> input, {
    required bool expanded,
    bool allowPartial = false,
    List<List<List<InkSample>>>? separatedGroups,
  }) {
    final groups = separatedGroups ?? _group(input);
    if (groups.isEmpty || groups.length > maxGlyphs) {
      return const RecognitionResult.failure(_unsupported);
    }
    final boxes = groups.map(_Box.fromStrokes).toList(growable: false);
    final whole = _Box.fromStrokes(input);
    if (whole.width <= 0 || whole.height <= 0) {
      // A single line or tap has no stable drawing area; don't hallucinate.
      return const RecognitionResult.failure(_unsupported);
    }
    final glyphs = <String>[];
    final alternatives = <int, List<String>>{};
    for (var i = 0; i < groups.length; ++i) {
      final group = groups[i], box = boxes[i];
      // Equals is not a learned class. It is a separate narrow layout rule.
      if (_equals(group)) {
        glyphs.add('=');
        continue;
      }
      if (group.length > 4 ||
          math.max(box.width, box.height) <= 1e-8 ||
          (groups.length > 1 && box.width > whole.height * 1.7)) {
        return const RecognitionResult.failure(_unsupported);
      }
      final scores = _predict(_raster(group, box), expanded: expanded);
      final reading = _interpret(scores, expanded: expanded);
      if (reading == null) {
        if (!allowPartial) return const RecognitionResult.failure(_unsupported);
        glyphs.add('□'); // explicit unknown, not a predicted symbol
        continue;
      }
      glyphs.add(reading.first);
      if (reading.length > 1) alternatives[i] = reading.skip(1).toList();
    }
    final unknowns = glyphs.where((g) => g == '□').length;
    if (unknowns > 0) {
      // Only salvage a mostly readable, single-line equality. Do not
      // transform a superscript, two rows or arbitrary prose into a formula.
      final text = glyphs.join();
      if (unknowns != 1 ||
          glyphs.length < 4 ||
          '='.allMatches(text).length != 1 ||
          text.startsWith('=') ||
          text.endsWith('=') ||
          !RegExp(r'^[0-9A-Za-z+\-/=□]+$').hasMatch(text) ||
          RegExp(r'[+\-/=]{2}').hasMatch(text) ||
          !_isBaseline(boxes, glyphs.map((g) => g == '□' ? 'X' : g).toList())) {
        return const RecognitionResult.failure(_unsupported);
      }
      return RecognitionResult.fromCandidates([
        text,
      ], symbolAlternatives: alternatives);
    }
    if (!_isBaseline(boxes, glyphs)) {
      return const RecognitionResult.failure(_unsupported);
    }
    final text = glyphs.join();
    if (!RegExp(r'^[0-9A-Za-z+\-/=]+$').hasMatch(text) ||
        '='.allMatches(text).length > 1 ||
        text.startsWith('=') ||
        text.endsWith('=') ||
        RegExp(r'[+\-/=]{2}').hasMatch(text)) {
      return const RecognitionResult.failure(_unsupported);
    }
    // The UI must show the original ink and this hypothesis for review.
    // Scores are not calibrated probabilities or claims of correctness.
    if (alternatives.values.fold<int>(0, (n, values) => n + values.length) >
        4) {
      return const RecognitionResult.failure(
        'Several characters are ambiguous. Select fewer symbols or enter the text manually.',
      );
    }
    // Each uncertain position gets a reviewable alternative. Never silently
    // substitute a physical quantity's case or confuse letters with digits.
    final candidates = [text];
    for (final entry in alternatives.entries) {
      for (final alternate in entry.value) {
        final variant = List<String>.of(glyphs)..[entry.key] = alternate;
        candidates.add(variant.join());
      }
    }
    // If there is room, include a combined interpretation to avoid requiring
    // the reader to manually edit multiple uncertain positions.
    if (alternatives.length > 1 && candidates.length < 5) {
      final variant = List<String>.of(glyphs);
      for (final entry in alternatives.entries) {
        variant[entry.key] = entry.value.first;
      }
      candidates.add(variant.join());
    }
    return RecognitionResult.fromCandidates(
      candidates,
      symbolAlternatives: alternatives,
    );
  }

  /// Retry a single clearly separated pair whose x projections slightly
  /// overlap. This is useful for naturally slanted, close handwriting,
  /// but never split touching or crossing strokes, a valid equals sign,
  /// or multiple uncertain partitions. An existing accepted alternative
  /// is retained for review when the independent geometry proves a split.
  RecognitionResult? _separateWeakOverlap(
    List<List<InkSample>> input, {
    required bool expanded,
  }) {
    final groups = _group(input);
    if (groups.length < 3 || groups.length >= maxGlyphs) return null;
    final heights = [
      for (final g in groups)
        if (!_equals(g) && _Box.fromStrokes(g).height > 0)
          _Box.fromStrokes(g).height,
    ]..sort();
    if (heights.length < 2) return null;
    final h = heights[heights.length ~/ 2];
    if (h <= 1e-8) return null;
    List<List<List<InkSample>>>? candidate;
    for (var index = 0; index < groups.length; index++) {
      final original = groups[index];
      if (original.length < 2 || original.length > 8 || _equals(original))
        continue;
      final sorted = List<List<InkSample>>.of(original)
        ..sort(
          (a, b) =>
              _Box.fromStrokes([a]).cx.compareTo(_Box.fromStrokes([b]).cx),
        );
      for (var split = 1; split < sorted.length; split++) {
        final left = sorted.take(split).toList(),
            right = sorted.skip(split).toList();
        if (left.length > 4 || right.length > 4) continue;
        final a = _Box.fromStrokes(left), b = _Box.fromStrokes(right);
        final overlap = a.right - b.left;
        if (a.width < .16 * h ||
            b.width < .16 * h ||
            overlap < -0.01 * h ||
            overlap > .12 * h ||
            overlap > .18 * math.min(a.width, b.width) ||
            b.cx - a.cx < .38 * h ||
            (a.cy - b.cy).abs() > .30 * h ||
            (a.height < .45 * h && !_equals(left)) ||
            (b.height < .45 * h && !_equals(right)) ||
            a.height > 1.6 * h ||
            b.height > 1.6 * h)
          continue;
        if (!_separatedInk(left, right, .045 * h)) continue;
        final result = [
          ...groups.take(index),
          left,
          right,
          ...groups.skip(index + 1),
        ];
        if (result.where(_equals).length != 1) continue;
        if (candidate != null)
          return null; // geometry does not determine a unique split
        candidate = result;
      }
    }
    if (candidate == null) return null;
    final r = _recognizeValidated(
      input,
      expanded: expanded,
      separatedGroups: candidate,
    );
    // Only complete reviewed equality drafts are recovered. Never coerce
    // uncertain text to an answer, and do not accept partial groups here.
    return r.error == null && r.text.contains('=') ? r : null;
  }

  static RecognitionResult? _embeddedOperatorConflict(
    List<List<InkSample>> input,
    RecognitionResult original, {
    required bool allowPartial,
  }) {
    final groups = _group(input);
    if (groups.length < 3 || groups.length > maxGlyphs) return null;
    final complete =
        original.error == null &&
        original.text.length == groups.length &&
        !original.text.contains('□');
    final bodyHeights = [
      for (final g in groups)
        if (!_equals(g) && _Box.fromStrokes(g).height > 0)
          _Box.fromStrokes(g).height,
    ]..sort();
    if (bodyHeights.length < 2) return null;
    final h = bodyHeights[bodyHeights.length ~/ 2];
    if (h <= 1e-8) return null;
    final conflicts = <int>[];
    final hasEquality = groups.any(_equals);
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      if (g.length < 3 || g.length > 8 || _equals(g)) continue;
      for (var a = 0; a < g.length; a++) {
        for (var b = a + 1; b < g.length; b++) {
          final pair = [g[a], g[b]];
          // A hidden plus is only evidence inside an otherwise detected
          // equality. A missing equals itself is evidence of layout loss.
          final sign = _equals(pair)
              ? '='
              : hasEquality && _plusGeometry(pair, h)
              ? '+'
              : null;
          if (sign == null || (complete && original.text[i] == sign)) continue;
          if (!complete && (sign != '=' || hasEquality)) continue;
          final op = _Box.fromStrokes(pair);
          final remaining = [
            for (var k = 0; k < g.length; k++)
              if (k != a && k != b) g[k],
          ];
          final other = _Box.fromStrokes(remaining);
          final outside = math.max(
            op.left - other.left,
            other.right - op.right,
          );
          if (outside < .25 * h ||
              other.height < .45 * h ||
              (other.cy - op.cy).abs() > .35 * h ||
              (other.cx - op.cx).abs() < .35 * h)
            continue;
          if (!conflicts.contains(i)) conflicts.add(i);
        }
      }
    }
    if (conflicts.isEmpty) return null;
    if (!allowPartial || !complete || conflicts.length != 1) {
      return const RecognitionResult.failure(
        'Overlapping writing may hide an operator. Separate the marks or review the text manually.',
        requiresLayoutReview: true,
      );
    }
    final index = conflicts.single;
    final draft = original.text.split('')..[index] = '□';
    return RecognitionResult.fromCandidates(
      [draft.join()],
      symbolAlternatives: {
        for (final e in original.symbolAlternatives.entries)
          if (e.key != index) e.key: e.value,
      },
      requiresLayoutReview: true,
    );
  }

  static bool _plusGeometry(List<List<InkSample>> pair, double h) {
    final a = _Box.fromStrokes([pair[0]]), b = _Box.fromStrokes([pair[1]]);
    final horizontal = a.width > a.height ? a : b;
    final vertical = identical(horizontal, a) ? b : a;
    if (horizontal.width < .35 * h ||
        horizontal.width > 1.15 * h ||
        vertical.height < .35 * h ||
        vertical.height > 1.2 * h ||
        horizontal.height > horizontal.width * .16 ||
        vertical.width > vertical.height * .16)
      return false;
    // Cross through the middle rather than a T joint or an end cap.
    if ((vertical.cx - horizontal.cx).abs() > .25 * horizontal.width ||
        (horizontal.cy - vertical.cy).abs() > .25 * vertical.height)
      return false;
    return !_separatedInk([pair[0]], [pair[1]], .025 * h);
  }

  static bool _separatedInk(
    List<List<InkSample>> left,
    List<List<InkSample>> right,
    double gap,
  ) {
    var work = 0;
    final gap2 = gap * gap;
    for (final a in left) {
      for (final b in right) {
        for (var i = 0; i < math.max(1, a.length - 1); i++) {
          final p = a[i], q = a[math.min(i + 1, a.length - 1)];
          for (var j = 0; j < math.max(1, b.length - 1); j++) {
            if (++work > 100000) return false;
            final r = b[j], s = b[math.min(j + 1, b.length - 1)];
            // Cheap inflated AABB rejection before exact segment proximity.
            if (math.max(p.x, q.x) + gap < math.min(r.x, s.x) ||
                math.max(r.x, s.x) + gap < math.min(p.x, q.x) ||
                math.max(p.y, q.y) + gap < math.min(r.y, s.y) ||
                math.max(r.y, s.y) + gap < math.min(p.y, q.y))
              continue;
            double orient(InkSample u, InkSample v, InkSample w) =>
                (v.x - u.x) * (w.y - u.y) - (v.y - u.y) * (w.x - u.x);
            final o1 = orient(p, q, r),
                o2 = orient(p, q, s),
                o3 = orient(r, s, p),
                o4 = orient(r, s, q);
            if (o1 * o2 < 0 && o3 * o4 < 0) return false;
            double distance2(InkSample point, InkSample u, InkSample v) {
              final dx = v.x - u.x, dy = v.y - u.y, length = dx * dx + dy * dy;
              final t = length == 0
                  ? 0.0
                  : (((point.x - u.x) * dx + (point.y - u.y) * dy) / length)
                        .clamp(0.0, 1.0);
              final ex = point.x - u.x - dx * t, ey = point.y - u.y - dy * t;
              return ex * ex + ey * ey;
            }

            if (distance2(p, r, s) <= gap2 ||
                distance2(q, r, s) <= gap2 ||
                distance2(r, p, q) <= gap2 ||
                distance2(s, p, q) <= gap2)
              return false;
          }
        }
      }
    }
    return true;
  }

  /// Recognize one clear decimal dot or one small raised digit in a
  /// single-line equality. This deliberately rejects standalone raised ink,
  /// two rows, subscripts, ambiguous overlapping glyphs and nested powers.
  RecognitionResult? _structuredEquality(
    List<List<InkSample>> input, {
    required bool expanded,
    required bool allowPartial,
  }) {
    final groups = _group(input);
    if (groups.length < 4 || groups.length > maxGlyphs) return null;
    final boxes = groups.map(_Box.fromStrokes).toList();
    final equality = [
      for (var i = 0; i < groups.length; ++i)
        if (_equals(groups[i])) i,
    ];
    if (equality.length != 1 ||
        equality.single == 0 ||
        equality.single == groups.length - 1)
      return null;
    final eq = equality.single;
    // Ordinary body glyphs determine the baseline, independent of the
    // smaller mark. Equals bars are excluded from this height estimate.
    final heights = [
      for (var i = 0; i < boxes.length; i++)
        if (i != eq && boxes[i].height > 0) boxes[i].height,
    ]..sort();
    if (heights.length < 2) return null;
    final height = heights[heights.length ~/ 2];
    if (height <= 1e-8) return null;
    final anchors = [
      for (var i = 0; i < boxes.length; i++)
        if (i != eq &&
            boxes[i].height >= .72 * height &&
            boxes[i].height <= 1.5 * height)
          boxes[i],
    ];
    if (anchors.length < 2) return null;
    final centers = anchors.map((b) => b.cy).toList()..sort();
    final center = centers[centers.length ~/ 2];
    if (anchors.any((b) => (b.cy - center).abs() > .25 * height) ||
        (boxes[eq].cy - center).abs() > .32 * height)
      return null;

    final glyphs = <String>[];
    final alternatives = <int, List<String>>{};
    var decoration = -1;
    var exponent = false;
    for (var i = 0; i < groups.length; i++) {
      final b = boxes[i], g = groups[i];
      if (i == eq) {
        glyphs.add('=');
        continue;
      }
      // Dot: a compact tap/mark by the bottom of the digits, not a stray
      // midline dot, i-dot, or minus bar. Check neighbors after recognition.
      final dot =
          g.length == 1 &&
          math.max(b.height, b.width) <= .20 * height &&
          b.cy - center >= .27 * height &&
          b.cy - center <= .66 * height;
      if (dot) {
        if (decoration != -1 || i == 0 || i == groups.length - 1) return null;
        decoration = i;
        glyphs.add('.');
        continue;
      }
      if (g.length > 4 ||
          math.max(b.width, b.height) <= 1e-8 ||
          b.width > 1.7 * height)
        return null;
      final reading = _interpret(
        _predict(_raster(g, b), expanded: expanded),
        expanded: expanded,
      );
      if (reading == null) return null;
      final raised =
          b.height >= .30 * height &&
          b.height <= .68 * height &&
          center - b.cy >= .40 * height &&
          center - b.cy <= 1.07 * height &&
          b.bottom <= center + .02 * height;
      if (raised) {
        if (decoration != -1 ||
            i == 0 ||
            !RegExp(r'^[0-9A-Za-z]$').hasMatch(glyphs.last) ||
            !RegExp(r'^[0-9]$').hasMatch(reading.first))
          return null;
        // A letter/digit ambiguity is never silently forced to a power.
        final uncertainDigit = reading.any(
          (c) => !RegExp(r'^[0-9]$').hasMatch(c),
        );
        if (uncertainDigit && !allowPartial) return null;
        final previous = boxes[i - 1];
        if (b.left - previous.right > .5 * height ||
            (previous.cy - center).abs() > .25 * height)
          return null;
        decoration = i;
        exponent = true;
        glyphs.add('^');
        final pos = glyphs.length;
        glyphs.add(uncertainDigit ? '□' : reading.first);
        if (uncertainDigit) {
          alternatives[pos] = reading;
        } else if (reading.length > 1) {
          alternatives[pos] = reading.skip(1).toList();
        }
      } else {
        final normal = RegExp(r'^[0-9A-Za-z]$').hasMatch(reading.first);
        if ((b.cy - center).abs() > .32 * height ||
            (normal && (b.height < .72 * height || b.height > 1.5 * height)))
          return null;
        final pos = glyphs.length;
        glyphs.add(reading.first);
        if (reading.length > 1) alternatives[pos] = reading.skip(1).toList();
      }
    }
    if (decoration < 0) return null;
    if (exponent &&
        decoration + 2 < glyphs.length &&
        RegExp(r'^[0-9A-Za-z]$').hasMatch(glyphs[decoration + 2]))
      return null;
    if (!exponent) {
      final a = decoration - 1, b = decoration + 1;
      final digit = RegExp(r'^[0-9]$');
      if (!digit.hasMatch(glyphs[a]) || !digit.hasMatch(glyphs[b])) return null;
      final ambiguous = [a, b]
          .where((i) => (alternatives[i] ?? []).any((v) => !digit.hasMatch(v)))
          .toList();
      if (ambiguous.isNotEmpty) {
        if (!allowPartial || ambiguous.length != 1) return null;
        final i = ambiguous.single;
        alternatives[i] = [glyphs[i], ...alternatives[i]!];
        glyphs[i] = '□';
      }
      if (boxes[decoration].left - boxes[a].right > .45 * height ||
          boxes[b].left - boxes[decoration].right > .45 * height)
        return null;
    }
    final text = glyphs.join();
    if (!RegExp(r'^[0-9A-Za-z+\-/.^=□]+$').hasMatch(text) ||
        RegExp(r'[+\-/.^=]{2}').hasMatch(text) ||
        alternatives.values.fold<int>(0, (n, v) => n + v.length) > 4)
      return null;
    if (text.contains('□')) {
      return RecognitionResult.fromCandidates([
        text,
      ], symbolAlternatives: alternatives);
    }
    final candidates = [text];
    for (final entry in alternatives.entries) {
      for (final alternate in entry.value) {
        final variant = List<String>.of(glyphs)..[entry.key] = alternate;
        candidates.add(variant.join());
      }
    }
    return RecognitionResult.fromCandidates(
      candidates,
      symbolAlternatives: alternatives,
    );
  }

  /// Exact-case predictions remain exact when evidence is strong. Groups
  /// allow uncertain case/digit lookalikes to be shown as explicit candidate
  /// alternatives, rather than incorrectly forcing one reading or evaluating it.
  static List<String>? _interpret(
    List<double> scores, {
    required bool expanded,
  }) {
    // Basic maths is an explicit user-selected restricted vocabulary, not
    // an automatic fallback after a broad recognition fails.
    const oldLabels = {
      '0',
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      'dot',
      'minus',
      'plus',
      'slash',
      'w',
      'x',
      'y',
      'z',
    };
    if (!expanded) {
      scores = [
        for (var i = 0; i < scores.length; i++)
          if (oldLabels.contains(mathSymbolLabels[i]))
            scores[i]
          else
            double.negativeInfinity,
      ];
    }
    final order = List<int>.generate(scores.length, (i) => i)
      ..sort((a, b) => scores[b].compareTo(scores[a]));
    final top = order.first, label = mathSymbolLabels[top];
    if (label == 'dot') return null;
    final relativeWeights = scores
        .map((score) => math.exp(score - scores[top]))
        .toList();
    final sum = relativeWeights.fold<double>(0, (a, b) => a + b);
    final probabilities = relativeWeights.map((w) => w / sum).toList();
    final isLetter = RegExp(r'^[A-Za-z]$').hasMatch(label);
    final group = <String>{label};
    if (isLetter) {
      group.add(label.toUpperCase());
      group.add(label.toLowerCase());
    }
    // Common visual lookalikes. They are not normalized into one symbol;
    // each candidate remains the original model's own spelling.
    for (final confusable in [
      {'O', 'o', '0'},
      {'I', 'i', 'L', 'l', '1'},
      {'S', 's', '5'},
      {'Z', 'z', '2'},
      {'B', 'b', '8'},
      {'plus', 't', 'T'},
    ]) {
      if (confusable.contains(label)) group.addAll(confusable);
    }
    final sameGroup = order
        .where((i) => group.contains(mathSymbolLabels[i]))
        .toList();
    final plausible = sameGroup.where((i) => probabilities[i] >= .08).toList();
    final groupWeight = sameGroup.fold<double>(
      0,
      (sum, i) => sum + probabilities[i],
    );
    final outside = order
        .where((i) => !group.contains(mathSymbolLabels[i]))
        .firstOrNull;
    final outsideWeight = outside == null ? 0.0 : probabilities[outside];
    final margin = scores[top] - scores[order[1]];
    final strong =
        margin >= _minimumMargin && probabilities[top] >= _minimumScore;
    if (!strong &&
        (plausible.length < 2 ||
            groupWeight < _minimumScore ||
            (outsideWeight > 0 &&
                math.log(groupWeight / outsideWeight) < _minimumMargin))) {
      return null;
    }
    final options = plausible.map((i) => mathSymbolLabels[i]).toList();
    if (options.isEmpty) return null;
    // When x/X, y/Y or z/Z are the only plausible alternatives, the compact
    // maths composer keeps conventional lowercase first and shows uppercase
    // as an explicit option. Strong readings otherwise preserve exact case.
    if (!strong &&
        const {'x', 'y', 'z'}.contains(label.toLowerCase()) &&
        options.every((value) => value.toLowerCase() == label.toLowerCase())) {
      options.remove(label.toLowerCase());
      options.insert(0, label.toLowerCase());
    }
    String display(String value) => switch (value) {
      'minus' => '-',
      'plus' => '+',
      'slash' => '/',
      _ => value,
    };
    return options.map(display).toList();
  }

  /// Estimate a single writing-line slope from separated glyph-sized boxes.
  /// No timestamps, labels, expected equation or parser output are used.
  /// The correction is a vertical shear and preserves x ordering and ink.
  static List<List<InkSample>>? _deskewLine(List<List<InkSample>> input) {
    final groups = _group(input);
    if (groups.length < 4 || groups.length > maxGlyphs) return null;
    final boxes = groups.map(_Box.fromStrokes).toList();
    final heights = boxes.map((b) => b.height).where((h) => h > 1e-8).toList()
      ..sort();
    if (heights.length < 3) return null;
    final h = heights[heights.length ~/ 2];
    // Ignore horizontal operators in estimating the line. A small
    // superscript or detached mark cannot drive a baseline fit.
    final anchors = boxes
        .where(
          (b) =>
              b.height >= h * .65 && b.height <= h * 1.5 && b.width <= h * 1.6,
        )
        .toList();
    if (anchors.length < 3 || anchors.last.cx - anchors.first.cx < h * 2.5)
      return null;
    final slopes = <double>[];
    for (var i = 0; i < anchors.length; i++) {
      for (var j = i + 1; j < anchors.length; j++) {
        final dx = anchors[j].cx - anchors[i].cx;
        if (dx >= h) slopes.add((anchors[j].cy - anchors[i].cy) / dx);
      }
    }
    if (slopes.length < 3) return null;
    slopes.sort();
    final slope = slopes[slopes.length ~/ 2];
    // Max ~14 degrees. Do not turn a two-dimensional expression into one line.
    if (slope.abs() < .04 || slope.abs() > .25) return null;
    final origin = anchors.first.cx;
    final intercepts =
        anchors.map((b) => b.cy - slope * (b.cx - origin)).toList()..sort();
    final center = intercepts[intercepts.length ~/ 2];
    if (anchors.any(
      (b) => (b.cy - slope * (b.cx - origin) - center).abs() > h * .24,
    ))
      return null;
    return [
      for (final stroke in input)
        [
          for (final p in stroke)
            InkSample(p.x, p.y - slope * (p.x - origin), p.timestamp),
        ],
    ];
  }

  // Merge overlapping x projections, including disjoint horizontal equals
  // lines. No timestamp-based assumption, so users can add a missing stroke.
  static List<List<List<InkSample>>> _group(List<List<InkSample>> input) {
    final sorted =
        input.map((s) => (stroke: s, box: _Box.fromStrokes([s]))).toList()
          ..sort((a, b) => a.box.left.compareTo(b.box.left));
    final result = <List<List<InkSample>>>[];
    var right = double.negativeInfinity;
    final whole = _Box.fromStrokes(input);
    final epsilon = math.max(whole.height, whole.width) * .002;
    for (final item in sorted) {
      if (result.isEmpty || item.box.left > right + epsilon) {
        result.add([item.stroke]);
        right = item.box.right;
      } else {
        result.last.add(item.stroke);
        right = math.max(right, item.box.right);
      }
    }
    return result;
  }

  static bool _equals(List<List<InkSample>> group) {
    if (group.length != 2 || group.any((s) => s.length < 2)) return false;
    final a = _Box.fromStrokes([group[0]]);
    final b = _Box.fromStrokes([group[1]]);
    final width = math.max(a.width, b.width);
    final overlap = math.min(a.right, b.right) - math.max(a.left, b.left);
    final gap = (a.cy - b.cy).abs();
    if (width <= 1e-8 ||
        math.min(a.width, b.width) < width * .7 ||
        overlap < width * .65 ||
        a.height > width * .13 ||
        b.height > width * .13 ||
        gap < width * .12 ||
        gap > width * .6)
      return false;
    // A U-turn or scribble confined in a narrow band isn't an equals bar.
    for (final stroke in group) {
      var length = 0.0;
      for (var i = 1; i < stroke.length; i++) {
        length += (stroke[i].x - stroke[i - 1].x).abs();
      }
      if (length > width * 1.4) return false;
    }
    return true;
  }

  static bool _isBaseline(List<_Box> boxes, List<String> labels) {
    if (boxes.length <= 1) return true;
    final body = <_Box>[
      for (var i = 0; i < boxes.length; i++)
        if (RegExp(r'^[0-9A-Za-z]$').hasMatch(labels[i])) boxes[i],
    ];
    if (body.isEmpty) return false;
    final heights = body.map((b) => b.height).toList()..sort();
    final centers = body.map((b) => b.cy).toList()..sort();
    final h = heights[heights.length ~/ 2];
    final center = centers[centers.length ~/ 2];
    if (h <= 1e-8) return false;
    for (var i = 0; i < boxes.length; i++) {
      final b = boxes[i];
      final normal = RegExp(r'^[0-9A-Za-z]$').hasMatch(labels[i]);
      // Explicitly reject displaced and tiny glyphs instead of turning a
      // superscript into ordinary multiplication/concatenation.
      if ((b.cy - center).abs() > h * .32 ||
          (normal && (b.height < h * .52 || b.height > h * 1.9)) ||
          (labels[i] == '/' && b.height < h * .55))
        return false;
    }
    return true;
  }

  /// Render the selected glyph to a small anti-aliased image. This is a
  /// bounded CPU rasterization of existing strokes, without any native
  /// image codec, network, or dependency.
  static List<double> _raster(List<List<InkSample>> group, _Box box) {
    const n = mathSymbolInputSize;
    const supersample = 4;
    const size = n * supersample;
    const radius = 2.4; // 0.6 model pixels
    final raster = Uint8List(size * size);
    final scale = 12.7 * supersample / math.max(box.width, box.height);
    double px(InkSample p) => (p.x - box.cx) * scale + size / 2;
    double py(InkSample p) => (p.y - box.cy) * scale + size / 2;

    void draw(double ax, double ay, double bx, double by) {
      final x0 = math.max(0, (math.min(ax, bx) - radius).floor());
      final x1 = math.min(size - 1, (math.max(ax, bx) + radius).ceil());
      final y0 = math.max(0, (math.min(ay, by) - radius).floor());
      final y1 = math.min(size - 1, (math.max(ay, by) + radius).ceil());
      final vx = bx - ax, vy = by - ay;
      final d = vx * vx + vy * vy;
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          final dx = x + .5 - ax, dy = y + .5 - ay;
          final t = d == 0 ? 0.0 : ((dx * vx + dy * vy) / d).clamp(0.0, 1.0);
          final ex = dx - vx * t, ey = dy - vy * t;
          if (ex * ex + ey * ey <= radius * radius) raster[y * size + x] = 1;
        }
      }
    }

    for (final stroke in group) {
      if (stroke.length == 1)
        draw(
          px(stroke.first),
          py(stroke.first),
          px(stroke.first),
          py(stroke.first),
        );
      for (var i = 1; i < stroke.length; i++) {
        draw(
          px(stroke[i - 1]),
          py(stroke[i - 1]),
          px(stroke[i]),
          py(stroke[i]),
        );
      }
    }
    return List<double>.generate(n * n, (i) {
      final x = (i % n) * supersample, y = (i ~/ n) * supersample;
      var sum = 0;
      for (var dy = 0; dy < supersample; dy++) {
        for (var dx = 0; dx < supersample; dx++) {
          sum += raster[(y + dy) * size + x + dx];
        }
      }
      return sum / (supersample * supersample);
    }, growable: false);
  }

  static List<double> _predict(List<double> input, {required bool expanded}) {
    final newer = _logits(
      input,
      hiddenSize: v3.mathSymbolHiddenSize,
      w1: _newW1,
      w2: _newW2,
      b1: v3.mathSymbolLayer1Bias,
      b2: v3.mathSymbolLayer2Bias,
      s1: v3.mathSymbolLayer1Scale,
      s2: v3.mathSymbolLayer2Scale,
    );
    if (!expanded) return newer;
    final older = _logits(
      input,
      hiddenSize: mathSymbolHiddenSize,
      w1: _w1,
      w2: _w2,
      b1: mathSymbolLayer1Bias,
      b2: mathSymbolLayer2Bias,
      s1: mathSymbolLayer1Scale,
      s2: mathSymbolLayer2Scale,
    );
    return List.generate(older.length, (i) => (older[i] + newer[i]) / 2);
  }

  static List<double> _logits(
    List<double> input, {
    required int hiddenSize,
    required Int8List w1,
    required Int8List w2,
    required List<double> b1,
    required List<double> b2,
    required double s1,
    required double s2,
  }) {
    final hidden = List<double>.of(b1);
    for (var i = 0; i < input.length; i++) {
      final offset = i * hiddenSize;
      if (input[i] == 0) continue;
      for (var j = 0; j < hidden.length; j++) {
        hidden[j] += input[i] * w1[offset + j] * s1;
      }
    }
    final out = List<double>.of(b2);
    for (var i = 0; i < hidden.length; i++) {
      if (hidden[i] <= 0) continue;
      for (var j = 0; j < out.length; j++) {
        out[j] += hidden[i] * w2[i * out.length + j] * s2;
      }
    }
    return out;
  }
}

class _Box {
  const _Box(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;
  double get width => right - left;
  double get height => bottom - top;
  double get cx => (left + right) / 2;
  double get cy => (top + bottom) / 2;

  factory _Box.fromStrokes(List<List<InkSample>> strokes) {
    var left = double.infinity,
        top = double.infinity,
        right = double.negativeInfinity,
        bottom = double.negativeInfinity;
    for (final p in strokes.expand((s) => s)) {
      left = math.min(left, p.x);
      top = math.min(top, p.y);
      right = math.max(right, p.x);
      bottom = math.max(bottom, p.y);
    }
    return _Box(left, top, right, bottom);
  }
}
