import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/dc_circuit_study.dart';

void main() {
  test('series and parallel match independent hand calculations', () {
    final a = DcCircuitStudy.parse(DcCircuitStudy.example);
    expect(a.equivalentResistance, 9);
    expect(a.totalCurrent, closeTo(2 / 3, 1e-12));
    expect(a.first.voltage, closeTo(2, 1e-12));
    expect(a.second.voltage, closeTo(4, 1e-12));
    expect(a.totalPower, closeTo(4, 1e-12));
    final b = a.copyWith(topology: DcTopology.parallel);
    expect(b.equivalentResistance, 2);
    expect(b.totalCurrent, 3);
    expect(b.first.current, 2);
    expect(b.second.current, 1);
    expect(b.totalPower, 18);
    expect(a.plot.maxY, b.plot.maxY);
    expect(a.plot.segments.single.last.y, closeTo(12 / 9, 1e-12));
    expect(b.plot.segments.single.last.y, 6);
  });

  test('conservation of current, voltage and power over bounded sweep', () {
    for (final r1 in [1.0, 3.0, 1000.0, 1e6]) {
      for (final r2 in [1.0, 6.0, 500.0, 1e6]) {
        for (final v in [0.0, 0.1, 6.0, 12.0]) {
          for (final topology in DcTopology.values) {
            final s = DcCircuitStudy(
              voltage: v,
              r1: r1,
              r2: r2,
              topology: topology,
            );
            expect(s.first.power + s.second.power, closeTo(s.totalPower, 1e-9));
            if (s.isSeries) {
              expect(s.first.current, s.second.current);
              expect(s.first.voltage + s.second.voltage, closeTo(v, 1e-10));
            } else {
              expect(
                s.first.current + s.second.current,
                closeTo(s.totalCurrent, 1e-10),
              );
              expect(s.first.voltage, v);
              expect(s.second.voltage, v);
            }
          }
        }
      }
    }
  });

  test(
    'valid units are converted and ambiguous or out-of-model values rejected',
    () {
      final s = DcCircuitStudy.parse(
        'dc circuit: parallel, V=5 V, R1=1 kΩ, R2=.5 Mohm',
      );
      expect(s.r1, 1000);
      expect(s.r2, 500000);
      for (final source in [
        'Circuit: series, V=6 V, R1=0 ohm, R2=6 ohm',
        'Circuit: series, V=13 V, R1=3 ohm, R2=6 ohm',
        'Circuit: series, V=6 V, R1=3 mΩ, R2=6 ohm',
        'Circuit: series, V=6 A, R1=3 ohm, R2=6 ohm',
        'Circuit: bridge, V=6 V, R1=3 ohm, R2=6 ohm',
        'Circuit: series, V=6 V, R1=3 ohm, R2=6 ohm, R3=5 ohm',
      ]) {
        expect(
          () => DcCircuitStudy.parse(source),
          throwsFormatException,
          reason: source,
        );
      }
      expect(() => s.copyWith(r1: double.nan), throwsFormatException);
    },
  );
}
