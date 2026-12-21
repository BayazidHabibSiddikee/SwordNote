import 'dart:convert';
import 'dart:math';

class CanvasPoint {
  final double x;
  final double y;
  final int timestamp;

  const CanvasPoint({required this.x, required this.y, required this.timestamp});

  Map<String, Object> toJson() => {'x': x, 'y': y, 'timestamp': timestamp};

  factory CanvasPoint.fromJson(Map<String, dynamic> json) => CanvasPoint(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        timestamp: json['timestamp'] as int,
      );
}

class CanvasStroke {
  final List<CanvasPoint> points;
  final int colorValue;
  final double width;

  const CanvasStroke({
    required this.points,
    required this.colorValue,
    required this.width,
  });

  Map<String, Object> toJson() => {
        'points': points.map((point) => point.toJson()).toList(growable: false),
        'colorValue': colorValue,
        'width': width,
      };

  factory CanvasStroke.fromJson(Map<String, dynamic> json) => CanvasStroke(
        points: (json['points'] as List<dynamic>)
            .map((point) => CanvasPoint.fromJson(point as Map<String, dynamic>))
            .toList(growable: false),
        colorValue: json['colorValue'] as int,
        width: (json['width'] as num).toDouble(),
      );
}

class CanvasNote {
  final String id;
  final String title;
  final List<CanvasStroke> strokes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CanvasNote({
    required this.id,
    required this.title,
    required this.strokes,
    required this.createdAt,
    required this.updatedAt,
  });

  static String createId() {
    final randomSuffix = Random.secure().nextInt(1 << 32).toRadixString(16);
    return '${DateTime.now().microsecondsSinceEpoch}-$randomSuffix';
  }

  Map<String, Object?> toRow() => {
        'id': id,
        'title': title,
        'strokes_json': jsonEncode(strokes.map((stroke) => stroke.toJson()).toList()),
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory CanvasNote.fromRow(Map<String, Object?> row) {
    final decodedStrokes = row['strokes_json'];
    final List<dynamic> strokesJson = decodedStrokes is String
        ? (jsonDecode(decodedStrokes) as List<dynamic>)
        : decodedStrokes as List<dynamic>;
    return CanvasNote(
      id: row['id'] as String,
      title: row['title'] as String,
      strokes: strokesJson
          .map((stroke) => CanvasStroke.fromJson(stroke as Map<String, dynamic>))
          .toList(growable: false),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }
}
