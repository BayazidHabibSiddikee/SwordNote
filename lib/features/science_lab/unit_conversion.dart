import 'bangla_numerals.dart';

/// Explicit quantity groups. Equal-looking dimensions can still express
/// different quantities (e.g. an absolute temperature vs a temperature gap).
/// This registry does not parse arbitrary compound units or infer meaning.
enum UnitQuantity {
  length('Length', 'm'),
  area('Area', 'm²'),
  volume('Volume', 'm³'),
  mass('Mass', 'kg'),
  time('Time', 's'),
  amount('Amount of substance', 'mol'),
  speed('Speed', 'm/s'),
  pressure('Pressure', 'Pa'),
  force('Force', 'N'),
  energy('Energy', 'J'),
  power('Power', 'W'),
  density('Density', 'kg/m³'),
  concentration('Amount concentration', 'mol/m³'),
  frequency('Frequency', 'Hz'),
  current('Electric current', 'A'),
  voltage('Voltage', 'V'),
  resistance('Resistance', 'Ω'),
  absoluteTemperature('Absolute temperature', 'K'),
  temperatureDifference('Temperature difference', 'ΔK');

  const UnitQuantity(this.label, this.canonicalSymbol);
  final String label, canonicalSymbol;
  List<StudyUnit> get units =>
      StudyUnit.values.where((u) => u.quantity == this).toList(growable: false);
}

enum StudyUnit {
  millimetre(UnitQuantity.length, 'mm', .001),
  centimetre(UnitQuantity.length, 'cm', .01),
  metre(UnitQuantity.length, 'm', 1),
  kilometre(UnitQuantity.length, 'km', 1000),
  micrometre(UnitQuantity.length, 'µm', 1e-6),
  nanometre(UnitQuantity.length, 'nm', 1e-9),
  squareMillimetre(UnitQuantity.area, 'mm²', 1e-6),
  squareCentimetre(UnitQuantity.area, 'cm²', 1e-4),
  squareMetre(UnitQuantity.area, 'm²', 1),
  squareKilometre(UnitQuantity.area, 'km²', 1e6),
  millilitre(UnitQuantity.volume, 'mL', 1e-6),
  litre(UnitQuantity.volume, 'L', .001),
  cubicCentimetre(UnitQuantity.volume, 'cm³', 1e-6),
  cubicMetre(UnitQuantity.volume, 'm³', 1),
  microlitre(UnitQuantity.volume, 'µL', 1e-9),
  milligram(UnitQuantity.mass, 'mg', 1e-6),
  gram(UnitQuantity.mass, 'g', .001),
  kilogram(UnitQuantity.mass, 'kg', 1),
  tonne(UnitQuantity.mass, 't', 1000),
  millisecond(UnitQuantity.time, 'ms', .001),
  second(UnitQuantity.time, 's', 1),
  minute(UnitQuantity.time, 'min', 60),
  hour(UnitQuantity.time, 'h', 3600),
  millimole(UnitQuantity.amount, 'mmol', .001),
  mole(UnitQuantity.amount, 'mol', 1),
  metrePerSecond(UnitQuantity.speed, 'm/s', 1),
  kilometrePerHour(UnitQuantity.speed, 'km/h', 1000 / 3600),
  centimetrePerSecond(UnitQuantity.speed, 'cm/s', .01),
  pascal(UnitQuantity.pressure, 'Pa', 1),
  kilopascal(UnitQuantity.pressure, 'kPa', 1000),
  megapascal(UnitQuantity.pressure, 'MPa', 1e6),
  bar(UnitQuantity.pressure, 'bar', 1e5),
  atmosphere(UnitQuantity.pressure, 'atm', 101325),
  newton(UnitQuantity.force, 'N', 1),
  kilonewton(UnitQuantity.force, 'kN', 1000),
  joule(UnitQuantity.energy, 'J', 1),
  kilojoule(UnitQuantity.energy, 'kJ', 1000),
  wattHour(UnitQuantity.energy, 'Wh', 3600),
  kilowattHour(UnitQuantity.energy, 'kWh', 3600000),
  watt(UnitQuantity.power, 'W', 1),
  kilowatt(UnitQuantity.power, 'kW', 1000),
  kilogramPerCubicMetre(UnitQuantity.density, 'kg/m³', 1),
  gramPerCubicCentimetre(UnitQuantity.density, 'g/cm³', 1000),
  molePerLitre(UnitQuantity.concentration, 'mol/L', 1000),
  millimolePerLitre(UnitQuantity.concentration, 'mmol/L', 1),
  molePerCubicMetre(UnitQuantity.concentration, 'mol/m³', 1),
  hertz(UnitQuantity.frequency, 'Hz', 1),
  kilohertz(UnitQuantity.frequency, 'kHz', 1000),
  megahertz(UnitQuantity.frequency, 'MHz', 1e6),
  ampere(UnitQuantity.current, 'A', 1),
  milliampere(UnitQuantity.current, 'mA', .001),
  microampere(UnitQuantity.current, 'µA', 1e-6),
  volt(UnitQuantity.voltage, 'V', 1),
  millivolt(UnitQuantity.voltage, 'mV', .001),
  kilovolt(UnitQuantity.voltage, 'kV', 1000),
  ohm(UnitQuantity.resistance, 'Ω', 1),
  kiloohm(UnitQuantity.resistance, 'kΩ', 1000),
  megaohm(UnitQuantity.resistance, 'MΩ', 1e6),
  kelvin(UnitQuantity.absoluteTemperature, 'K', 1),
  celsius(UnitQuantity.absoluteTemperature, '°C', 1, 273.15),
  fahrenheit(UnitQuantity.absoluteTemperature, '°F', 5 / 9, 459.67),
  deltaKelvin(UnitQuantity.temperatureDifference, 'ΔK', 1),
  deltaCelsius(UnitQuantity.temperatureDifference, 'Δ°C', 1),
  deltaFahrenheit(UnitQuantity.temperatureDifference, 'Δ°F', 5 / 9);

