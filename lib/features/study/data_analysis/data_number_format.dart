/// Shortest round-trip binary64 representation. Distinct stored coordinates
/// remain distinct; computed results are still floating-point approximations.
String dataCoordinate(double value) =>
    value == 0 ? '0' : value.toString().replaceFirst(RegExp(r'\.0$'), '');
