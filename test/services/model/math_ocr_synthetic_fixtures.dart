import 'package:swordnote/services/model/models.dart';

List<InkSample> stroke(
  List<(double, double)> coords, {
  double x = 0,
  double y = 0,
  double scale = 1,
}) {
  return [
    for (var i = 0; i < coords.length; i++)
      InkSample(coords[i].$1 * scale + x, coords[i].$2 * scale + y, i * 12),
  ];
}

List<List<InkSample>> glyphX({double x = 0, double y = 0, double scale = 1}) =>
    [
      stroke([(0, 0), (5, 6), (9, 11)], x: x, y: y, scale: scale),
      stroke([(8, 0), (4, 6), (0, 11)], x: x, y: y, scale: scale),
    ];

List<List<InkSample>> equation() => [
  ...glyphX(),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 3),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 7),
  stroke([
    (0, 2),
    (2, 0),
    (5, 0),
    (8, 2),
    (8, 4),
    (6, 6),
    (4, 8),
    (0, 12),
    (9, 12),
  ], x: 30),
  stroke([(0, 0), (4, 0), (8, 0)], x: 43, y: 6),
  stroke([(0, 0), (0, 5), (0, 10)], x: 47, y: 1),
  stroke([
    (0, 1),
    (4, 0),
    (8, 2),
    (6, 5),
    (3, 6),
    (7, 7),
    (9, 9),
    (7, 12),
    (3, 13),
    (0, 12),
  ], x: 56),
];

List<List<InkSample>> physicsEquation() => [
  stroke([(0, 0), (0, 6), (0, 13)]),
  stroke([(0, 0), (5, 0), (9, 0)]),
  stroke([(0, 6), (4, 6), (7, 6)]),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 3),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 7),
  stroke(
    [
      (0, 0),
      (0, 9),
      (0, 0),
      (2, 0),
      (4, 2),
      (4, 9),
      (4, 2),
      (6, 0),
      (8, 1),
      (9, 3),
      (9, 9),
    ],
    x: 31,
    y: 2,
  ),
  stroke(
    [
      (8, 0),
      (6, 0),
      (3, 1),
      (1, 3),
      (1, 6),
      (3, 8),
      (6, 8),
      (8, 6),
      (8, 0),
      (8, 9),
      (7, 13),
      (4, 14),
      (1, 12),
    ],
    x: 45,
    y: 1,
  ),
];