  const StudyUnit(this.quantity, this.symbol, this.scale, [this.shift = 0]);
  final UnitQuantity quantity;
  final String symbol;
  final double scale, shift;
  double toCanonical(double value) => (value + shift) * scale;
  double fromCanonical(double value) => value / scale - shift;
  static StudyUnit? fromSymbol(String raw) {
    final s = raw
        .trim()
        .replaceAll('μ', 'µ')
        .replaceAll('^2', '²')
        .replaceAll('^3', '³');
    const aliases = {
      'um': 'µm',
      'uL': 'µL',
      'uA': 'µA',
      'degC': '°C',
      'degF': '°F',
      'deltaK': 'ΔK',
      'deltaC': 'Δ°C',
      'deltaF': 'Δ°F',
      'ohm': 'Ω',
      'kohm': 'kΩ',
      'Mohm': 'MΩ',
    };
    final key = aliases[s] ?? s;
    return values.where((u) => u.symbol == key).firstOrNull;
  }
}

class UnitConversion {
  UnitConversion({required this.value, required this.from, required this.to}) {
    if (from.quantity != to.quantity)
      throw const FormatException(
        'Choose units from the same quantity group. Absolute temperatures and temperature differences are separate.',
      );
    if (!valid(value))
      throw const FormatException(
        'Enter zero or a finite magnitude from 10⁻⁶⁰ to 10⁶⁰.',
      );
    if (from.quantity == UnitQuantity.absoluteTemperature && canonical < 0)
      throw const FormatException('Absolute temperature cannot be below 0 K.');
    if (!canonical.isFinite || !result.isFinite)
      throw const FormatException(
        'Conversion is outside the supported numeric range.',
      );
  }
  final double value;
  final StudyUnit from, to;
  UnitQuantity get quantity => from.quantity;
  double get canonical => from.toCanonical(value);
  // Use the direct affine relation for Celsius/Fahrenheit to avoid a tiny
  // spurious nonzero at 32°F (subtracting two rounded Kelvin values).
  double get result {
    if (from == to) return value;
    if (from == StudyUnit.fahrenheit && to == StudyUnit.celsius)
      return (value - 32) * 5 / 9;
    if (from == StudyUnit.celsius && to == StudyUnit.fahrenheit)
      return value * 9 / 5 + 32;
    return to.fromCanonical(canonical);
  }

  String get targetExpression {
    if (from == to) return '$value (unchanged unit)';
    if (from == StudyUnit.fahrenheit && to == StudyUnit.celsius)
      return '($value − 32) × 5 ÷ 9';
    if (from == StudyUnit.celsius && to == StudyUnit.fahrenheit)
      return '$value × 9 ÷ 5 + 32';
    return '$canonical ÷ ${to.scale} − ${to.shift}';
  }

  static const example = 'Convert: 72 km/h to m/s';
  static const temperatureExample = 'Convert: 20 °C to K';
  static const differenceExample = 'Convert: 18 Δ°F to Δ°C';
  static const _number = r'[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?';
  static bool valid(double v) =>
      v.isFinite && (v == 0 || (v.abs() >= 1e-60 && v.abs() <= 1e60));
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*convert\s*:', caseSensitive: false).hasMatch(text);
  static double parseNumber(String raw) {
    final text = normalizeBanglaNumerals(raw).trim().replaceAll('−', '-');
    if (text.length > 64 || !RegExp('^' + _number + r'$').hasMatch(text))
      throw const FormatException(
        'Enter one decimal number; scientific notation is supported.',
      );
    final number = double.parse(text);
    if (!valid(number) ||
        (number == 0 &&
            RegExp(r'[1-9]').hasMatch(text.split(RegExp('[eE]')).first)))
      throw const FormatException(
        'Enter zero or a finite magnitude from 10⁻⁶⁰ to 10⁶⁰.',
      );
    return number;
  }

  factory UnitConversion.parse(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one conversion under 512 characters.',
      );
    final m = RegExp(
      r'^\s*[Cc][Oo][Nn][Vv][Ee][Rr][Tt]\s*:\s*(' +
          _number.replaceAll(r'\d', '[0-9০-৯]') +
          r')\s+([^\s]+)\s+to\s+([^\s]+)\s*$',
    ).firstMatch(text.replaceAll('−', '-'));
    if (m == null) throw const FormatException('Use: Convert: 72 km/h to m/s.');
    final from = StudyUnit.fromSymbol(m[2]!), to = StudyUnit.fromSymbol(m[3]!);
    if (from == null || to == null)
      throw const FormatException(
        'Unsupported unit symbol. Case matters; choose a supported unit.',
      );
    return UnitConversion(value: parseNumber(m[1]!), from: from, to: to);
  }
  UnitConversion swapped() => UnitConversion(value: result, from: to, to: from);
  bool get canSwap {
    try {
      swapped();
      return true;
    } on FormatException {
      return false;
    }
  }
}
