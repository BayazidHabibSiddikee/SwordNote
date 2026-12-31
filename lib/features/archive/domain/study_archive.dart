import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../canvas/models/canvas_note.dart';
import '../../canvas/models/study_content.dart';
import '../../projects/domain/study_projects.dart';
import '../../science_lab/formula_snapshot.dart';
import '../../science_lab/vector_snapshot.dart';
import '../../science_lab/chemistry_snapshot.dart';
import '../../science_lab/experiment_snapshot.dart';
import '../../sources/domain/saved_pdf.dart';
import '../../sources/domain/study_source.dart';
import '../../study/domain/revision_planner.dart';

typedef ArchiveRow = Map<String, Object?>;

/// A non-executable, versioned snapshot. No account identifiers, filesystem
/// paths, credentials or database metadata are part of the archive schema.
class StudyArchive {
  StudyArchive._(this._encoded, this.counts, this.byteLength);

  static const format = 'swordnote-study-archive';
  static const version = 4;
  static const maxBytes = 80 * 1024 * 1024;
  static const maxRows = 20000;
  static const maxNotes = 500;
  static const columnsV2 = <String, List<String>>{
    'canvas_notes': [
      'id',
      'title',
      'strokes_json',
      'elements_json',
      'flashcards_json',
      'recognized_text',
      'created_at',
      'updated_at',
    ],
    'note_formula_pins': ['id', 'note_id', 'payload', 'created_at'],
    'note_study_content': ['note_id', 'payload'],
    'note_card_reviews': ['note_id', 'card_key', 'payload'],
    'note_reading_sources': [
      'id',
      'note_id',
      'title',
      'origin',
      'body',
      'digest',
      'created_at',
    ],
    'note_source_annotations': [
      'id',
      'source_id',
      'digest',
      'start_line',
      'end_line',
      'quote',
      'comment',
      'created_at',
    ],
    'study_projects': ['id', 'title'],
    'study_project_notes': ['project_id', 'note_id'],
    'study_note_links': ['id', 'source_id', 'target_id', 'relation'],
    'note_pdf_documents': [
      'id',
      'note_id',
      'filename',
      'digest',
      'byte_length',
      'page_count',
      'last_page',
      'bytes_base64',
      'updated_at',
    ],
  };
  static final Map<String, List<String>> columns = Map.unmodifiable({
    for (final entry in columnsV2.entries)
      if (entry.key != 'canvas_notes' && entry.key != 'note_pdf_documents')
        entry.key: entry.value,
    'canvas_notes': [
      'id',
      'title',
      'strokes_json',
      'elements_json',
      'flashcards_json',
      'recognized_text',
      'recognized_text_source',
      'created_at',
      'updated_at',
    ],
    'note_pdf_documents': [
      ...columnsV2['note_pdf_documents']!,
      'page_marks_json',
    ],
  });
  static final Map<String, List<String>> columnsV3 = Map.unmodifiable({
    for (final entry in columns.entries)
      if (entry.key != 'note_pdf_documents') entry.key: entry.value,
    'note_pdf_documents': columnsV2['note_pdf_documents']!,
  });
  static const legacyV1Tables = <String>[
    'canvas_notes',
    'note_formula_pins',
    'note_study_content',
    'note_card_reviews',
    'note_reading_sources',
    'note_source_annotations',
    'study_projects',
    'study_project_notes',
    'study_note_links',
  ];

  final String _encoded;
  final Map<String, int> counts;
  final int byteLength;
  Uint8List get bytes => Uint8List.fromList(utf8.encode(_encoded));

  static Never _invalid([String reason = 'Invalid or unsupported archive.']) =>
      throw FormatException(reason);

  static String _string(Object? v, int max, {bool nonempty = false}) {
    if (v is! String || v.length > max || (nonempty && v.trim().isEmpty)) {
      _invalid();
    }
    return v;
  }

