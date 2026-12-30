import 'dart:convert';
import 'dart:math';

import 'study_content.dart';

enum BrushType { pen, pencil, marker, watercolor, airbrush, eraser }

class CanvasPoint {
  final double x;
  final double y;
  final int timestamp;

  const CanvasPoint({
    required this.x,
    required this.y,
    required this.timestamp,
  });

  Map<String, Object> toJson() => {'x': x, 'y': y, 'timestamp': timestamp};

  factory CanvasPoint.fromJson(Map<String, dynamic> json) => CanvasPoint(
    x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    timestamp: json['timestamp'] as int,
  );
}

class CanvasStroke {
  final List<CanvasPoint> points;
  final List<double> pressures;
  final int colorValue;
  final double width;
  final BrushType brushType;
  final double opacity;

  const CanvasStroke({
    required this.points,
    this.pressures = const [],
    required this.colorValue,
    required this.width,
    this.brushType = BrushType.pen,
    this.opacity = 1,
  });

  Map<String, Object> toJson() => {
    'points': points.map((point) => point.toJson()).toList(growable: false),
    if (pressures.isNotEmpty) 'pressures': pressures,
    'colorValue': colorValue,
    'width': width,
    'brushType': brushType.name,
    'opacity': opacity,
  };

  factory CanvasStroke.fromJson(Map<String, dynamic> json) => CanvasStroke(
    points: (json['points'] as List<dynamic>)
        .map((point) => CanvasPoint.fromJson(point as Map<String, dynamic>))
        .toList(growable: false),
    pressures:
        (json['pressures'] as List<dynamic>?)
            ?.map((pressure) => (pressure as num).toDouble())
            .toList(growable: false) ??
        const [],
    colorValue: json['colorValue'] as int,
    width: (json['width'] as num).toDouble(),
    brushType: BrushType.values.firstWhere(
      (brush) => brush.name == json['brushType'],
      orElse: () => BrushType.pen,
    ),
    opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
  );
}

class CanvasDiagram {
  final String title;
  final String assetPath;
  final String? imageBase64;
  final double x;
  final double y;
  final double width;
  final double height;