  static String _id(Object? v) {
    final id = _string(v, 128, nonempty: true);
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) _invalid();
    return id;
  }

  static int _integer(Object? v, int min, int max) {
    if (v is! int || v < min || v > max) _invalid();
    return v;
  }

  static void _time(Object? v) => _integer(v, 0, 253402300799999);

  static void _number(Object? v, double min, double max) {
    if (v is! num || !v.isFinite || v < min || v > max) _invalid();
  }

  static Map<String, dynamic> _object(
    Object? v,
    List<String> keys, [
    List<String> optional = const [],
  ]) {
    if (v is! Map<String, dynamic> ||
        keys.any((k) => !v.containsKey(k)) ||
        v.keys.any((k) => !keys.contains(k) && !optional.contains(k))) {
      _invalid();
    }
    return v;
  }

  static List<dynamic> _list(Object? v, int limit) {
    if (v is! List || v.length > limit) _invalid();
    return v;
  }

  /// Table names and columns are fixed, not supplied to SQL by the document.
  /// Export drops nonportable database fields before validation.
  static StudyArchive capture(Map<String, List<ArchiveRow>> rows) {
    if (rows.keys.any((k) => !columns.containsKey(k))) _invalid();
    final data = <String, List<ArchiveRow>>{};
    var count = 0, cellBytes = 0;
    for (final table in columns.keys) {
      final source = rows[table] ?? const <ArchiveRow>[];
      count += source.length;
      if (count > maxRows ||
          (table == 'canvas_notes' && source.length > maxNotes)) {
        _invalid('Too many study records.');
      }
      data[table] = [];
      for (final row in source) {
        final projected = <String, Object?>{};
        for (final column in columns[table]!) {
          final value = row[column];
          if (value is String) {
            if (value.length > maxBytes) _invalid('Archive exceeds 80 MiB.');
            cellBytes += utf8.encode(value).length;
          } else if (value is int) {
            cellBytes += 24;
          } else {
            _invalid('Missing or invalid study record field.');
          }
          if (cellBytes > maxBytes) _invalid('Archive exceeds 80 MiB.');
          projected[column] = value;
        }
        data[table]!.add(projected);
      }
    }
    // Embedded images use content-addressed local keys rather than URLs or
    // paths; the bytes, title and geometry are retained exactly.
    for (final row in data['canvas_notes']!) {
      final elements = _list(
        jsonDecode(_string(row['elements_json'], maxBytes)),
        500,
      );
      for (final element in elements) {
        if (element is Map && element['imageBase64'] is String) {
          final encoded = _string(element['imageBase64'], 4 * 1024 * 1024);
          final image = base64Decode(encoded);
          element['assetPath'] = 'archive-image:${sha256.convert(image)}';
        }
      }
      row['elements_json'] = jsonEncode(elements);
    }
    return parse(
      utf8.encode(
        jsonEncode({'format': format, 'version': version, 'tables': data}),
      ),
    );
  }

  static StudyArchive parse(List<int> bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      _invalid('Archive is empty or exceeds 80 MiB.');
    }
    try {
      final encoded = utf8.decode(bytes, allowMalformed: false);
      final root = _object(jsonDecode(encoded), [
        'format',
        'version',
        'tables',
      ]);
      final archiveVersion = root['version'];
      if (root['format'] != format ||
          (archiveVersion != 1 &&
              archiveVersion != 2 && archiveVersion != 3 &&
              archiveVersion != version) ||
          archiveVersion is! int) {
        _invalid('Unsupported study archive version.');
      }
      final tableNames = archiveVersion == 1
          ? legacyV1Tables
          : archiveVersion == 2
          ? columnsV2.keys.toList()
          : archiveVersion == 3
          ? columnsV3.keys.toList()
          : columns.keys.toList();
      final archiveColumns = archiveVersion < 3
          ? columnsV2
          : archiveVersion == 3 ? columnsV3 : columns;
      final raw = _object(root['tables'], tableNames);
      final rows = <String, List<ArchiveRow>>{};
      var total = 0;
      for (final table in columns.keys) {
        final list = archiveVersion < 3 && !raw.containsKey(table)
            ? const <dynamic>[]
            : _list(raw[table], table == 'canvas_notes' ? maxNotes : maxRows);
        total += list.length;
        if (total > maxRows) _invalid('Too many study records.');
        rows[table] = [
          for (final row in list)
            _normalizeArchiveRow(
              table,
              _object(row, archiveColumns[table]!),
              archiveVersion,
            ),
        ];
      }
      _validate(rows);
      final canonical = archiveVersion < version
          ? jsonEncode({'format': format, 'version': version, 'tables': rows})
          : encoded;
      return StudyArchive._(
        canonical,
        Map.unmodifiable({
          for (final entry in rows.entries) entry.key: entry.value.length,
        }),
        bytes.length,
      );
    } on FormatException {
      rethrow;
    } catch (_) {
      _invalid();
    }
  }

  static ArchiveRow _normalizeArchiveRow(
    String table,
    Map<String, dynamic> row,
    int archiveVersion,
  ) {
    if (table == 'canvas_notes' && archiveVersion < 3) {
      return {...row, 'recognized_text_source': ''};
    }
    if (table == 'note_pdf_documents' && archiveVersion < 4) {
      return {...row, 'page_marks_json': '[]'};
    }
    return row;
  }

  static void _validate(Map<String, List<ArchiveRow>> rows) {
    final notes = <String>{}, projects = <String>{};
    final sources = <String, StudySource>{};
    final perParent = <String, int>{};
    final keys = <String>{};
    void unique(String table, List<Object?> values) {
      if (!keys.add(jsonEncode([table, ...values])))
        _invalid('Duplicate record.');
    }

    void limit(String table, String id, int max) {
      final key = '$table:$id';
      final count = (perParent[key] ?? 0) + 1;
      perParent[key] = count;
      if (count > max) _invalid('Too many records for one notebook or source.');
    }

    String note(Object? value) {
      final id = _id(value);
      if (!notes.contains(id)) _invalid('Missing notebook reference.');
      return id;
    }

    for (final r in rows['canvas_notes']!) {
      final id = _id(r['id']);
      if (!notes.add(id)) _invalid('Duplicate notebook.');
      _validateNote(r);
    }
    for (final r in rows['note_formula_pins']!) {
      unique('pin', [_id(r['id'])]);
      limit('pin', note(r['note_id']), 100);
      _time(r['created_at']);
      final payload = _string(
        r['payload'],
        ExperimentSnapshot.maxAcceptedPayloadLength,
      );
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic> && decoded['kind'] == 'experiment') {
        ExperimentSnapshot.decode(payload);
        continue;
      }
      if (decoded is Map<String, dynamic> && decoded['kind'] == 'chemistry') {
        ChemistrySnapshot.decode(payload);
        continue;
      }
      if (decoded is Map<String, dynamic> &&
          (decoded['kind'] == 'vector2d' || decoded['kind'] == 'vector')) {
        VectorSnapshot.decode(payload);
        continue;
      }
      final data = _object(decoded, [
        'version',
        'kind',
        'source',
        'equation',
        'scene',
        'unit',
        'output',
        'values',
        'axis',
        'domainMin',
        'domainMax',
      ]);
      if (data['version'] is! int) _invalid();
      FormulaSnapshot.decode(payload);
    }
    for (final r in rows['note_study_content']!) {
      unique('content', [note(r['note_id'])]);
      final payload = _string(r['payload'], StudyContent.maxPayload);
      final content = StudyContent.decode(payload);
      if (content.unavailable) _invalid('Unavailable typed study content.');
      // Do not silently accept unsupported fields in a future payload.
      final data = _object(jsonDecode(payload), [
        'version',
        'sections',
        'subjects',
      ]);
      if (data['version'] is! int ||
          jsonEncode(data['subjects']) != jsonEncode(content.subjects))
        _invalid();
      for (final section in data['sections'] as List) {
        _object(section, ['title', 'text']);
      }
    }
    for (final r in rows['note_card_reviews']!) {
      final key = _string(r['card_key'], 64);
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) _invalid();
      unique('review', [note(r['note_id']), key]);
      final payload = _string(r['payload'], 16000);
      final data = _object(jsonDecode(payload), [
        'version',
        'attempts',
        'recalled',
        'streak',
        'events',
      ]);
      if (data['version'] is! int || ReviewProgress.decode(payload) == null) {
        _invalid('Invalid review history.');
      }
      for (final event in data['events'] as List) {
        _object(event, ['at', 'rating', 'due']);
      }
    }
    for (final r in rows['note_reading_sources']!) {
      final id = _id(r['id']);
      if (sources.containsKey(id)) _invalid('Duplicate source.');
      limit('source', note(r['note_id']), 12);
      _time(r['created_at']);
      final source = StudySource.fromRow(r);
      if (source.draft.title != r['title'] ||
          source.draft.origin != r['origin'] ||
          source.draft.body != r['body'])
        _invalid('Source is not canonical.');
      sources[id] = source;
    }
    for (final r in rows['note_source_annotations']!) {
      unique('annotation', [_id(r['id'])]);
      final id = _id(r['source_id']);
      final source = sources[id];
      if (source == null) _invalid('Missing original source.');
      limit('annotation', id, 100);
      _time(r['created_at']);
      SourceAnnotation.fromRow(r, source);
    }
    for (final r in rows['study_projects']!) {
      if (!projects.add(_id(r['id']))) _invalid('Duplicate project.');
      final name = _string(r['title'], 80, nonempty: true);
      if (StudyProject.validateTitle(name) != name) _invalid();
    }
    for (final r in rows['study_project_notes']!) {
      final project = _id(r['project_id']);
      if (!projects.contains(project)) _invalid('Missing project.');
      unique('member', [project, note(r['note_id'])]);
    }
    for (final r in rows['study_note_links']!) {
      unique('link-id', [_id(r['id'])]);
      final source = note(r['source_id']), target = note(r['target_id']);
      if (source == target ||
          !StudyRelation.values.any((x) => x.name == r['relation']))
        _invalid();
      unique('link', [source, target, r['relation']]);
    }
    final pdfBytesByNote = <String, int>{};
    var pdfBytesTotal = 0;
    for (final r in rows['note_pdf_documents']!) {
      unique('pdf', [_id(r['id'])]);
      final noteId = note(r['note_id']);
      limit('pdf', noteId, 4);
      _time(r['updated_at']);
      final filename = _string(r['filename'], 160, nonempty: true);
      final digest = _string(r['digest'], 64, nonempty: true);
      final byteLength = _integer(r['byte_length'], 5, savedPdfMaxBytes);
      final pageCount = _integer(r['page_count'], 1, savedPdfMaxPages);
      final lastPage = _integer(r['last_page'], 1, pageCount);
      final pageMarks = _list(jsonDecode(_string(r['page_marks_json'], 4 * 1024 * 1024)), pageCount);
      final markedPages = <int>{};
      for (final rawMark in pageMarks) {
        final mark = _object(rawMark, ['page', 'marks_json', 'updated_at']);
        final page = _integer(mark['page'], 1, pageCount);
        if (!markedPages.add(page)) _invalid('Duplicate PDF page marks.');
        _time(mark['updated_at']);
        final encodedMarks = _string(mark['marks_json'], 262144);
        final paths = _list(jsonDecode(encodedMarks), 500);
        for (final rawPath in paths) {
          final path = _object(rawPath, ['color', 'width', 'points']);
          _integer(path['color'], 0, 0xffffffff);
          _number(path['width'], 0.001, 0.1);
          final points = _list(path['points'], 10000);
          if (points.length < 2) _invalid('Invalid PDF mark path.');
          for (final rawPoint in points) {
            final point = _list(rawPoint, 2);
            if (point.length != 2) _invalid('Invalid PDF mark point.');
            _number(point[0], 0, 1);
            _number(point[1], 0, 1);
          }
        }
      }
      final encoded = _string(r['bytes_base64'], savedPdfMaxBytes * 4 ~/ 3 + 8);
      final bytes = base64Decode(encoded);
      if (bytes.length != byteLength ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
        _invalid('Portable PDF bytes or metadata are invalid.');
      }
      unique('pdf-content', [noteId, digest]);
      final input = SavedPdfInput(
        filename: filename,
        pageCount: pageCount,
        bytes: bytes,
      );
      if (input.digest != digest) _invalid('Portable PDF checksum mismatch.');
      pdfBytesByNote[noteId] = (pdfBytesByNote[noteId] ?? 0) + byteLength;
      pdfBytesTotal += byteLength;
      if (pdfBytesByNote[noteId]! > 32 * 1024 * 1024) {
        _invalid('Portable PDFs exceed the per-notebook storage limit.');
      }
      SavedPdf.fromRow({
        'id': r['id'],
        'filename': filename,
        'digest': digest,
        'byte_length': byteLength,
        'page_count': pageCount,
        'last_page': lastPage,
      });
    }
    if (pdfBytesTotal > 128 * 1024 * 1024) {
      _invalid('Portable PDFs exceed the local storage limit.');
    }
  }

  static void _validateNote(ArchiveRow row) {
    _string(row['title'], 1000);
    _string(row['recognized_text'], 500000);
    _string(row['recognized_text_source'], 120);
    _time(row['created_at']);
    _time(row['updated_at']);
    final strokes = _list(
      jsonDecode(_string(row['strokes_json'], maxBytes)),
      30000,
    );
    var pointCount = 0;
    for (final raw in strokes) {
      final stroke = _object(
        raw,
        ['points', 'colorValue', 'width'],
        ['pressures', 'brushType', 'opacity'],
      );
      final points = _list(stroke['points'], 200000);
      pointCount += points.length;
      if (pointCount > 200000) _invalid('Too many ink points.');
      for (final rawPoint in points) {
        final p = _object(rawPoint, ['x', 'y', 'timestamp']);
        _number(p['x'], -1e7, 1e7);
        _number(p['y'], -1e7, 1e7);
        _time(p['timestamp']);
      }
      if (stroke.containsKey('pressures')) {
        final pressures = _list(stroke['pressures'], points.length);
        if (pressures.isNotEmpty && pressures.length != points.length)
          _invalid();
        for (final p in pressures) {
          _number(p, 0, 10);
        }
      }
      _integer(stroke['colorValue'], 0, 0xffffffff);
      _number(stroke['width'], 0.01, 10000);
      if (stroke.containsKey('brushType') &&
          !BrushType.values.any((b) => b.name == stroke['brushType']))
        _invalid();
      if (stroke.containsKey('opacity')) _number(stroke['opacity'], 0, 1);
    }
    for (final raw in _list(
      jsonDecode(_string(row['elements_json'], maxBytes)),
      500,
    )) {
      final d = _object(
        raw,
        ['title', 'assetPath', 'x', 'y', 'width', 'height'],
        ['imageBase64'],
      );
      _string(d['title'], 1000);
      final asset = _string(d['assetPath'], 256);
      _number(d['x'], -1e7, 1e7);
      _number(d['y'], -1e7, 1e7);
      _number(d['width'], 0.01, 10000);
      _number(d['height'], 0.01, 10000);
      if (d.containsKey('imageBase64')) {
        final bytes = base64Decode(_string(d['imageBase64'], 4 * 1024 * 1024));
        if (asset != 'archive-image:${sha256.convert(bytes)}' ||
            !_boundedPng(bytes)) {
          _invalid('Unsupported or invalid embedded diagram image.');
        }
      } else if (!const {
        'assets/images/biology_krebs_cycle.png',
        'assets/images/biology_mitochondrion.png',
      }.contains(asset)) {
        _invalid('Unsupported diagram asset.');
      }
    }
    for (final raw in _list(
      jsonDecode(_string(row['flashcards_json'], maxBytes)),
      10000,
    )) {
      final c = _object(raw, ['front', 'back']);
      _string(c['front'], 40000);
      _string(c['back'], 40000);
    }
    // Check compatibility with the actual notebook model as well.
    CanvasNote.fromRow(row);
  }

  static bool _boundedPng(Uint8List bytes) {
    if (bytes.length < 33) return false;
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    for (var i = 0; i < 8; i++) {
      if (bytes[i] != signature[i]) return false;
    }
    final data = ByteData.sublistView(bytes);
    if (data.getUint32(8) != 13 || data.getUint32(12) != 0x49484452)
      return false;
    final w = data.getUint32(16), h = data.getUint32(20);
    if (w == 0 || h == 0 || w > 4096 || h > 4096 || w * h > 4000000) {
      return false;
    }
    var offset = 8;
    var hasImageData = false;
    while (offset <= bytes.length - 12) {
      final size = data.getUint32(offset);
      final kind = data.getUint32(offset + 4);
      if (size > bytes.length - offset - 12) return false;
      offset += size + 12;
      if (kind == 0x6163544c) return false; // APNG animation
      if (kind == 0x49444154) hasImageData = true; // IDAT
      if (kind == 0x49454e44) {
        // IEND
        return hasImageData && size == 0 && offset == bytes.length;
      }
    }
    return false;
  }

  /// Produce independent rows with fresh IDs and the destination owner only.
  /// Existing citation text is intentionally left untouched: its original ID,
  /// SHA-256 and exact line range are provenance, not the new local row key.
  Map<String, List<ArchiveRow>> restoreRows(
    String? ownerId, {
    String Function()? generateId,
  }) {
    final createId = generateId ?? CanvasNote.createId;
    final raw = (jsonDecode(_encoded) as Map)['tables'] as Map;
    final rows = <String, List<ArchiveRow>>{
      for (final table in columns.keys)
        table: [
          for (final r in raw[table] as List? ?? const <dynamic>[])
            Map<String, Object?>.from(r as Map),
        ],
    };
    final ids = <String>{
      for (final table in rows.values)
        for (final row in table)
          if (row['id'] is String) row['id'] as String,
    };
    final maps = <String, Map<String, String>>{};
    for (final table in [
      'canvas_notes',
      'note_formula_pins',
      'note_reading_sources',
      'note_source_annotations',
      'study_projects',
      'study_note_links',
      'note_pdf_documents',
    ]) {
      maps[table] = {};
      for (final row in rows[table]!) {
        final fresh = _id(createId());
        if (!ids.add(fresh))
          _invalid('Restore could not generate unique identities.');
        maps[table]![row['id'] as String] = fresh;
        row['id'] = fresh;
      }
    }
    final scope = ownerId == null ? 'guest' : 'account:$ownerId';
    for (final table in columns.keys) {
      for (final row in rows[table]!) {
        if (table == 'canvas_notes' || table == 'note_formula_pins') {
          row['owner_user_id'] = ownerId;
        }
        if (const {
          'note_study_content',
          'note_card_reviews',
          'note_reading_sources',
          'study_projects',
          'study_note_links',
        }.contains(table)) {
          row['owner_scope'] = scope;
        }
        if (row.containsKey('note_id')) {
          row['note_id'] = maps['canvas_notes']![row['note_id']]!;
        }
        if (row.containsKey('project_id')) {
          row['project_id'] = maps['study_projects']![row['project_id']]!;
        }
        if (table == 'note_source_annotations') {
          row['source_id'] = maps['note_reading_sources']![row['source_id']]!;
        }
        if (table == 'study_note_links') {
          for (final key in ['source_id', 'target_id']) {
            row[key] = maps['canvas_notes']![row[key]]!;
          }
        }
      }
    }
    return rows;
  }
}