  const CanvasDiagram({
    required this.title,
    required this.assetPath,
    this.imageBase64,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  Map<String, Object> toJson() => {
    'title': title,
    'assetPath': assetPath,
    if (imageBase64 != null) 'imageBase64': imageBase64!,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };

  factory CanvasDiagram.fromJson(Map<String, dynamic> json) => CanvasDiagram(
    title: json['title'] as String,
    assetPath: json['assetPath'] as String,
    imageBase64: json['imageBase64'] as String?,
    x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    width: (json['width'] as num).toDouble(),
    height: (json['height'] as num).toDouble(),
  );
}

class CanvasFlashcard {
  final String front;
  final String back;

  const CanvasFlashcard({required this.front, required this.back});

  Map<String, String> toJson() => {'front': front, 'back': back};

  factory CanvasFlashcard.fromJson(Map<String, dynamic> json) =>
      CanvasFlashcard(
        front: json['front'] as String,
        back: json['back'] as String,
      );
}

class CanvasNote {
  final String id;
  final String? ownerUserId;
  final String title;
  final List<CanvasStroke> strokes;
  final List<CanvasDiagram> diagrams;
  final List<CanvasFlashcard> flashcards;
  final String recognizedText;
  final String recognizedTextSource;
  // Listing projections are read-only; they intentionally omit full canvas data.
  final bool summaryOnly;
  // Local-only typed content. Intentionally excluded from cloud state and base row writes.
  final StudyContent studyContent;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CanvasNote({
    required this.id,
    this.ownerUserId,
    required this.title,
    required this.strokes,
    this.diagrams = const [],
    this.flashcards = const [],
    this.recognizedText = '',
    this.recognizedTextSource = '',
    this.summaryOnly = false,
    this.studyContent = const StudyContent.empty(),
    required this.createdAt,
    required this.updatedAt,
  });

  static String createId() {
    // A literal keeps the unsigned 32-bit bound intact in JavaScript builds;
    // shifting an int by 32 becomes zero in dart2js.
    final randomSuffix = Random.secure().nextInt(0x100000000).toRadixString(16);
    return '${DateTime.now().microsecondsSinceEpoch}-$randomSuffix';
  }

  Map<String, Object?> toRow() {
    if (summaryOnly)
      throw StateError('Open the full notebook before saving it.');
    return {
      'id': id,
      'owner_user_id': ownerUserId,
      'title': title,
      'strokes_json': jsonEncode(
        strokes.map((stroke) => stroke.toJson()).toList(),
      ),
      'elements_json': jsonEncode(
        diagrams.map((diagram) => diagram.toJson()).toList(),
      ),
      'flashcards_json': jsonEncode(
        flashcards.map((card) => card.toJson()).toList(),
      ),
      'recognized_text': recognizedText,
      'recognized_text_source': recognizedTextSource,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  Map<String, Object?> toCloudRow(String userId) {
    if (summaryOnly)
      throw StateError('Open the full notebook before syncing it.');
    return {
      'user_id': userId,
      'note_id': id,
      'title': title,
      'state_json': {
        'strokes': strokes.map((stroke) => stroke.toJson()).toList(),
        'diagrams': diagrams.map((diagram) => diagram.toJson()).toList(),
        'flashcards': flashcards.map((card) => card.toJson()).toList(),
        'recognizedText': recognizedText,
      },
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory CanvasNote.fromCloudRow(Map<String, dynamic> row) {
    final state = row['state_json'];
    if (state is! Map<String, dynamic>) {
      throw const FormatException('Cloud note has invalid canvas state.');
    }
    return CanvasNote.fromRow({
      'id': row['note_id'],
      'owner_user_id': row['user_id'],
      'title': row['title'],
      'strokes_json': state['strokes'] ?? const <dynamic>[],
      'elements_json': state['diagrams'] ?? const <dynamic>[],
      'flashcards_json': state['flashcards'] ?? const <dynamic>[],
      'recognized_text': state['recognizedText'] ?? '',
      'recognized_text_source': state['recognizedTextSource'] ?? '',
      'created_at': DateTime.parse(row['created_at'] as String)
          .millisecondsSinceEpoch,
      'updated_at': DateTime.parse(row['updated_at'] as String)
          .millisecondsSinceEpoch,
    });
  }

  factory CanvasNote.fromRow(
    Map<String, Object?> row, {
    bool summaryOnly = false,
  }) {
    final decodedStrokes = row['strokes_json'];
    final List<dynamic> strokesJson = decodedStrokes is String
        ? (jsonDecode(decodedStrokes) as List<dynamic>)
        : decodedStrokes as List<dynamic>;
    final decodedDiagrams = row['elements_json'];
    final List<dynamic> diagramsJson = decodedDiagrams == null
        ? const []
        : decodedDiagrams is String
        ? jsonDecode(decodedDiagrams) as List<dynamic>
        : decodedDiagrams as List<dynamic>;
    final decodedFlashcards = row['flashcards_json'];
    final List<dynamic> flashcardsJson = decodedFlashcards == null
        ? const []
        : decodedFlashcards is String
        ? jsonDecode(decodedFlashcards) as List<dynamic>
        : decodedFlashcards as List<dynamic>;
    return CanvasNote(
      id: row['id'] as String,
      summaryOnly: summaryOnly,
      ownerUserId: row['owner_user_id'] as String?,
      title: row['title'] as String,
      strokes: strokesJson
          .map(
            (stroke) => CanvasStroke.fromJson(stroke as Map<String, dynamic>),
          )
          .toList(growable: false),
      diagrams: diagramsJson
          .map(
            (diagram) =>
                CanvasDiagram.fromJson(diagram as Map<String, dynamic>),
          )
          .toList(growable: false),
      flashcards: flashcardsJson
          .map((card) => CanvasFlashcard.fromJson(card as Map<String, dynamic>))
          .toList(growable: false),
      recognizedText: row['recognized_text'] as String? ?? '',
      recognizedTextSource: row['recognized_text_source'] as String? ?? '',
      studyContent: StudyContent.decode(row['study_payload']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }
}
