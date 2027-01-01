import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/biology/biology_feature.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/domain/ink_region.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/features/canvas/presentation/selected_ink_preview.dart';
import 'package:swordnote/features/cad/cad_feature.dart';
import 'package:swordnote/features/canvas/domain/stroke_spatial_index.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/canvas/presentation/study_content_screen.dart';
import 'package:swordnote/features/study/export/notebook_text_export_screen.dart';
import 'package:swordnote/features/study/presentation/recall_excerpt_screen.dart';
import 'package:swordnote/features/projects/presentation/connected_notes_screen.dart';
import 'package:swordnote/features/sources/presentation/reading_sources_screen.dart';
import 'package:swordnote/features/sources/domain/pdf_page_visual_size.dart';
import 'package:swordnote/features/sources/presentation/pdf_bookshelf_screen.dart';
import 'package:swordnote/features/chemistry/pubchem_service.dart';
import 'package:swordnote/features/math/desmos_graph_embed.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/features/study/presentation/study_cards_screen.dart';
import 'package:swordnote/providers/revision_providers.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'smart_visual_card.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/providers/biology_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/chemistry_providers.dart';
import 'package:swordnote/providers/math_providers.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/models.dart';

// ─── Data types ──────────────────────────────────────────────────────────────

enum ToolMode { pen, eraser, pan }

enum _CanvasAppBarAction {
  recognizeHandwriting,
  googleImageText,
  openGraph,
  experimentalMathOcr,
}

enum _CanvasStudyAction {
  recognizeEquationOffline,
  experimentalMathOcr,
  studyCards,
  savedVisualizations,
  visualizeRecognizedText,
}

class PenStroke {
  final List<Offset> points;
  final List<double> pressures;
  final List<int> timestamps;
  final Color color;
  final double strokeWidth;
  final BrushType brushType;
  final double opacity;
  PenStroke({
    required this.points,
    this.pressures = const [],
    required this.timestamps,
    required this.color,
    required this.strokeWidth,
    required this.brushType,
    this.opacity = 1,
  });
}

/// Display-only adaptation of bright ink on light paper. The saved stroke
/// retains its original color (including alpha and brush settings).
Color readableInkOnLightPaper(Color original) {
  const paper = Color(0xFFF6F8FC);
  const navy = Color(0xFF1F3552);
  final paperLuminance = paper.computeLuminance();
  Color candidate = original.withValues(alpha: 1);
  for (var i = 0; i <= 20; i++) {
    final ratio = (paperLuminance + .05) / (candidate.computeLuminance() + .05);
    if (ratio >= 4.5) return candidate.withValues(alpha: original.a);
    candidate = Color.lerp(original.withValues(alpha: 1), navy, (i + 1) / 21)!;
  }
  return navy.withValues(alpha: original.a);
}

// ─── Custom painter ──────────────────────────────────────────────────────────

class StrokePainter extends CustomPainter {
  final List<PenStroke> strokes;
  final List<Offset> currentPoints;
  final List<double> currentPressures;
  final Color currentColor;
  final double currentStrokeWidth;
  final BrushType currentBrushType;
  final double currentOpacity;
  final List<CanvasDiagram> diagrams;
  final Map<String, ui.Image> diagramImages;
  final Color backgroundColor;
  final bool drawGrid;
  final bool adaptInkForLightPaper;
  final Rect? selectionRect;
  final StrokeSpatialIndex<PenStroke>? spatialIndex;
  final int paintRevision;
  final bool drawBackground;
  final TransformationController? viewportController;
  final Size? boardSize;

  StrokePainter({
    required this.strokes,
    required this.currentPoints,
    this.currentPressures = const [],
    this.diagrams = const [],
    this.diagramImages = const {},
    this.backgroundColor = AppTheme.canvasBackground,
    this.drawGrid = true,
    this.adaptInkForLightPaper = false,
    this.selectionRect,
    this.spatialIndex,
    this.paintRevision = 0,
    this.currentColor = const Color(0xFF38BDF8),
    this.currentStrokeWidth = 2.5,
    this.currentBrushType = BrushType.pen,
    this.currentOpacity = 1,
    this.drawBackground = true,
    this.viewportController,
    this.boardSize,
    Listenable? repaint,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final controller = viewportController;
    if (controller == null) {
      _paintBoard(canvas, size);
      return;
    }
    // The layer is only as large as the viewport, not the logical board.
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.transform(controller.value.storage);
    final board = boardSize!;
    canvas.clipRect(Offset.zero & board);
    _paintBoard(canvas, board);
    canvas.restore();
  }

  void _paintBoard(Canvas canvas, Size size) {
    if (drawBackground) canvas.drawColor(backgroundColor, BlendMode.src);
    final gridPaint = Paint()
      ..color = adaptInkForLightPaper
          ? const Color(0xFFC4D1E2)
          : AppTheme.canvasGrid
      ..style = PaintingStyle.fill;
    const gridSpacing = 32.0;
    final clip = canvas.getLocalClipBounds();
    final left = clip.left.clamp(0.0, size.width).toDouble();
    final right = clip.right.clamp(0.0, size.width).toDouble();
    final top = clip.top.clamp(0.0, size.height).toDouble();
    final bottom = clip.bottom.clamp(0.0, size.height).toDouble();
    final firstX = ((left / gridSpacing).ceil() * gridSpacing).toDouble();
    final firstY = ((top / gridSpacing).ceil() * gridSpacing).toDouble();
    if (drawGrid) {
      for (double x = firstX; x <= right; x += gridSpacing) {
        for (double y = firstY; y <= bottom; y += gridSpacing) {
          canvas.drawCircle(Offset(x, y), 0.5, gridPaint);
        }
      }
    }

    final contrastCache = <int, Color>{};
    void draw(
      List<Offset> pts,
      List<double> pressures,
      Color c,
      double w,
      BrushType brushType,
      double opacity,
    ) {
      if (adaptInkForLightPaper)
        c = contrastCache.putIfAbsent(
          c.toARGB32(),
          () => readableInkOnLightPaper(c),
        );
      final brushOpacity = switch (brushType) {
        BrushType.pen => 1.0,
        BrushType.pencil => 0.72,
        BrushType.marker => 0.42,
        BrushType.watercolor => 0.2,
        BrushType.airbrush => 0.18,
        BrushType.eraser => 1.0,
      };
      final renderWidth = switch (brushType) {
        BrushType.pencil => w * 0.72,
        BrushType.marker => w * 2.2,
        BrushType.watercolor => w * 2.8,
        BrushType.airbrush => w * 3.6,
        _ => w,
      };
      Paint pressurePaint(double pressure) => Paint()
        ..color = c.withValues(alpha: c.a * brushOpacity * opacity)
        ..strokeWidth = renderWidth * pressure
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (pts.length == 1) {
        canvas.drawCircle(
          pts.single,
          renderWidth * (pressures.isEmpty ? 1 : pressures.first) / 2,
          pressurePaint(pressures.isEmpty ? 1 : pressures.first)
            ..style = PaintingStyle.fill,
        );
        return;
      }
      if (pts.length < 2) return;
      for (int i = 1; i < pts.length; i++) {
        final pressure = i < pressures.length ? pressures[i] : 1.0;
        canvas.drawLine(pts[i - 1], pts[i], pressurePaint(pressure));
      }
      if (brushType == BrushType.airbrush) {
        final airbrush = Paint()
          ..color = c.withValues(alpha: c.a * 0.12 * opacity)
          ..style = PaintingStyle.fill;
        for (var index = 0; index < pts.length; index += 2) {
          canvas.drawCircle(pts[index], renderWidth * 0.8, airbrush);
        }
      }
    }

    for (final diagram in diagrams) {
      final image = diagramImages[diagram.assetPath];
      if (image == null) continue;
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(diagram.x, diagram.y, diagram.width, diagram.height),
        Paint()..filterQuality = FilterQuality.high,
      );
    }
    final visibleStrokes = spatialIndex?.query(clip) ?? strokes;
    for (final s in visibleStrokes) {
      draw(
        s.points,
        s.pressures,
        s.color,
        s.strokeWidth,
        s.brushType,
        s.opacity,
      );
    }
    if (currentPoints.isNotEmpty) {
      draw(
        currentPoints,
        currentPressures,
        currentColor,
        currentStrokeWidth,
        currentBrushType,
        currentOpacity,
      );
    }
    if (selectionRect != null) {
      canvas.drawRect(selectionRect!, Paint()..color = const Color(0x5038BDF8));
      canvas.drawRect(
        selectionRect!,
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(StrokePainter old) =>
      paintRevision != old.paintRevision ||
      currentColor != old.currentColor ||
      currentStrokeWidth != old.currentStrokeWidth ||
      currentBrushType != old.currentBrushType ||
      currentOpacity != old.currentOpacity ||
      backgroundColor != old.backgroundColor ||
      drawGrid != old.drawGrid ||
      drawBackground != old.drawBackground ||
      viewportController != old.viewportController ||
      boardSize != old.boardSize ||
      adaptInkForLightPaper != old.adaptInkForLightPaper ||
      selectionRect != old.selectionRect ||
      !identical(diagrams, old.diagrams) ||
      !identical(diagramImages, old.diagramImages);
}

final cadInkImageCaptureProvider =
    Provider<Future<Uint8List> Function(Rect cropRect)?>((ref) => null);

Widget _staticGraph(List<FlSpot> spots, BuildContext context) => LineChart(
  LineChartData(
    gridData: const FlGridData(show: false),
    titlesData: const FlTitlesData(show: false),
    lineBarsData: [
      LineChartBarData(
        spots: spots,
        isCurved: true,
        curveSmoothness: 0.2,
        color: Theme.of(context).colorScheme.primary,
        barWidth: 2,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(show: false),
      ),
    ],
    minX: -10,
    maxX: 10,
    minY: spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) - 2,
    maxY: spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) + 2,
  ),
);

// ─── Screen ──────────────────────────────────────────────────────────────────

class CanvasScreen extends ConsumerStatefulWidget {
  const CanvasScreen({super.key, this.noteId, this.initialVisualPinId});

  final String? noteId;
  final String? initialVisualPinId;

  @override
  ConsumerState<CanvasScreen> createState() => _CanvasScreenState();
}

class _CanvasScreenState extends ConsumerState<CanvasScreen>
    with WidgetsBindingObserver {
  static const double _boardSize = 100000;
  final TransformationController _transformController =
      TransformationController();
  final List<PenStroke> _strokes = [];
  final List<List<PenStroke>> _undoHistory = [];
  final List<List<PenStroke>> _redoHistory = [];
  final StrokeSpatialIndex<PenStroke> _strokeIndex = StrokeSpatialIndex();
  int _paintRevision = 0;
  int _committedPaintRevision = 0;
  final _activeInkPaint = ValueNotifier<int>(0);
  late final Listenable _activeLayerRepaint =
      Listenable.merge([_transformController, _activeInkPaint]);
  final List<CanvasDiagram> _diagrams = [];
  final List<CanvasFlashcard> _flashcards = [];
  final Map<String, ui.Image> _diagramImages = {};
  final List<Offset> _currentPoints = [];
  final List<double> _currentPressures = [];
  final List<int> _currentTimestamps = [];
  Offset? _lastEraserPosition;
  bool _eraserChanged = false;
  bool _isSelectingCadRegion = false;
  bool _selectionForRecognition = false;
  bool _selectedRecognitionBusy = false;
  bool _selectedModelSetupNeeded = false;
  bool _selectedModelDownloading = false;
  bool _selectedRecognitionFailed = false;
  String? _selectionOwner;
  int _selectionGeneration = 0;
  String? _selectedRecognitionError;
  Offset? _cadSelectionStart;
  Rect? _cadSelectionRect;
  Color _currentColor = const Color(0xFF38BDF8);
  double _strokeWidth = 2.5;
  double _opacity = 1;
  final Set<int> _inkPointerIds = {};
  bool _discardedInkGesture = false;
  double _pointerPressure = 1;
  double _tapPressure = 1;
  int? _tapTimestamp;
  bool _showGrid = true;
  bool _lightPaper = false;
  bool _paperModeInitialized = false;
  int _paperModeRevision = 0;
  bool _studyTrayExpanded = false;
  ({String source, FormulaModel model, int revision, String? owner})? _smartVisual;

  bool _styleToolsExpanded = false;
  BrushType _brushType = BrushType.pen;
  ToolMode _mode = ToolMode.pen;
  String? _recognitionResult;
  String? _recognitionSource;
  String? _recognitionError;
  List<String> _recognitionAlternatives = const [];
  List<String?> _recognitionAlternativeSources = const [];
  List<String> _mathOcrAlternatives = const [];
  bool _recognitionNeedsModelSetup = false;
  bool _recognitionModelSetupBusy = false;
  bool _isAnalyzing = false;
  bool _isMathOcrBusy = false;
  String? _mathOcrResult;
  String? _mathOcrSource;
  bool _isSolvingEquation = false;
  String? _equationSolution;
  List<FlSpot>? _plotSpots;
  String? _plotExpression;
  PubChemCompound? _compound;
  String? _chemistryStatus;
  String? _detectedCompoundName;
  bool _isCompoundLookupBusy = false;
  int _compoundLookupGeneration = 0;
  BiologyTopic? _biologyTopic;
  String? _biologyError;
  Size _viewportSize = Size.zero;
  bool _canvasCentered = false;
  int _analysisRequestId = 0;
  late String _noteId;
  String _title = 'Untitled';
  String? _ownerUserId;
  MaterialPageRoute<void>? _activeVisualRoute;
  StudyContent _studyContent = const StudyContent.empty();
  DateTime _createdAt = DateTime.now();
  bool _loaded = false;
  bool _loadFailed = false;
  bool _dirty = false;
  int _editRevision = 0;
  bool _saving = false;
  bool _leaving = false;
  Future<bool>? _saveInFlight;
  Future<void>? _cardAppendInFlight;
  Timer? _idleSaveTimer;
  bool _isAddingMolecule = false;
  String? _saveError;
  Timer? _saveTimer;
  Timer? _recognitionTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_paperModeInitialized) return;
    _lightPaper = MediaQuery.sizeOf(context).shortestSide < 600;
    _paperModeInitialized = true;
    unawaited(_restorePaperMode());
  }

  Future<void> _restorePaperMode() async {
    final revision = _paperModeRevision;
    try {
      final saved = (await SharedPreferences.getInstance()).getBool(
        'canvas.lightPaper',
      );
      if (mounted && revision == _paperModeRevision && saved != null) {
        setState(() => _lightPaper = saved);
      }
    } catch (error) {
      debugPrint('Canvas paper preference could not be restored: $error');
    }
  }

  void _togglePaperMode() {
    final lightPaper = !_lightPaper;
    final revision = ++_paperModeRevision;
    setState(() => _lightPaper = lightPaper);
    unawaited(_savePaperMode(lightPaper, revision));
  }

  Future<void> _savePaperMode(bool lightPaper, int revision) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (revision == _paperModeRevision) {
        await preferences.setBool('canvas.lightPaper', lightPaper);
      }
    } catch (error) {
      debugPrint('Canvas paper preference could not be saved: $error');
    }
  }

  double get _activeOpacity =>
      _brushType == BrushType.watercolor || _brushType == BrushType.airbrush
      ? _opacity
      : 1;

  void _updatePointerPressure(PointerEvent event) {
    _pointerPressure = (event.pressure * 2).clamp(0.5, 2.0).toDouble();
  }

  void _onInkPointerDown(PointerDownEvent event) {
    if (_inkPointerIds.isEmpty) _discardedInkGesture = false;
    _inkPointerIds.add(event.pointer);
    _updatePointerPressure(event);
    _tapPressure = _pointerPressure;
    _tapTimestamp = DateTime.now().millisecondsSinceEpoch;
  }

  void _onInkPointerUp(PointerUpEvent event) {
    _inkPointerIds.remove(event.pointer);
    _pointerPressure = 1;
  }

  void _onInkPointerCancel(PointerCancelEvent event) {
    _inkPointerIds.remove(event.pointer);
    _pointerPressure = 1;
    // A platform cancellation can call onPanEnd for an accepted drag.
    // Discard the provisional gesture before the recognizer receives it.
    // Pan callbacks do not identify individual pointers, so a mixed-pointer
    // gesture with a cancellation is conservatively discarded as a whole.
    _discardedInkGesture = true;
    _tapPressure = 1;
    _tapTimestamp = null;
    _discardProvisionalInk();
  }

  void _discardProvisionalInk() {
    if (_currentPoints.isEmpty && _cadSelectionStart == null) return;
    setState(() {
      _paintRevision++;
      _currentPoints.clear();
      _currentPressures.clear();
      _currentTimestamps.clear();
      if (_cadSelectionStart != null) {
        _cadSelectionStart = null;
        _cadSelectionRect = null;
        _isSelectingCadRegion = true;
      _styleToolsExpanded = false;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _idleSaveTimer?.cancel();
    _recognitionTimer?.cancel();
    _activeInkPaint.dispose();
    _transformController.dispose();
    for (final image in _diagramImages.values) {
      image.dispose();
    }
    super.dispose();
  }

  String? _activeOwner() {
    final auth = ref.read(authUserProvider);
    if (auth.asData != null) return auth.asData!.value?.id;
    if (auth.hasError) return null;
    return ref.read(supabaseClientProvider)?.auth.currentUser?.id;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep the authentication stream current while a nested study screen is
    // visible: Riverpod pauses build-time watches on offstage routes.
    ref.listenManual(authUserProvider, (_, next) {
      if (mounted && _smartVisual != null &&
          (next.asData == null || next.asData?.value?.id != _smartVisual!.owner)) {
        setState(() => _smartVisual = null);
      }
      final visualRoute = _activeVisualRoute;
      // A private notebook's descendant routes contain its questions,
      // answers and reports. Blocking writes alone leaves those visible
      // after switching accounts. Close the entire study stack, including
      // any dialogs, while leaving the original notebook and ink intact.
      if (!mounted ||
          _ownerUserId == null ||
          next.asData?.value?.id == _ownerUserId ||
          visualRoute == null) return;
      final canvasRoute = ModalRoute.of(context);
      if (canvasRoute == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _activeVisualRoute != visualRoute ||
            !visualRoute.isActive ||
            !canvasRoute.isActive) return;
        canvasRoute.navigator?.popUntil((route) => route == canvasRoute);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    _noteId = widget.noteId ?? CanvasNote.createId();
    if (widget.noteId == null) {
      _ownerUserId = _activeOwner();
      _loaded = true;
    } else {
      _loadNote();
    }
    _saveTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_dirty && _loaded) _saveNote();
    });
  }

  Future<void> _loadNote() async {
    try {
      final owner = _activeOwner();
      final note = await ref
          .read(canvasRepositoryProvider)
          .getById(_noteId, ownerId: owner);
      if (!mounted) return;
      if (note == null || !noteVisibleTo(note, _activeOwner())) {
        setState(() => _loadFailed = true);
        return;
      }
      setState(() {
        _title = note.title;
        _recognitionResult = note.recognizedText.isEmpty
            ? null
            : note.recognizedText;
        _recognitionSource = note.recognizedTextSource.isEmpty
            ? null
            : note.recognizedTextSource;
        _detectedCompoundName = ref
            .read(chemistryFeatureProvider)
            .detectCompoundName(note.recognizedText);
        _ownerUserId = note.ownerUserId;
        _studyContent = note.studyContent;
        _createdAt = note.createdAt;
        _strokes
          ..clear()
          ..addAll(
            note.strokes.map(
              (stroke) => PenStroke(
                points: stroke.points
                    .map((point) => Offset(point.x, point.y))
                    .toList(),
                pressures: stroke.pressures,
                timestamps: stroke.points
                    .map((point) => point.timestamp)
                    .toList(),
                color: Color(stroke.colorValue),
                strokeWidth: stroke.width,
                brushType: stroke.brushType,
                opacity: stroke.opacity,
              ),
            ),
          );
        _strokeIndex.clear();
        for (final stroke in _strokes) {
          _indexStroke(stroke);
        }
        _paintRevision++;
        _committedPaintRevision++;
        _diagrams
          ..clear()
          ..addAll(note.diagrams);
        _flashcards
          ..clear()
          ..addAll(note.flashcards);
        _loaded = true;
      });
      for (final diagram in note.diagrams) {
        unawaited(
          _loadDiagramImage(
            diagram.assetPath,
            imageBase64: diagram.imageBase64,
          ),
        );
      }
      if (note.recognizedText.isEmpty && note.strokes.isNotEmpty) {
        _scheduleRecognition();
      }
      final pinId = widget.initialVisualPinId;
      if (pinId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              ModalRoute.of(context)?.isCurrent != true ||
              _activeVisualRoute != null ||
              ref.read(authUserProvider).asData == null ||
              _activeOwner() != owner ||
              !noteVisibleTo(note, owner)) return;
          unawaited(_openVisualStudyLibrary(initialPinId: pinId));
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (_dirty && _loaded && !_loadFailed) unawaited(_saveNote());
    }
  }

  /// A single in-flight drain writes complete snapshots in revision order.
  /// Recognition is part of the same snapshot, never a separate row write.
  Future<bool> _saveNote({bool force = false}) {
    if (!_loaded || _loadFailed) return Future.value(false);
    final append = _cardAppendInFlight;
    if (append != null) return append.then((_) => _saveNote(force: force));
    if (_saveInFlight != null) return _saveInFlight!;
    if (!_dirty && !force) return Future.value(true);
    _idleSaveTimer?.cancel();
    return _saveInFlight = Future<bool>.microtask(_drainSaves);
  }

  Future<bool> _drainSaves() async {
    if (!mounted) {
      _saveInFlight = null;
      return false;
    }
    setState(() => _saving = true);
    try {
      final repository = ref.read(canvasRepositoryProvider);
      do {
        final savedRevision = _editRevision;
        final now = DateTime.now();
        final note = CanvasNote(
          id: _noteId,
          ownerUserId: _ownerUserId,
          title: _title,
          strokes: _strokes
              .map(
                (stroke) => CanvasStroke(
                  points: List.generate(
                    stroke.points.length,
                    (index) => CanvasPoint(
                      x: stroke.points[index].dx,
                      y: stroke.points[index].dy,
                      timestamp: stroke.timestamps[index],
                    ),
                  ),
                  pressures: stroke.pressures,
                  colorValue: stroke.color.value,
                  width: stroke.strokeWidth,
                  brushType: stroke.brushType,
                  opacity: stroke.opacity,
                ),
              )
              .toList(growable: false),
          diagrams: List<CanvasDiagram>.of(_diagrams, growable: false),
          flashcards: List<CanvasFlashcard>.of(_flashcards, growable: false),
          recognizedText: _recognitionResult ?? '',
          recognizedTextSource: _recognitionSource ?? '',
          createdAt: _createdAt,
          updatedAt: now,
        );
        await repository.save(note);
        if (!mounted) return true;
        setState(() {
          _dirty = _editRevision != savedRevision;
          _saveError = null;
        });
        ref.invalidate(savedNotesProvider);
      } while (_dirty);
      return true;
    } catch (error) {
      if (mounted) setState(() => _saveError = 'Save failed: $error');
      return false;
    } finally {
      _saveInFlight = null;
      if (mounted) setState(() => _saving = false);
    }
  }

  void _indexStroke(PenStroke stroke) {
    if (stroke.points.isEmpty) return;
    final expansion = switch (stroke.brushType) {
      BrushType.pencil => stroke.strokeWidth * 0.72,
      BrushType.marker => stroke.strokeWidth * 2.2,
      BrushType.watercolor => stroke.strokeWidth * 2.8,
      BrushType.airbrush => stroke.strokeWidth * 2.9,
      _ => stroke.strokeWidth,
    };
    var left = stroke.points.first.dx;
    var right = left;
    var top = stroke.points.first.dy;
    var bottom = top;
    for (final point in stroke.points.skip(1)) {
      left = math.min(left, point.dx);
      right = math.max(right, point.dx);
      top = math.min(top, point.dy);
      bottom = math.max(bottom, point.dy);
    }
    _strokeIndex.add(
      stroke,
      Rect.fromLTRB(left, top, right, bottom).inflate(expansion),
    );
  }

  Future<void> _loadDiagramImage(
    String assetPath, {
    String? imageBase64,
  }) async {
    if (_diagramImages.containsKey(assetPath)) return;
    try {
      final imageBytes = imageBase64 == null
          ? await rootBundle
                .load(assetPath)
                .then(
                  (asset) => asset.buffer.asUint8List(
                    asset.offsetInBytes,
                    asset.lengthInBytes,
                  ),
                )
          : base64Decode(imageBase64);
      final image = await decodeImageFromList(imageBytes);
      if (!mounted) {
        image.dispose();
        return;
      }
      _diagramImages[assetPath] = image;
      _paintRevision++;
      _committedPaintRevision++;
      setState(() {});
    } catch (error) {
      if (mounted)
        setState(() => _biologyError = 'Could not load diagram: $error');
    }
  }

  Future<void> _insertBiologyDiagram(BiologyTopic topic) async {
    try {
      await _loadDiagramImage(topic.assetPath);
      if (!mounted || !_diagramImages.containsKey(topic.assetPath)) return;
      final sceneCenter = _transformController.toScene(
        Offset(_viewportSize.width / 2, _viewportSize.height / 2),
      );
      setState(() {
        _diagrams.add(
          CanvasDiagram(
            title: topic.title,
            assetPath: topic.assetPath,
            x: sceneCenter.dx - topic.width / 2,
            y: sceneCenter.dy - topic.height / 2,
            width: topic.width,
            height: topic.height,
          ),
        );
        _paintRevision++;
        _committedPaintRevision++;
        _biologyTopic = null;
      });
      _markDirty();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${topic.title} added. Write over it to annotate.'),
        ),
      );
    } catch (error) {
      if (mounted)
        setState(() => _biologyError = 'Could not add diagram: $error');
    }
  }

  Future<void> _insertMoleculeStructure(PubChemCompound compound) async {
    if (_isAddingMolecule) return;
    unawaited(HapticFeedback.heavyImpact());
    setState(() => _isAddingMolecule = true);
    try {
      final bytes = await ref
          .read(pubChemServiceProvider)
          .fetch2dStructure(compound.cid);
      if (!mounted) return;
      final sceneCenter = _transformController.toScene(
        Offset(_viewportSize.width / 2, _viewportSize.height / 2),
      );
      final diagram = CanvasDiagram(
        title: '${compound.title} 2D structure',
        assetPath: compound.structureImage.toString(),
        imageBase64: base64Encode(bytes),
        x: sceneCenter.dx - 160,
        y: sceneCenter.dy - 130,
        width: 320,
        height: 260,
      );
      await _loadDiagramImage(
        diagram.assetPath,
        imageBase64: diagram.imageBase64,
      );
      if (!mounted) return;
      if (!_diagramImages.containsKey(diagram.assetPath)) {
        throw const PubChemException(
          'PubChem returned an invalid 2D structure image.',
        );
      }
      setState(() {
        _diagrams.add(diagram);
        _paintRevision++;
        _committedPaintRevision++;
      });
      _markDirty();
      if (!await _saveNote(force: true)) {
        throw StateError(
          'PDF page is on the canvas but could not be saved. Return to the canvas and retry save.',
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${compound.title} structure added. Write over it to annotate.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add 2D structure: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingMolecule = false);
    }
  }

  Future<void> _insertPdfPageVisual(String title, Uint8List pngBytes) async {
    try {
      _currentVisualOwner();
      if (pngBytes.isEmpty || pngBytes.length > 3 * 1024 * 1024) {
        throw const FormatException(
          'This page image is too large to store in a portable notebook archive.',
        );
      }
      final image = await decodeImageFromList(pngBytes);
      final aspectRatio = image.width / image.height;
      image.dispose();
      if (!aspectRatio.isFinite || aspectRatio <= 0) {
        throw const FormatException('The PDF page image is invalid.');
      }
      final fittedSize = PdfPageVisualSize.fit(
        imageWidth: image.width.toDouble(),
        imageHeight: image.height.toDouble(),
        viewport: _viewportSize,
      );
      final visualWidth = fittedSize.width;
      final visualHeight = fittedSize.height;
      final sceneCenter = _transformController.toScene(
        Offset(_viewportSize.width / 2, _viewportSize.height / 2),
      );
      final diagram = CanvasDiagram(
        title: title,
        assetPath: 'local:pdf-page-${CanvasNote.createId()}',
        imageBase64: base64Encode(pngBytes),
        x: sceneCenter.dx - visualWidth / 2,
        y: sceneCenter.dy - visualHeight / 2,
        width: visualWidth,
        height: visualHeight,
      );
      await _loadDiagramImage(
        diagram.assetPath,
        imageBase64: diagram.imageBase64,
      );
      if (!mounted) return;
      if (!_diagramImages.containsKey(diagram.assetPath)) {
        throw const FormatException('Could not load the rendered PDF page.');
      }
      setState(() {
        _diagrams.add(diagram);
        _paintRevision++;
        _committedPaintRevision++;
      });
      _markDirty();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add the PDF page: $error')),
        );
      }
      rethrow;
    }
  }

  void _markDirty() {
    if (!_loaded || _loadFailed) return;
    setState(() {
      _editRevision++;
      _dirty = true;
      _saveError = null;
    });
    _idleSaveTimer?.cancel();
    _idleSaveTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _dirty) unawaited(_saveNote());
    });
  }

  void _checkpointStrokeHistory() {
    _undoHistory.add(List<PenStroke>.of(_strokes));
    if (_undoHistory.length > 100) _undoHistory.removeAt(0);
    _redoHistory.clear();
  }

  void _restoreStrokeHistory(List<PenStroke> strokes) {
    setState(() {
      if (_selectionForRecognition) _resetRegionSelectionState();
      _strokes
        ..clear()
        ..addAll(strokes);
      _strokeIndex.clear();
      for (final stroke in _strokes) {
        _indexStroke(stroke);
      }
      _paintRevision++;
      _committedPaintRevision++;
      _analysisRequestId++;
      _isAnalyzing = false;
      _recognitionResult = null;
      _recognitionSource = null;
      _recognitionError = null;
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _recognitionNeedsModelSetup = false;
      _clearCompoundLookup();
      _plotSpots = null;
      _plotExpression = null;
      _mathOcrResult = null;
      _equationSolution = null;
      _biologyTopic = null;
      _biologyError = null;
    });
    _markDirty();
    if (_strokes.isNotEmpty) {
      _scheduleRecognition();
    } else {
      _recognitionTimer?.cancel();
    }
  }

  void _undoStrokeEdit() {
    if (_undoHistory.isEmpty || !_loaded || _loadFailed) return;
    _redoHistory.add(List<PenStroke>.of(_strokes));
    _restoreStrokeHistory(_undoHistory.removeLast());
  }

  void _redoStrokeEdit() {
    if (_redoHistory.isEmpty || !_loaded || _loadFailed) return;
    _undoHistory.add(List<PenStroke>.of(_strokes));
    _restoreStrokeHistory(_redoHistory.removeLast());
  }

  bool get _isTextInputFocused =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  String get _typeEquationTooltip => switch (defaultTargetPlatform) {
    TargetPlatform.macOS => 'Type equation (Command+Shift+E)',
    TargetPlatform.linux || TargetPlatform.windows =>
      'Type equation (Ctrl+Shift+E)',
    _ => 'Type equation',
  };

  Map<ShortcutActivator, VoidCallback> get _canvasKeyboardShortcuts => {
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
        _undoFromKeyboard,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
        _undoFromKeyboard,
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true):
        _redoFromKeyboard,
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
        _redoFromKeyboard,
    const SingleActivator(LogicalKeyboardKey.keyY, control: true):
        _redoFromKeyboard,
    const SingleActivator(
      LogicalKeyboardKey.keyE,
      control: true,
      shift: true,
    ): _typeEquationFromKeyboard,
    const SingleActivator(
      LogicalKeyboardKey.keyE,
      meta: true,
      shift: true,
    ): _typeEquationFromKeyboard,
  };

  void _undoFromKeyboard() {
    if (_isTextInputFocused) return;
    _undoStrokeEdit();
  }

  void _redoFromKeyboard() {
    if (_isTextInputFocused) return;
    _redoStrokeEdit();
  }

  void _typeEquationFromKeyboard() {
    if (_isTextInputFocused) return;
    unawaited(_typeEquation());
  }

  Future<void> _confirmClear() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this canvas?'),
        content: const Text(
          'This removes the ink from the current note. You can’t undo it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (shouldClear != true || !mounted) return;
    setState(() {
      if (_selectionForRecognition) _resetRegionSelectionState();
      _analysisRequestId++;
      _isAnalyzing = false;
      _strokes.clear();
      _undoHistory.clear();
      _redoHistory.clear();
      _strokeIndex.clear();
      _paintRevision++;
      _committedPaintRevision++;
      _recognitionResult = null;
      _recognitionSource = null;
      _recognitionError = null;
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _recognitionNeedsModelSetup = false;
      _clearCompoundLookup();
      _plotSpots = null;
      _plotExpression = null;
      _mathOcrResult = null;
      _equationSolution = null;
      _biologyTopic = null;
      _biologyError = null;
      _diagrams.clear();
    });
    _markDirty();
  }

  Future<void> _renameNote() async {
    final controller = TextEditingController(text: _title);
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Note title'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty || !mounted) return;
    setState(() => _title = title);
    _markDirty();
  }

  bool get _blockedProvisionalGesture =>
      _discardedInkGesture &&
      (_mode == ToolMode.pen ||
          _isSelectingCadRegion ||
          _cadSelectionRect != null);

  void _onPanStart(DragStartDetails details) {
    if (_selectedRecognitionBusy || _blockedProvisionalGesture) return;
    if (_isSelectingCadRegion || _cadSelectionRect != null) {
      setState(() {
        _paintRevision++;
        _selectedRecognitionError = null;
        _selectedModelSetupNeeded = false;
        _selectedModelDownloading = false;
        _selectedRecognitionFailed = false;
        _cadSelectionStart = details.localPosition;
        _cadSelectionRect = Rect.fromPoints(
          details.localPosition,
          details.localPosition,
        );
      });
      return;
    }
    if (_mode == ToolMode.pan) return;
    if (_mode != ToolMode.pen) {
      _recognitionTimer?.cancel();
      _analysisRequestId++;
      setState(() => _isAnalyzing = false);
      if (_mode == ToolMode.eraser) {
        _eraserChanged = false;
        _lastEraserPosition = details.localPosition;
        _eraseAt(details.localPosition);
      }
      return;
    }
    _beginPenStroke(
      details.localPosition,
      _pointerPressure,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  // Only a winning tap commits a point. A canceled gesture or a drag never
  // creates a second stroke, and selection/pan/eraser modes cannot write ink.
  void _onPenTapUp(TapUpDetails details) {
    if (!_loaded ||
        _loadFailed ||
        _mode != ToolMode.pen ||
        _discardedInkGesture ||
        _isSelectingCadRegion ||
        _cadSelectionRect != null ||
        _cadSelectionStart != null) {
      return;
    }
    _beginPenStroke(
      details.localPosition,
      _tapPressure,
      _tapTimestamp ?? DateTime.now().millisecondsSinceEpoch,
    );
    _commitPenStroke();
  }

  void _beginPenStroke(Offset position, double pressure, int timestamp) {
    // Recognition describes committed ink, not a provisional gesture.
    _currentPoints
      ..clear()
      ..add(position);
    _currentPressures
      ..clear()
      ..add(pressure);
    _paintRevision++;
    _currentTimestamps
      ..clear()
      ..add(timestamp);
    _activeInkPaint.value++;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_selectedRecognitionBusy) return;
    final selectionStart = _cadSelectionStart;
    if (selectionStart != null) {
      setState(() {
        _paintRevision++;
        _cadSelectionRect = Rect.fromPoints(
          selectionStart,
          details.localPosition,
        );
      });
      return;
    }
    if (_mode == ToolMode.eraser) {
      _eraseAlongGesture(details.localPosition);
      return;
    }
    if (_mode != ToolMode.pen ||
        _discardedInkGesture ||
        _currentPoints.isEmpty) {
      return;
    }
    _paintRevision++;
    _currentPoints.add(details.localPosition);
    _currentPressures.add(_pointerPressure);
    final nextTimestamp = DateTime.now().millisecondsSinceEpoch;
    _currentTimestamps.add(
      math.max(nextTimestamp, _currentTimestamps.last + 1).toInt(),
    );
    _activeInkPaint.value++;
  }

  void _onPanEnd(DragEndDetails details) {
    if (_selectedRecognitionBusy || _blockedProvisionalGesture) return;
    final selectionStart = _cadSelectionStart;
    if (selectionStart != null) {
      final selection = Rect.fromPoints(selectionStart, details.localPosition);
      final isUsable = selection.width >= 12 && selection.height >= 12;
      setState(() {
        _paintRevision++;
        _cadSelectionStart = null;
        _isSelectingCadRegion = !isUsable;
        _cadSelectionRect = isUsable ? selection : null;
      });
      return;
    }
    if (_mode == ToolMode.pan) return;
    if (_mode == ToolMode.eraser) {
      _eraseAlongGesture(details.localPosition);
      _finishEraserGesture();
      return;
    }
    _commitPenStroke();
  }

  void _commitPenStroke() {
    if (_currentPoints.isEmpty || _discardedInkGesture) return;
    _recognitionTimer?.cancel();
    _analysisRequestId++;
    _checkpointStrokeHistory();
    setState(() {
      _paintRevision++;
      _committedPaintRevision++;
      _isAnalyzing = false;
      _recognitionResult = null;
      _recognitionSource = null;
      _recognitionError = null;
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _clearCompoundLookup();
      _plotSpots = null;
      _plotExpression = null;
      _mathOcrResult = null;
      _equationSolution = null;
      _biologyTopic = null;
      _biologyError = null;
      _strokes.add(
        PenStroke(
          points: List.from(_currentPoints),
          pressures: List.from(_currentPressures),
          timestamps: List.from(_currentTimestamps),
          color: _currentColor,
          strokeWidth: _strokeWidth,
          brushType: _brushType,
          opacity: _activeOpacity,
        ),
      );
      _indexStroke(_strokes.last);
      _currentPoints.clear();
      _currentPressures.clear();
      _currentTimestamps.clear();
    });
    _markDirty();
    _scheduleRecognition();
  }

  void _eraseAlongGesture(Offset position) {
    final previous = _lastEraserPosition;
    if (previous == null) {
      _eraseAt(position);
      _lastEraserPosition = position;
      return;
    }
    final distance = (position - previous).distance;
    final steps = (distance / 16).ceil().clamp(1, 200);
    for (var step = 1; step <= steps; step++) {
      final point = Offset.lerp(previous, position, step / steps)!;
      _eraseAt(point);
    }
    _lastEraserPosition = position;
  }

  void _eraseAt(Offset position) {
    final removed = _strokeIndex
        .query(Rect.fromCircle(center: position, radius: 30))
        .where((stroke) => _near(stroke.points, position));
    if (removed.isEmpty) return;
    if (!_eraserChanged) _checkpointStrokeHistory();
    _eraserChanged = true;
    final removedStrokes = removed.toList(growable: false);
    setState(() {
      for (final stroke in removedStrokes) {
        _strokeIndex.remove(stroke);
      }
      _strokes.removeWhere(removedStrokes.contains);
      _paintRevision++;
      _committedPaintRevision++;
      _recognitionResult = null;
      _recognitionSource = null;
      _recognitionError = null;
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _clearCompoundLookup();
      _plotSpots = null;
      _plotExpression = null;
    });
  }

  void _finishEraserGesture() {
    _lastEraserPosition = null;
    final didErase = _eraserChanged;
    _eraserChanged = false;
    if (!didErase) return;
    _markDirty();
    if (_strokes.isNotEmpty) {
      _scheduleRecognition();
      return;
    }
    setState(() {
      _biologyTopic = null;
      _biologyError = null;
    });
  }

  void _scheduleRecognition() {
    _recognitionTimer?.cancel();
    _recognitionTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && _loaded && !_loadFailed) _analyze();
    });
  }

  bool _near(List<Offset> points, Offset point) {
    if (points.length == 1) return (points.single - point).distance < 30;
    for (var i = 1; i < points.length; i++) {
      final start = points[i - 1];
      final end = points[i];
      final segment = end - start;
      final lengthSquared = segment.distanceSquared;
      final t = lengthSquared == 0
          ? 0.0
          : ((point - start).dx * segment.dx +
                    (point - start).dy * segment.dy) /
                lengthSquared;
      final projection = start + segment * t.clamp(0.0, 1.0).toDouble();
      if ((projection - point).distance < 30) return true;
    }
    return false;
  }

  Future<void> _analyze({bool googleImageTextOnly = false}) async {
    _recognitionTimer?.cancel();
    if (_strokes.isEmpty) return;
    final requestId = ++_analysisRequestId;
    setState(() {
      _isAnalyzing = true;
      _recognitionResult = null;
      _recognitionSource = null;
      _recognitionError = null;
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _recognitionNeedsModelSetup = false;
      _clearCompoundLookup();
      _plotSpots = null;
      _plotExpression = null;
      _mathOcrResult = null;
      _equationSolution = null;
      _biologyTopic = null;
    });
    final service = ref.read(modelServiceProvider);
    final InkRegionCapture capture;
    try {
      capture = _notebookInkCapture(_strokes);
    } on FormatException catch (error) {
      setState(() {
        _recognitionError = error.message;
        _isAnalyzing = false;
      });
      return;
    }
    final result = googleImageTextOnly
        ? await service.recognizeImageText(
            capture.strokes,
            writingWidth: capture.writingArea.width,
            writingHeight: capture.writingArea.height,
          )
        : await service.recognizeContent(
            capture.strokes,
            writingWidth: capture.writingArea.width,
            writingHeight: capture.writingArea.height,
          );
    if (!mounted || requestId != _analysisRequestId) return;
    if (result.error != null || result.text.trim().isEmpty) {
      setState(() {
        _recognitionError = result.error ?? 'No handwriting was recognized.';
        _recognitionSource = null;
        _recognitionNeedsModelSetup = result.needsModelSetup;
        if (result.needsModelSetup) _studyTrayExpanded = true;
        _isAnalyzing = false;
      });
      return;
    }
    final graph = ref.read(mathFeatureProvider).graphRecognizedText(
      result.text,
    );
    final compoundName = ref
        .read(chemistryFeatureProvider)
        .detectCompoundName(result.text);
    final biologyTopic = ref
        .read(biologyFeatureProvider)
        .detectTopic(result.text);
    setState(() {
      _recognitionResult = result.text;
      _recognitionSource = result.source;
      _recognitionAlternatives = List.unmodifiable(result.alternatives);
      _recognitionAlternativeSources = List.unmodifiable(
        result.alternativeSources,
      );
      _recognitionNeedsModelSetup = result.needsModelSetup;
      if (result.needsModelSetup) _studyTrayExpanded = true;
      _plotSpots = graph?.chart.spots
          .map((spot) => FlSpot(spot.x, spot.y))
          .toList(growable: false);
      _plotExpression = graph?.expression;
      _detectedCompoundName = compoundName;
      _biologyTopic = biologyTopic;
      _biologyError = null;
      _isAnalyzing = false;
    });
    _markDirty();
  }

  void _editRecognitionText(String text) {
    if (text == _recognitionResult) return;
    final graph = ref.read(mathFeatureProvider).graphRecognizedText(text);
    final compoundName = ref
        .read(chemistryFeatureProvider)
        .detectCompoundName(text);
    final biologyTopic = ref.read(biologyFeatureProvider).detectTopic(text);
    _clearCompoundLookup();
    _recognitionResult = text;
    _recognitionSource = 'Student-corrected transcription';
    _plotSpots = graph?.chart.spots
        .map((spot) => FlSpot(spot.x, spot.y))
        .toList(growable: false);
    _plotExpression = graph?.expression;
    _detectedCompoundName = compoundName;
    _biologyTopic = biologyTopic;
    _biologyError = null;
    _equationSolution = null;
    _markDirty();
  }

  void _useRecognitionAlternative(int index) {
    if (index < 0 || index >= _recognitionAlternatives.length) return;
    final selectedText = _recognitionAlternatives[index];
    final currentText = _recognitionResult;
    if (selectedText == currentText) return;
    final selectedSource = index < _recognitionAlternativeSources.length
        ? _recognitionAlternativeSources[index]
        : null;
    final nextAlternatives = List<String>.of(_recognitionAlternatives)
      ..removeAt(index);
    final nextSources = <String?>[
      for (var candidate = 0;
          candidate < _recognitionAlternatives.length;
          candidate++)
        if (candidate != index)
          candidate < _recognitionAlternativeSources.length
              ? _recognitionAlternativeSources[candidate]
              : null,
    ];
    if (currentText != null && !nextAlternatives.contains(currentText)) {
      nextAlternatives.insert(0, currentText);
      nextSources.insert(0, _recognitionSource);
    }
    final graph = ref
        .read(mathFeatureProvider)
        .graphRecognizedText(selectedText);
    final compoundName = ref
        .read(chemistryFeatureProvider)
        .detectCompoundName(selectedText);
    final biologyTopic = ref
        .read(biologyFeatureProvider)
        .detectTopic(selectedText);
    _clearCompoundLookup();
    setState(() {
      _recognitionResult = selectedText;
      _recognitionSource = selectedSource ?? 'Student-selected OCR candidate';
      _recognitionAlternatives = List.unmodifiable(nextAlternatives);
      _recognitionAlternativeSources = List.unmodifiable(nextSources);
      _equationSolution = null;
      _plotSpots = graph?.chart.spots
          .map((spot) => FlSpot(spot.x, spot.y))
          .toList(growable: false);
      _plotExpression = graph?.expression;
      _detectedCompoundName = compoundName;
      _biologyTopic = biologyTopic;
      _biologyError = null;
    });
    _markDirty();
  }

  Future<void> _saveReviewedRecognitionText(
    String text,
    String? source, {
    required String? owner,
    required int revision,
  }) async {
    if (!mounted ||
        _activeOwner() != owner ||
        _committedPaintRevision != revision ||
        _leaving ||
        text.trim().isEmpty) {
      return;
    }
    final graph = ref.read(mathFeatureProvider).graphRecognizedText(text);
    final compoundName = ref
        .read(chemistryFeatureProvider)
        .detectCompoundName(text);
    final biologyTopic = ref.read(biologyFeatureProvider).detectTopic(text);
    _clearCompoundLookup();
    setState(() {
      _recognitionResult = text;
      _recognitionSource = source ?? 'Student-reviewed transcription';
      _recognitionAlternatives = const [];
      _recognitionAlternativeSources = const [];
      _recognitionNeedsModelSetup = false;
      _recognitionError = null;
      _plotSpots = graph?.chart.spots
          .map((spot) => FlSpot(spot.x, spot.y))
          .toList(growable: false);
      _plotExpression = graph?.expression;
      _detectedCompoundName = compoundName;
      _biologyTopic = biologyTopic;
      _biologyError = null;
      _equationSolution = null;
    });
    _markDirty();
    final saved = await _saveNote(force: true);
    if (!mounted || _activeOwner() != owner) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          source == 'Student-entered text'
              ? saved
                    ? 'Text saved to notebook.'
                    : 'Could not save text. Try Save again.'
              : saved
              ? 'Reviewed text saved to notebook.'
              : 'Could not save reviewed text. Try Save again.',
        ),
      ),
    );
  }

  Future<void> _setupGoogleHandwritingModel() async {
    if (!mounted || _recognitionModelSetupBusy) return;
    setState(() {
      _recognitionModelSetupBusy = true;
      _recognitionError = null;
    });
    final service = ref.read(modelServiceProvider);
    final ready = await service.load();
    if (!mounted) return;
    setState(() {
      _recognitionModelSetupBusy = false;
      if (!ready) {
        _recognitionError = service.errorMessage ??
            'Could not set up the Google handwriting model. Connect to Wi-Fi and try again.';
      }
    });
    if (ready) await _analyze();
  }

  // Invalidate enrichment when the recognized ink changes.
  void _clearCompoundLookup() {
    _compoundLookupGeneration++;
    _detectedCompoundName = null;
    _isCompoundLookupBusy = false;
    _compound = null;
    _chemistryStatus = null;
  }

  // Called only by the explicit online lookup button.
  Future<void> _lookupDetectedCompound() async {
    if (!mounted || !_loaded || _loadFailed) return;
    final name = _detectedCompoundName;
    final owner = _activeOwner();
    if ((_ownerUserId != null && owner != _ownerUserId) ||
        name == null ||
        _isCompoundLookupBusy) {
      return;
    }
    final generation = ++_compoundLookupGeneration;
    bool current() =>
        mounted &&
        generation == _compoundLookupGeneration &&
        _detectedCompoundName == name &&
        _activeOwner() == owner;
    setState(() {
      _isCompoundLookupBusy = true;
      _compound = null;
      _chemistryStatus = null;
    });
    try {
      final compound = await ref.read(pubChemServiceProvider).lookup(name);
      if (!current()) return;
      setState(() {
        _compound = compound;
        _chemistryStatus = compound == null
            ? 'No matching PubChem compound. Check the recognized term.'
            : null;
        _isCompoundLookupBusy = false;
      });
    } catch (_) {
      if (!current()) return;
      setState(() {
        _chemistryStatus = 'Online lookup failed. Your handwriting and local visualizations are still available.';
        _isCompoundLookupBusy = false;
      });
    }
  }

  Future<Uint8List> _captureInkPng({Rect? cropRect}) async {
    final points = _strokes.expand((stroke) => stroke.points).toList();
    if (points.isEmpty)
      throw StateError('There is no handwriting to recognize.');
    final bounds = cropRect?.inflate(16);
    final left =
        bounds?.left ?? points.map((point) => point.dx).reduce(math.min) - 24;
    final top =
        bounds?.top ?? points.map((point) => point.dy).reduce(math.min) - 24;
    final right =
        bounds?.right ?? points.map((point) => point.dx).reduce(math.max) + 24;
    final bottom =
        bounds?.bottom ?? points.map((point) => point.dy).reduce(math.max) + 24;
    final width = math.max(1.0, right - left);
    final height = math.max(1.0, bottom - top);
    final scale = math.min(1.0, 1400 / math.max(width, height));
    final imageWidth = math.max(1, (width * scale).ceil());
    final imageHeight = math.max(1, (height * scale).ceil());
    final normalizedStrokes = _strokes
        .map(
          (stroke) => PenStroke(
            points: stroke.points
                .map(
                  (point) => Offset(
                    (point.dx - left) * scale,
                    (point.dy - top) * scale,
                  ),
                )
                .toList(growable: false),
            pressures: stroke.pressures,
            timestamps: stroke.timestamps,
            color: stroke.color,
            strokeWidth: stroke.strokeWidth * scale,
            brushType: stroke.brushType,
            opacity: stroke.opacity,
          ),
        )
        .toList(growable: false);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    StrokePainter(
      strokes: normalizedStrokes,
      currentPoints: const [],
      backgroundColor: Colors.white,
      drawGrid: false,
    ).paint(canvas, Size(imageWidth.toDouble(), imageHeight.toDouble()));
    final image = await recorder.endRecording().toImage(
      imageWidth,
      imageHeight,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode handwriting image.');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  Future<void> _recognizeMathOffline({bool experimentalModel = false}) async {
    if (_isMathOcrBusy || _strokes.isEmpty) return;
    setState(() {
      _isMathOcrBusy = true;
      _studyTrayExpanded = true;
    });
    try {
      final capture = _notebookInkCapture(_strokes);
      final result = await ref.read(modelServiceProvider).recognizeMathSymbols(
        capture.strokes,
        writingWidth: capture.writingArea.width,
        writingHeight: capture.writingArea.height,
        expanded: true,
        useExperimentalFormulaModel: experimentalModel,
      );
      if (result.error != null || result.text.trim().isEmpty) {
        throw StateError(result.error ?? 'No equation was recognized.');
      }
      if (!mounted) return;
      final graph = ref.read(mathFeatureProvider).graphRecognizedText(result.text);
      setState(() {
        _mathOcrResult = result.text;
        _mathOcrSource = result.source;
        _mathOcrAlternatives = List.unmodifiable(result.alternatives);
        _equationSolution = null;
        _plotSpots = graph?.chart.spots
            .map((spot) => FlSpot(spot.x, spot.y))
            .toList(growable: false);
        _plotExpression = graph?.expression;
      });
      if (experimentalModel &&
          result.source != 'Compact RealMath Stage 192') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'The compact OCR model was unavailable; showing ${result.source ?? 'another local candidate'} instead.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            experimentalModel
                ? 'Compact math OCR did not return a usable candidate. The default offline recognizer remains available.'
                : 'Offline math recognition could not read this equation.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isMathOcrBusy = false);
    }
  }

  Future<void> _solveEquation() async {
    final equation = _mathOcrResult ?? _recognitionResult;
    if (_isSolvingEquation || equation == null || equation.trim().isEmpty) {
      return;
    }
    setState(() => _isSolvingEquation = true);
    try {
      final solution = await ref
          .read(mathSolverServiceProvider)
          .solve(equation);
      if (!mounted) return;
      setState(() => _equationSolution = solution);
    } catch (error) {
      if (!mounted) return;
      final message = error is DioException
          ? error.response?.data is Map<String, dynamic>
                ? (error.response!.data as Map<String, dynamic>)['detail']
                          ?.toString() ??
                      'The equation could not be solved.'
                : 'Could not connect to the equation solver.'
          : error.toString();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _isSolvingEquation = false);
    }
  }

  String? _currentVisualOwner() {
    if (!mounted || !_loaded || _loadFailed)
      throw StateError('Notebook is unavailable.');
    final owner = _activeOwner();
    if (_ownerUserId != null && _ownerUserId != owner) {
      throw StateError('Notebook owner has changed.');
    }
    return owner;
  }

  Future<void> _saveFormulaSnapshot(FormulaSnapshot snapshot) async {
    final owner = _currentVisualOwner();
    if (!await _saveNote(force: true) ||
        !mounted ||
        _currentVisualOwner() != owner) {
      throw StateError('Notebook could not be saved or profile changed.');
    }
    await ref
        .read(canvasRepositoryProvider)
        .saveFormulaPin(_noteId, owner, snapshot);
  }

  Future<void> _saveVectorSnapshot(VectorSnapshot snapshot) async {
    final owner = _currentVisualOwner();
    if (!await _saveNote(force: true) ||
        !mounted ||
        _currentVisualOwner() != owner) {
      throw StateError('Notebook could not be saved or profile changed.');
    }
    await ref
        .read(canvasRepositoryProvider)
        .saveVectorPin(_noteId, owner, snapshot);
  }

  Future<void> _saveChemistrySnapshot(ChemistrySnapshot snapshot) async {
    final owner = _currentVisualOwner();
    if (!await _saveNote(force: true) ||
        !mounted ||
        _currentVisualOwner() != owner) {
      throw StateError('Notebook could not be saved or profile changed.');
    }
    await ref
        .read(canvasRepositoryProvider)
        .saveChemistryPin(_noteId, owner, snapshot);
  }

  Future<void> _saveExperimentSnapshot(ExperimentSnapshot snapshot) async {
    final owner = _currentVisualOwner();
    if (!await _saveNote(force: true) ||
        !mounted ||
        _currentVisualOwner() != owner) {
      throw StateError('Notebook could not be saved or profile changed.');
    }
    await ref
        .read(canvasRepositoryProvider)
        .saveExperimentPin(_noteId, owner, snapshot);
  }

  Future<void> _pushVisualRoute(MaterialPageRoute<void> route) async {
    _activeVisualRoute = route;
    try {
      await Navigator.of(context).push(route);
    } finally {
      if (_activeVisualRoute == route) _activeVisualRoute = null;
    }
  }

  Future<void> _openVisualization() async {
    if (!_loaded || _loadFailed) return;
    InkRegionCapture? inkReference;
    if (_strokes.isNotEmpty) {
      try {
        inkReference = _notebookInkCapture(_strokes);
      } on FormatException {
        inkReference = null;
      }
    }
    await _openVisualizationText(
      _recognitionResult ?? '',
      _recognitionAlternatives,
      recognitionSource: _recognitionSource,
      recognitionAlternativeSources: _recognitionAlternativeSources,
      inkReference: inkReference,
    );
  }

  Future<void> _typeEquation() async {
    if (!_loaded || _loadFailed) return;
    InkRegionCapture? inkReference;
    if (_strokes.isNotEmpty) {
      try {
        inkReference = _notebookInkCapture(_strokes);
      } on FormatException {
        inkReference = null;
      }
    }
    await _openVisualizationText(
      _recognitionResult ?? '',
      _recognitionAlternatives,
      recognitionSource: _recognitionSource,
      recognitionAlternativeSources: _recognitionAlternativeSources,
      inkReference: inkReference,
      allowSaveText: true,
    );
  }

  Future<void> _openMathOcrVisualization() async {
    final text = _mathOcrResult;
    if (!_loaded || _loadFailed || text == null || text.trim().isEmpty) return;
    InkRegionCapture? inkReference;
    if (_strokes.isNotEmpty) {
      try {
        inkReference = _notebookInkCapture(_strokes);
      } on FormatException {
        inkReference = null;
      }
    }
    await _openVisualizationText(
      text,
      _mathOcrAlternatives,
      recognitionSource: 'On-device math OCR',
      inkReference: inkReference,
    );
  }

  Future<void> _openVisualizationText(
    String text,
    List<String> alternatives, {
    String? recognitionSource,
    List<String?> recognitionAlternativeSources = const [],
    InkRegionCapture? inkReference,
    bool allowSaveText = false,
  }) async {
    final owner = _currentVisualOwner();
    final revision = _committedPaintRevision;
    void checkOwner() {
      if (_currentVisualOwner() != owner) {
        throw StateError('Notebook profile changed. Reopen this visualization.');
      }
    }
    await _pushVisualRoute(
      MaterialPageRoute<void>(
        builder: (_) => TextVisualizationScreen(
          initialText: text,
          recognitionAlternatives: alternatives,
          recognitionAlternativeSources: recognitionAlternativeSources,
          recognitionSource: recognitionSource,
          onSaveRecognitionText: inkReference == null && !allowSaveText
              ? null
              : (text, source) => _saveReviewedRecognitionText(
                  text,
                  source,
                  owner: owner,
                  revision: revision,
                ),
          onPreviewFormula: inkReference == null && !allowSaveText
              ? null
              : (source, model) {
            if (!mounted || _activeOwner() != owner ||
                _committedPaintRevision != revision || _leaving) return;
            setState(() {
              _smartVisual = (source: source, model: model,
                  revision: revision, owner: owner);
              _studyTrayExpanded = false;
            });
          },
          handwritingReference: inkReference == null
              ? null
              : SelectedInkPreview(capture: inkReference),
          onSaveFormula: (snapshot) {
            checkOwner();
            return _saveFormulaSnapshot(snapshot);
          },
          onSaveVector: (snapshot) {
            checkOwner();
            return _saveVectorSnapshot(snapshot);
          },
          onSaveChemistry: (snapshot) {
            checkOwner();
            return _saveChemistrySnapshot(snapshot);
          },
          onSaveExperiment: (snapshot) {
            checkOwner();
            return _saveExperimentSnapshot(snapshot);
          },
        ),
      ),
    );
  }

  Future<void> _openVisualStudyLibrary({String? initialPinId}) async {
    if (!_loaded || _loadFailed) return;
    final libraryOwner = _activeOwner();
    void checkLibraryOwner() {
      if (_currentVisualOwner() != libraryOwner) {
        throw StateError('Notebook profile changed. Reopen saved studies.');
      }
    }
    await _pushVisualRoute(
      MaterialPageRoute<void>(
        builder: (_) => VisualStudyLibraryScreen(
          noteTitle: _title,
          initialPinId: initialPinId,
          initialText: _recognitionResult ?? '',
          load: () async {
            checkLibraryOwner();
            final owner = libraryOwner;
            return ref
                .read(canvasRepositoryProvider)
                .listFormulaPins(_noteId, owner);
          },
          save: (snapshot) {
            checkLibraryOwner();
            return _saveFormulaSnapshot(snapshot);
          },
          saveVector: (snapshot) {
            checkLibraryOwner();
            return _saveVectorSnapshot(snapshot);
          },
          saveChemistry: (snapshot) {
            checkLibraryOwner();
            return _saveChemistrySnapshot(snapshot);
          },
          saveExperiment: (snapshot) {
            checkLibraryOwner();
            return _saveExperimentSnapshot(snapshot);
          },
          onAddReport: (section) async {
            checkLibraryOwner();
            final owner = libraryOwner;
            if (!await _saveNote(force: true) ||
                !mounted ||
                _currentVisualOwner() != owner) {
              throw StateError('Notebook could not be saved or profile changed.');
            }
            final updated = await ref.read(canvasRepositoryProvider)
                .appendStudySection(_noteId, owner, section);
            if (mounted && _activeOwner() == owner) {
              setState(() => _studyContent = updated);
              ref.invalidate(savedNotesProvider);
            }
          },
          remove: (id) async {
            checkLibraryOwner();
            final owner = libraryOwner;
            await ref
                .read(canvasRepositoryProvider)
                .removeFormulaPin(_noteId, owner, id);
          },
        ),
      ),
    );
  }

  Future<void> _openReadingSources() async {
    if (!_loaded || _loadFailed) return;
    final modelService = ref.read(modelServiceProvider);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReadingSourcesScreen(
          noteTitle: _title,
          onAddPdfPageVisual: _insertPdfPageVisual,
          onVisualizePdfText: (text) => _openVisualizationText(
            text,
            const [],
          ),
          onRecognizePdfPage: modelService.supportsPageImageOcr
              ? modelService.recognizePageImage
              : null,
          bookshelf: PdfBookshelfActions(
            addVisual: (title, pngBytes) => _insertPdfPageVisual(title, pngBytes),
            load: () async {
              if (!await _saveNote(force: true) || !mounted)
                throw StateError('Notebook could not be saved.');
              return ref
                  .read(canvasRepositoryProvider)
                  .pdfBookshelf
                  .list(_noteId, _currentVisualOwner());
            },
            save: (draft) async {
              if (!await _saveNote(force: true) || !mounted)
                throw StateError('Notebook could not be saved.');
              return ref
                  .read(canvasRepositoryProvider)
                  .pdfBookshelf
                  .save(_noteId, _currentVisualOwner(), draft);
            },
            read: (id) async => ref
                .read(canvasRepositoryProvider)
                .pdfBookshelf
                .read(_noteId, _currentVisualOwner(), id),
            position: (id, page) async => ref
                .read(canvasRepositoryProvider)
                .pdfBookshelf
                .position(_noteId, _currentVisualOwner(), id, page),
            loadPageMarks: (id, page) => ref
                .read(canvasRepositoryProvider)
                .pdfBookshelf
                .pageMarks(_noteId, _currentVisualOwner(), id, page),
            savePageMarks: (id, page, encoded) => ref
                .read(canvasRepositoryProvider)
                .pdfBookshelf
                .savePageMarks(_noteId, _currentVisualOwner(), id, page, encoded),
            remove: (id) async => ref
                .read(canvasRepositoryProvider)
                .pdfBookshelf
                .remove(_noteId, _currentVisualOwner(), id),
          ),
          load: () async => ref
              .read(canvasRepositoryProvider)
              .listReadingSources(_noteId, _currentVisualOwner()),
          onAdd: (draft) async {
            _currentVisualOwner();
            if (!await _saveNote(force: true) || !mounted)
              throw StateError('Notebook could not be saved.');
            return ref
                .read(canvasRepositoryProvider)
                .addReadingSource(_noteId, _currentVisualOwner(), draft);
          },
          loadAnnotations: (id) async => ref
              .read(canvasRepositoryProvider)
              .listSourceAnnotations(_noteId, id, _currentVisualOwner()),
          onAnnotate: (id, start, end, comment) async => ref
              .read(canvasRepositoryProvider)
              .saveSourceAnnotation(
                _noteId,
                id,
                _currentVisualOwner(),
                start,
                end,
                comment,
              ),
          onRemoveAnnotation: (id, annotation) async => ref
              .read(canvasRepositoryProvider)
              .removeSourceAnnotation(
                _noteId,
                id,
                annotation,
                _currentVisualOwner(),
              ),
          onRemoveSource: (id) async => ref
              .read(canvasRepositoryProvider)
              .removeReadingSource(_noteId, id, _currentVisualOwner()),
          onAddToStudy: (source, annotation) async {
            _currentVisualOwner();
            if (_studyContent.unavailable)
              throw StateError('Study content unavailable.');
            final text = annotation.studyText(source);
            if (_studyContent.sections.any((s) => s.text == text)) return;
            final name = 'Citation: ${source.draft.title}';
            final title = name.length <= StudyContent.maxTitle
                ? name
                : name.substring(0, StudyContent.maxTitle);
            final updated = StudyContent.create([
              ..._studyContent.sections,
              StudySection(title: title, text: text),
            ], _studyContent.subjects);
            if (!await _saveNote(force: true) || !mounted)
              throw StateError('Notebook could not be saved.');
            await ref
                .read(canvasRepositoryProvider)
                .saveStudyContent(_noteId, _currentVisualOwner(), updated);
            if (mounted) {
              setState(() => _studyContent = updated);
              ref.invalidate(savedNotesProvider);
            }
          },
        ),
      ),
    );
  }

  Future<void> _openConnections() async {
    if (!_loaded || _loadFailed) return;
    if (!await _saveNote(force: true) || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConnectedNotesScreen(
          noteId: _noteId,
          noteTitle: _title,
          onOpen: (id) async {
            if (!mounted) return;
            _currentVisualOwner();
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => CanvasScreen(noteId: id)),
            );
            if (mounted) ref.invalidate(savedNotesProvider);
          },
        ),
      ),
    );
  }

  Future<bool> _appendRecallCard(String? owner, CanvasFlashcard card) async {
    if (_currentVisualOwner() != owner ||
        !await _saveNote() ||
        !mounted ||
        _currentVisualOwner() != owner) {
      throw StateError('Notebook could not be saved or profile changed.');
    }
    // Suspend base-row autosaves until the appended deck is reflected in
    // memory, so delayed recognition cannot overwrite the new card.
    final settle = Completer<void>();
    _cardAppendInFlight = settle.future;
    try {
      final result = await ref.read(canvasRepositoryProvider)
          .appendExcerptCard(_noteId, owner, card);
      if (mounted) {
        setState(() => _flashcards
          ..clear()
          ..addAll(result.cards));
        ref.invalidate(savedNotesProvider);
        ref.invalidate(revisionOverviewProvider);
      }
      return result.added;
    } finally {
      _cardAppendInFlight = null;
      settle.complete();
    }
  }

  Future<void> _openStudyContent() async {
    if (!_loaded || _loadFailed) return;
    final openingOwner = _currentVisualOwner();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyContentScreen(
          noteTitle: _title,
          initial: _studyContent,
          onSave: (content) async {
            if (_currentVisualOwner() != openingOwner ||
                !await _saveNote(force: true) ||
                !mounted ||
                _currentVisualOwner() != openingOwner) {
              throw StateError('Notebook could not be saved.');
            }
            final owner = _currentVisualOwner();
            await ref
                .read(canvasRepositoryProvider)
                .saveStudyContent(_noteId, owner, content);
            if (mounted) {
              setState(() => _studyContent = content);
              ref.invalidate(savedNotesProvider);
            }
          },
          onRecall: (title, excerpt) async {
            if (!mounted || _currentVisualOwner() != openingOwner) {
              throw StateError('Notebook profile changed.');
            }
            final auth = ref.read(authUserProvider).asData;
            if (auth == null || auth.value?.id != openingOwner) {
              throw StateError('Notebook profile unavailable.');
            }
            final status = await Navigator.of(context).push<String>(
              MaterialPageRoute(builder: (_) => RecallExcerptScreen(
                excerpt: excerpt,
                sectionTitle: title,
                owner: openingOwner,
                onSave: (card) => _appendRecallCard(openingOwner, card),
              )),
            );
            if (mounted && status != null && _currentVisualOwner() == openingOwner) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status)));
            }
          },
          onExport: (content) async {
            if (!mounted || _currentVisualOwner() != openingOwner) {
              throw StateError('Notebook profile changed.');
            }
            final auth = ref.read(authUserProvider).asData;
            if (auth == null || auth.value?.id != openingOwner) {
              throw StateError('Notebook profile unavailable.');
            }
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => NotebookTextExportScreen(
                noteTitle: _title,
                content: content,
                owner: openingOwner,
              )),
            );
          },
          onVisualize: (text) async {
            if (!mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TextVisualizationScreen(
                  initialText: text,
                  onSaveFormula: _saveFormulaSnapshot,
                  onSaveVector: _saveVectorSnapshot,
                  onSaveChemistry: _saveChemistrySnapshot,
                  onSaveExperiment: _saveExperimentSnapshot,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openStudyCards() async {
    if (!_loaded || _loadFailed) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyCardsScreen(
          noteTitle: _title,
          cards: List.unmodifiable(_flashcards),
          recognizedText: _recognitionResult ?? '',
          onReview: (card, rating) async {
            final owner = _currentVisualOwner();
            await ref
                .read(canvasRepositoryProvider)
                .recordCardReview(
                  _noteId,
                  owner,
                  card,
                  rating,
                  ref.read(reviewClockProvider)(),
                );
            if (mounted) ref.invalidate(revisionOverviewProvider);
          },
          onSave: (cards) async {
            if (!mounted) return false;
            setState(() {
              _flashcards
                ..clear()
                ..addAll(cards);
            });
            _markDirty();
            return _saveNote(force: true);
          },
        ),
      ),
    );
  }

  void _sendSketchToCad() => _startRegionSelection(recognition: false);

  void _startRegionSelection({required bool recognition}) {
    if (_strokes.isEmpty || !_loaded || _loadFailed) return;
    setState(() {
      _paintRevision++;
      _isSelectingCadRegion = true;
      _selectionForRecognition = recognition;
      _selectionOwner = _activeOwner();
      _selectionGeneration++;
      _selectedRecognitionBusy = false;
      _selectedRecognitionFailed = false;
      _selectedRecognitionError = null;
      _selectedModelSetupNeeded = false;
      _selectedModelDownloading = false;
      _cadSelectionStart = null;
      _cadSelectionRect = null;
    });
  }

  void _cancelCadSelection() {
    setState(() {
      _paintRevision++;
      _resetRegionSelectionState();
    });
  }

  // Invalidate even failed or pending selection requests when ink is edited.
  void _resetRegionSelectionState() {
    _isSelectingCadRegion = false;
    _selectionForRecognition = false;
    _selectionOwner = null;
    _selectionGeneration++;
    _selectedRecognitionBusy = false;
    _selectedRecognitionFailed = false;
    _selectedRecognitionError = null;
    _selectedModelSetupNeeded = false;
    _selectedModelDownloading = false;
    _cadSelectionStart = null;
    _cadSelectionRect = null;
  }

  InkRegionCapture? _captureSelectedInk() {
    final region = _cadSelectionRect;
    if (!_selectionForRecognition ||
        region == null ||
        _selectedRecognitionBusy ||
        _cadSelectionStart != null) return null;
    if (_activeOwner() != _selectionOwner) {
      _cancelCadSelection();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile changed. Select the handwriting again.')),
      );
      return null;
    }
    final selection = InkRegionSelection.fromStrokes(
      region,
      _strokes.map((stroke) => stroke.points),
    );
    if (selection.hasCrossingStroke || selection.indices.isEmpty) {
      setState(() {
        _selectedRecognitionFailed = false;
        _selectedRecognitionError = selection.hasCrossingStroke
            ? 'Enlarge the region to include whole strokes.'
            : 'Select a region containing handwriting.';
      });
      return null;
    }
    try {
      return _notebookInkCapture(selection.indices.map((i) => _strokes[i]));
    } on FormatException catch (error) {
      setState(() {
        _selectedRecognitionFailed = false;
        _selectedRecognitionError = error.message;
      });
      return null;
    }
  }

  InkRegionCapture _notebookInkCapture(Iterable<PenStroke> strokes) =>
      InkRegionCapture.notebook(strokes.map(
        (stroke) => List.generate(
          stroke.points.length,
          (i) => InkSample(stroke.points[i].dx, stroke.points[i].dy, stroke.timestamps[i]),
          growable: false,
        ),
      ));

  Future<void> _typeSelectedRegion() async {
    final capture = _captureSelectedInk();
    if (capture == null) return;
    _cancelCadSelection();
    await _openVisualizationText('', const [], inkReference: capture);
  }

  Future<void> _recognizeSelectedRegion({
    bool setup = false,
    bool mathSymbols = false,
    bool googleImageText = false,
    bool expandedMath = true,
  }) async {
    final capture = _captureSelectedInk();
    if (capture == null) return;
    final owner = _currentVisualOwner();
    final generation = ++_selectionGeneration;
    final revision = _paintRevision;
    setState(() {
      _selectedRecognitionBusy = true;
      _selectedRecognitionFailed = false;
      _selectedRecognitionError = null;
      _selectedModelSetupNeeded = false;
      _selectedModelDownloading = false;
    });
    RecognitionResult result;
    try {
      final service = ref.read(modelServiceProvider);
      if (setup) {
        setState(() => _selectedModelDownloading = true);
        final ready = await service.load();
        if (!mounted || generation != _selectionGeneration) return;
        if (_activeOwner() != owner || _paintRevision != revision ||
            ModalRoute.of(context)?.isCurrent != true || _leaving) {
          _cancelCadSelection();
          return;
        }
        if (!ready) {
          setState(() {
            _selectedRecognitionBusy = false;
            _selectedModelDownloading = false;
            _selectedRecognitionFailed = true;
            _selectedModelSetupNeeded = true;
            _selectedRecognitionError = 'Download failed. Connect to Wi-Fi and try again.';
          });
          return;
        }
        setState(() => _selectedModelDownloading = false);
      }
      if (googleImageText) {
        result = await service.recognizeImageText(
          capture.strokes,
          writingWidth: capture.writingArea.width,
          writingHeight: capture.writingArea.height,
        );
      } else if (mathSymbols) {
        result = await service.recognizeMathSymbols(
          capture.strokes,
          expanded: expandedMath,
          writingWidth: capture.writingArea.width,
          writingHeight: capture.writingArea.height,
        );
      } else {
        result = await service.recognizeContent(
          capture.strokes,
          writingWidth: capture.writingArea.width,
          writingHeight: capture.writingArea.height,
        );
      }
    } catch (_) {
      result = const RecognitionResult.failure(
        'Handwriting recognition failed. Try again.',
      );
    }
    if (!mounted || generation != _selectionGeneration) return;
    if (_activeOwner() != owner ||
        _paintRevision != revision ||
        ModalRoute.of(context)?.isCurrent != true ||
        _leaving) {
      _cancelCadSelection();
      return;
    }
    if (result.error != null || result.text.trim().isEmpty) {
      setState(() {
        _selectedRecognitionBusy = false;
        _selectedRecognitionFailed = true;
        _selectedRecognitionError = result.error ?? 'No handwriting was recognized.';
        _selectedModelSetupNeeded = result.needsModelSetup || _selectedModelDownloading;
        _selectedModelDownloading = false;
      });
      return;
    }
    _cancelCadSelection();
    // The displayed reference is the exact input to the local recognizer;
    // the selected transcript never replaces the original note.
    await _openVisualizationText(
      result.text,
      result.alternatives,
      recognitionSource: result.source,
      recognitionAlternativeSources: result.alternativeSources,
      inkReference: capture,
    );
  }

  Future<void> _useSelectedCadRegion() async {
    final region = _cadSelectionRect;
    if (region == null) return;
    final containsInk = _strokes.any(
      (stroke) => _strokeTouchesRegion(stroke, region),
    );
    if (!containsInk) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a region containing ink.')),
      );
      return;
    }
    try {
      final capture = ref.read(cadInkImageCaptureProvider);
      final sketch =
          await (capture?.call(region) ?? _captureInkPng(cropRect: region));
      if (!mounted) return;
      await Navigator.of(context).pushNamed('/cad', arguments: sketch);
      if (mounted) _cancelCadSelection();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not capture the canvas sketch: $error')),
      );
    }
  }

  bool _strokeTouchesRegion(PenStroke stroke, Rect region) {
    final expanded = region.inflate(stroke.strokeWidth);
    if (stroke.points.any(expanded.contains)) return true;
    for (var index = 1; index < stroke.points.length; index++) {
      if (Rect.fromPoints(
        stroke.points[index - 1],
        stroke.points[index],
      ).overlaps(expanded)) {
        return true;
      }
    }
    return false;
  }

  void _showGraphDialog() {
    final spots = _plotSpots;
    if (spots == null || spots.isEmpty) return;
    final desmosApiKey = dotenv.env['DESMOS_API_KEY']?.trim() ?? '';
    showDialog(
      context: context,
      builder: (dialogContext) => desmosApiKey.isEmpty
          ? AlertDialog(
              title: const Text('Graph Visualization'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: math.min(
                      200.0,
                      MediaQuery.sizeOf(dialogContext).height * 0.32,
                    ),
                    child: _staticGraph(spots, dialogContext),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Provide the public DESMOS_API_KEY build setting to enable '
                    'interactive graphing. This offline graph remains available '
                    'without it.',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            )
          : Dialog(
              child: SizedBox(
                width: math.min(
                  900.0,
                  math.max(0.0, MediaQuery.sizeOf(dialogContext).width - 32),
                ),
                height: math.min(
                  620.0,
                  math.max(0.0, MediaQuery.sizeOf(dialogContext).height - 32),
                ),
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Interactive graph'),
                      subtitle: Text('y = ${_plotExpression ?? ''}'),
                      trailing: IconButton(
                        tooltip: 'Close graph',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                    Expanded(
                      child: _DesmosGraphView(
                        apiKey: desmosApiKey,
                        expression: _plotExpression ?? '',
                        spots: spots,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _guardedExit(Widget child) => PopScope<Object?>(
    canPop: !_dirty || _loadFailed,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop || !_dirty || _leaving) return;
      _leaving = true;
      try {
        final saved = await _saveNote(force: true);
        if (saved && mounted && !_dirty) Navigator.of(context).pop();
      } finally {
        _leaving = false;
      }
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final canUseCad = ref.watch(subscriptionStatusProvider).isPro;
    final supportsNativeHandwriting =
        PlatformCapabilities.current().nativeDigitalInk;
    final supportsImageTextOcr =
        ref.watch(modelServiceProvider).supportsImageTextOcr;
    final cloudAuthConfigured = ref.watch(authServiceProvider).isConfigured;
    final auth = ref.watch(authUserProvider);
    final cloudSessionReady =
        cloudAuthConfigured && auth.asData?.value != null;
    final canSolveEquation =
        canUseCad &&
        cloudSessionReady &&
        ref.watch(mathSolverServiceProvider).isConfigured;
    final canGenerateCloudCad =
        canUseCad &&
        cloudSessionReady &&
        ref.watch(cadApiClientProvider).isConfigured;
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final styleBar = _StyleBar(
      expanded: _styleToolsExpanded,
      penSelected: _mode == ToolMode.pen,
      eraserSelected: _mode == ToolMode.eraser,
      onToggleExpanded: () =>
          setState(() => _styleToolsExpanded = !_styleToolsExpanded),
      color: _currentColor,
      width: _strokeWidth,
      brushType: _brushType,
      opacity: _opacity,
      showGrid: _showGrid,
      lightPaper: _lightPaper,
      panAction: _modeBtn(Icons.open_with, ToolMode.pan),
      onTogglePaper: _togglePaperMode,
      onToggleGrid: () => setState(() => _showGrid = !_showGrid),
      canUndo: _undoHistory.isNotEmpty && _loaded && !_loadFailed,
      canRedo: _redoHistory.isNotEmpty && _loaded && !_loadFailed,
      onColorChanged: (c) => setState(() => _currentColor = c),
      onWidthChanged: (w) => setState(() => _strokeWidth = w),
      onOpacityChanged: (opacity) => setState(() => _opacity = opacity),
      onUndo: _undoStrokeEdit,
      onRedo: _redoStrokeEdit,
      onBrushChanged: (brush) => setState(() {
        _brushType = brush;
        _mode = brush == BrushType.eraser ? ToolMode.eraser : ToolMode.pen;
      }),
      onClear: _loadFailed ? () {} : _confirmClear,
    );
    if (_ownerUserId != null && auth.asData?.value?.id != _ownerUserId) {
      return _guardedExit(
        Scaffold(
          appBar: AppBar(title: const Text('Notebook unavailable')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'This notebook belongs to a different profile. Sign back in to view it.',
                  ),
                  if (_dirty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Unsaved edits are still held for the original notebook. Save before leaving.',
                    ),
                    if (_saveError != null)
                      const Text(
                        'Save could not complete. Retry to protect your work.',
                      ),
                    FilledButton(
                      onPressed: _saving ? null : () => _saveNote(force: true),
                      child: Text(_saving ? 'Saving…' : 'Retry save'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }
    return _guardedExit(
      Scaffold(
        appBar: AppBar(
          title: GestureDetector(
            onTap: _renameNote,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  _saveError ??
                      (_saving
                          ? 'Saving…'
                          : (_dirty ? 'Unsaved changes' : 'Saved')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: 'Save note',
              onPressed: _loaded && !_loadFailed && !_saving
                  ? () => _saveNote(force: true)
                  : null,
            ),
            if (phoneLayout)
              PopupMenuButton<_CanvasAppBarAction>(
                key: const ValueKey('canvas-more-actions'),
                tooltip: 'More note actions',
                onSelected: (action) {
                  switch (action) {
                    case _CanvasAppBarAction.recognizeHandwriting:
                      _analyze();
                      break;
                    case _CanvasAppBarAction.googleImageText:
                      _analyze(googleImageTextOnly: true);
                      break;
                    case _CanvasAppBarAction.openGraph:
                      _showGraphDialog();
                      break;
                    case _CanvasAppBarAction.experimentalMathOcr:
                      _recognizeMathOffline(experimentalModel: true);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _CanvasAppBarAction.recognizeHandwriting,
                    enabled: !_isAnalyzing,
                    child: const Row(
                      children: [
                        Icon(Icons.auto_awesome),
                        SizedBox(width: 12),
                        Text('Recognize handwriting'),
                      ],
                    ),
                  ),
                  if (supportsImageTextOcr && _strokes.isNotEmpty)
                    const PopupMenuItem(
                      value: _CanvasAppBarAction.googleImageText,
                      child: Row(
                        children: const [
                          Icon(Icons.document_scanner_outlined),
                          SizedBox(width: 12),
                          Text('Google image OCR'),
                        ],
                      ),
                    ),
                  PopupMenuItem(
                    value: _CanvasAppBarAction.experimentalMathOcr,
                    enabled: !_isMathOcrBusy && _strokes.isNotEmpty,
                    child: const Row(
                      children: [
                        Icon(Icons.science_outlined),
                        SizedBox(width: 12),
                        Text('Try compact math OCR'),
                      ],
                    ),
                  ),
                  if (_plotSpots != null)
                    const PopupMenuItem(
                      value: _CanvasAppBarAction.openGraph,
                      child: Row(
                        children: const [
                          Icon(Icons.show_chart),
                          SizedBox(width: 12),
                          Text('Open graph'),
                        ],
                      ),
                    ),
                ],
              )
            else ...[
              IconButton(
                icon: _isAnalyzing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                tooltip: 'Recognize handwriting',
                onPressed: _isAnalyzing ? null : _analyze,
              ),
              if (supportsImageTextOcr && _strokes.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.document_scanner_outlined),
                  tooltip: 'Read writing with Google image OCR',
                  onPressed: _isAnalyzing
                      ? null
                      : () => _analyze(googleImageTextOnly: true),
                ),
              if (_plotSpots != null)
                IconButton(
                  icon: const Icon(Icons.show_chart),
                  tooltip: 'Open graph',
                  onPressed: _showGraphDialog,
                ),
              PopupMenuButton<_CanvasAppBarAction>(
                tooltip: 'Experimental OCR',
                onSelected: (action) {
                  if (action == _CanvasAppBarAction.experimentalMathOcr) {
                    _recognizeMathOffline(experimentalModel: true);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _CanvasAppBarAction.experimentalMathOcr,
                    enabled: !_isMathOcrBusy && _strokes.isNotEmpty,
                    child: const Row(
                      children: [
                        Icon(Icons.science_outlined),
                        SizedBox(width: 12),
                        Text('Try compact math OCR'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        body: CallbackShortcuts(
          bindings: _canvasKeyboardShortcuts,
          child: Focus(
            autofocus: true,
            child: Column(
          children: [
            if (!phoneLayout) ...[
              styleBar,
              const Divider(height: 1),
            ],
            if (_loadFailed)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'This note could not be loaded. Canvas edits are disabled to protect saved data.',
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewportSize = constraints.biggest;
                  if (!_canvasCentered) {
                    _canvasCentered = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _transformController.value = Matrix4.translationValues(
                        (constraints.maxWidth - _boardSize) / 2,
                        (constraints.maxHeight - _boardSize) / 2,
                        0,
                      );
                    });
                  }
                  return Stack(
                    children: [
                      if (phoneLayout)
                        Positioned(
                          top: 8,
                          left: 8,
                          right: 8,
                          child: Material(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHigh
                                .withValues(alpha: .96),
                            elevation: 3,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: styleBar,
                          ),
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            key: const ValueKey('committed-ink-layer'),
                            child: CustomPaint(
                              painter: StrokePainter(
                                strokes: _strokes,
                                currentPoints: const [],
                                diagrams: _diagrams,
                                diagramImages: _diagramImages,
                                spatialIndex: _strokeIndex,
                                paintRevision: _committedPaintRevision,
                                viewportController: _transformController,
                                boardSize: const Size(_boardSize, _boardSize),
                                repaint: _transformController,
                                drawGrid: _showGrid,
                                backgroundColor: _lightPaper
                                    ? const Color(0xFFF6F8FC)
                                    : AppTheme.canvasBackground,
                                adaptInkForLightPaper: _lightPaper,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            key: const ValueKey('active-ink-layer'),
                            child: CustomPaint(
                              painter: StrokePainter(
                                strokes: const [],
                                currentPoints: _currentPoints,
                                currentPressures: _currentPressures,
                                selectionRect: _cadSelectionRect,
                                paintRevision: _paintRevision,
                                viewportController: _transformController,
                                boardSize: const Size(_boardSize, _boardSize),
                                repaint: _activeLayerRepaint,
                                currentColor: _currentColor,
                                currentStrokeWidth: _strokeWidth,
                                currentBrushType: _brushType,
                                currentOpacity: _activeOpacity,
                                drawGrid: false,
                                drawBackground: false,
                                adaptInkForLightPaper: _lightPaper,
                              ),
                            ),
                          ),
                        ),
                      ),
                      InteractiveViewer(
                        transformationController: _transformController,
                        constrained: false,
                        panEnabled:
                            _mode == ToolMode.pan &&
                            !_isSelectingCadRegion &&
                            _cadSelectionRect == null,
                        scaleEnabled:
                            !_isSelectingCadRegion && _cadSelectionRect == null,
                        boundaryMargin: const EdgeInsets.all(_boardSize * 2),
                        minScale: 0.2,
                        maxScale: 5,
                        child: GestureDetector(
                          dragStartBehavior: _selectionForRecognition
                              ? DragStartBehavior.down
                              : DragStartBehavior.start,
                          onTapUp:
                              _loaded &&
                                  !_loadFailed &&
                                  _mode == ToolMode.pen &&
                                  !_isSelectingCadRegion &&
                                  _cadSelectionRect == null
                              ? _onPenTapUp
                              : null,
                          onPanStart: _loaded && !_loadFailed
                              ? _onPanStart
                              : null,
                          onPanUpdate: _loaded && !_loadFailed
                              ? _onPanUpdate
                              : null,
                          onPanEnd: _loaded && !_loadFailed ? _onPanEnd : null,
                          onPanCancel: _discardProvisionalInk,
                          child: Listener(
                            onPointerDown: _onInkPointerDown,
                            onPointerMove: _updatePointerPressure,
                            onPointerUp: _onInkPointerUp,
                            onPointerCancel: _onInkPointerCancel,
                            child: const SizedBox(
                              width: _boardSize,
                              height: _boardSize,
                              child: ColoredBox(color: Colors.transparent),
                            ),
                          ),
                        ),
                      ),
                      if (_isSelectingCadRegion || _cadSelectionRect != null)
                        Positioned(
                          top: _selectionForRecognition ? null : 0,
                          bottom: _selectionForRecognition ? 0 : null,
                          left: 0,
                          right: 0,
                          child: Material(
                            color: const Color(0xEE0F172A),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _selectionForRecognition
                                        ? (_selectedRecognitionBusy
                                            ? (_selectedModelDownloading ? 'Downloading handwriting model on Wi-Fi…' : 'Recognizing selected handwriting locally…')
                                            : _cadSelectionRect == null
                                                ? 'Draw a rectangle around one handwritten equation.'
                                                : supportsNativeHandwriting
                                                ? 'Selected ink · choose maths or handwriting recognition.'
                                                : 'Selected ink · use local maths OCR or type the text.')
                                        : _cadSelectionRect == null
                                            ? 'Draw a rectangle around the sketch area to send to CAD.'
                                            : 'Selected area is ready to send to CAD.',
                                  ),
                                  if (_selectionForRecognition && _cadSelectionRect != null && !_selectedRecognitionBusy && _selectedRecognitionError == null)
                                    Text(
                                      supportsNativeHandwriting
                                          ? 'Choose Basic maths for simple symbols, Expanded OCR for Latin letters, or handwriting recognition. Review uncertain results.'
                                          : 'Handwriting-to-text is unavailable here. Basic and Expanded maths OCR run locally; you can also type instead.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  if (_selectionForRecognition &&
                                      _cadSelectionRect != null &&
                                      supportsImageTextOcr &&
                                      supportsNativeHandwriting)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 2),
                                      child: Text(
                                        'For handwriting, Recognize selection uses pen strokes with Google Digital Ink when set up. Image OCR may misread handwriting or math.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  if (_selectedRecognitionError != null)
                                    Text(_selectedRecognitionError!, key: const ValueKey('selected-ink-error')),
                                  Wrap(
                                    alignment: WrapAlignment.end,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    children: [
                                      TextButton(
                                        onPressed: _cancelCadSelection,
                                        child: const Text('Cancel'),
                                      ),
                                      if (_selectionForRecognition && _cadSelectionRect != null)
                                        OutlinedButton(
                                          key: const ValueKey('type-selected-ink'),
                                          onPressed: _selectedRecognitionBusy ||
                                                  _cadSelectionStart != null
                                              ? null
                                              : _typeSelectedRegion,
                                          child: const Text('Type instead'),
                                        ),
                                      if (_selectionForRecognition &&
                                          _cadSelectionRect != null &&
                                          supportsImageTextOcr)
                                        OutlinedButton.icon(
                                          key: const ValueKey('google-image-ocr'),
                                          onPressed: _selectedRecognitionBusy ||
                                                  _cadSelectionStart != null
                                              ? null
                                              : () => _recognizeSelectedRegion(
                                                  googleImageText: true,
                                                ),
                                          icon: const Icon(
                                            Icons.document_scanner_outlined,
                                            size: 18,
                                          ),
                                          label: const Text('Google image OCR'),
                                        ),
                                      if (_selectionForRecognition && _cadSelectionRect != null)
                                        PopupMenuButton<bool>(
                                          key: const ValueKey('recognize-math-symbols'),
                                          tooltip: 'Choose math OCR mode',
                                          enabled: !_selectedRecognitionBusy && _cadSelectionStart == null,
                                          onSelected: (expanded) => _recognizeSelectedRegion(
                                            mathSymbols: true, expandedMath: expanded,
                                          ),
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(value: true, child: Text('Expanded OCR (beta)')),
                                            PopupMenuItem(value: false, child: Text('Basic maths')),
                                          ],
                                          child: const Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                                              Icon(Icons.calculate_outlined, size: 20),
                                              SizedBox(width: 5),
                                              Text('Math OCR'),
                                              Icon(Icons.expand_more),
                                            ]),
                                          ),
                                        ),
                                      if (_selectionForRecognition && _selectedModelSetupNeeded && !_selectedRecognitionBusy)
                                        FilledButton(
                                          key: const ValueKey('setup-selected-ink'),
                                          onPressed: () => _recognizeSelectedRegion(setup: true),
                                          child: const Text('Set up handwriting'),
                                        ),
                                      if (_cadSelectionRect != null &&
                                          !_selectedModelSetupNeeded &&
                                          (!_selectionForRecognition ||
                                              supportsNativeHandwriting ||
                                              supportsImageTextOcr))
                                        FilledButton(
                                          onPressed: _selectedRecognitionBusy ||
                                                  _cadSelectionStart != null
                                              ? null
                                              : _selectionForRecognition
                                                  ? _recognizeSelectedRegion
                                                  : _useSelectedCadRegion,
                                          child: Text(_selectionForRecognition
                                              ? (_selectedRecognitionFailed
                                                  ? 'Retry recognition'
                                                  : 'Recognize selection')
                                              : 'Use region'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (_smartVisual case final preview?
                when preview.revision == _committedPaintRevision &&
                    preview.owner == auth.asData?.value?.id &&
                    auth.asData != null &&
                    !_isSelectingCadRegion && _cadSelectionRect == null &&
                    !_studyTrayExpanded && _loaded && !_loadFailed)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .38,
                ),
                child: SmartVisualCard(
                  key: ObjectKey(preview.model),
                  source: preview.source,
                  model: preview.model,
                  onClose: () => setState(() => _smartVisual = null),
                  onExplore: (snapshot) {
                    if (_activeOwner() != preview.owner ||
                        _committedPaintRevision != preview.revision) return;
                    _pushVisualRoute(MaterialPageRoute<void>(
                      builder: (_) => FormulaVisualizationScreen(
                        model: snapshot.model,
                        source: snapshot.source,
                        initialSnapshot: snapshot,
                        onSave: (value) {
                          if (_activeOwner() != preview.owner) {
                            throw StateError('Notebook profile changed.');
                          }
                          return _saveFormulaSnapshot(value);
                        },
                        onSaveExperiment: (value) {
                          if (_activeOwner() != preview.owner) {
                            throw StateError('Notebook profile changed.');
                          }
                          return _saveExperimentSnapshot(value);
                        },
                      ),
                    ));
                  },
                ),
              ),
            if (!_isSelectingCadRegion &&
                _cadSelectionRect == null &&
                _loaded &&
                !_loadFailed)
              Material(
                color: AppTheme.surfaceVariant,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LayoutBuilder(
                      builder: (context, _) {
                        void toggle() => setState(
                          () => _studyTrayExpanded = !_studyTrayExpanded,
                        );
                        final title = _strokes.isNotEmpty
                            ? FilledButton.icon(
                                key: const ValueKey('recognize-selected-ink'),
                                onPressed: () =>
                                    _startRegionSelection(recognition: true),
                                icon: const Icon(Icons.select_all, size: 18),
                                label: const Text('Scan ink'),
                              )
                            : Text(
                                'Study tools',
                                style: Theme.of(context).textTheme.titleMedium,
                              );
                        final compact =
                            MediaQuery.sizeOf(context).shortestSide < 600 ||
                            MediaQuery.textScalerOf(context).scale(14) > 20;
                        if (compact) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                            child: Row(
                              children: [
                                if (_strokes.isNotEmpty)
                                  Expanded(
                                    child: FilledButton.icon(
                                      key: const ValueKey(
                                        'recognize-selected-ink',
                                      ),
                                      onPressed: () =>
                                          _startRegionSelection(recognition: true),
                                      icon: const Icon(
                                        Icons.select_all,
                                        size: 18,
                                      ),
                                      label: const Text('Scan ink'),
                                    ),
                                  )
                                else
                                  const Expanded(
                                    child: Text(
                                      'Study tools',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  key: const ValueKey('type-equation'),
                                  tooltip: _typeEquationTooltip,
                                  icon: const Icon(Icons.keyboard_outlined),
                                  onPressed: _typeEquation,
                                ),
                                PopupMenuButton<_CanvasStudyAction>(
                                  key: const ValueKey('study-actions-menu'),
                                  tooltip: 'More study actions',
                                  onSelected: (action) {
                                    switch (action) {
                                      case _CanvasStudyAction
                                            .recognizeEquationOffline:
                                        _recognizeMathOffline();
                                        break;
                                      case _CanvasStudyAction.experimentalMathOcr:
                                        _recognizeMathOffline(
                                          experimentalModel: true,
                                        );
                                        break;
                                      case _CanvasStudyAction.studyCards:
                                        _openStudyCards();
                                        break;
                                      case _CanvasStudyAction
                                            .savedVisualizations:
                                        _openVisualStudyLibrary();
                                        break;
                                      case _CanvasStudyAction
                                            .visualizeRecognizedText:
                                        _openVisualization();
                                        break;
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    if (_strokes.isNotEmpty)
                                      PopupMenuItem(
                                        value: _CanvasStudyAction
                                            .recognizeEquationOffline,
                                        enabled: !_isMathOcrBusy,
                                        child: const Row(
                                          children: [
                                            Icon(Icons.calculate_outlined),
                                            SizedBox(width: 12),
                                            Text('Recognize equation offline'),
                                          ],
                                        ),
                                      ),
                                    if (_strokes.isNotEmpty)
                                      PopupMenuItem(
                                        value: _CanvasStudyAction.experimentalMathOcr,
                                        enabled: !_isMathOcrBusy,
                                        child: const Row(
                                          children: [
                                            Icon(Icons.science_outlined),
                                            SizedBox(width: 12),
                                            Text(
                                              'Try compact math OCR',
                                            ),
                                          ],
                                        ),
                                      ),
                                    const PopupMenuItem(
                                      value: _CanvasStudyAction.studyCards,
                                      child: Row(
                                        children: [
                                          Icon(Icons.style_outlined),
                                          SizedBox(width: 12),
                                          Text('Study cards'),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: _CanvasStudyAction
                                          .savedVisualizations,
                                      child: Row(
                                        children: [
                                          Icon(Icons.bookmarks_outlined),
                                          SizedBox(width: 12),
                                          Text('Saved visualizations'),
                                        ],
                                      ),
                                    ),
                                    if ((_recognitionResult ?? '')
                                        .trim()
                                        .isNotEmpty)
                                      const PopupMenuItem(
                                        value: _CanvasStudyAction
                                            .visualizeRecognizedText,
                                        child: Row(
                                          children: [
                                            Icon(Icons.auto_graph),
                                            SizedBox(width: 12),
                                            Text('Visualize recognized text'),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                IconButton(
                                  key: const ValueKey('study-tray-toggle'),
                                  tooltip: _studyTrayExpanded
                                      ? 'Collapse study tools'
                                      : 'Expand study tools',
                                  icon: Icon(
                                    _studyTrayExpanded
                                        ? Icons.expand_more
                                        : Icons.expand_less,
                                  ),
                                  onPressed: toggle,
                                ),
                              ],
                            ),
                          );
                        }
                        final actions = <Widget>[
                          IconButton(
                            key: const ValueKey('type-equation'),
                            tooltip: _typeEquationTooltip,
                            icon: const Icon(Icons.keyboard_outlined),
                            onPressed: _typeEquation,
                          ),
                          if (_strokes.isNotEmpty)
                            IconButton(
                              key: const ValueKey('recognize-equation-offline'),
                              tooltip: 'Recognize equation offline',
                              icon: _isMathOcrBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.calculate_outlined),
                              onPressed: _isMathOcrBusy
                                  ? null
                                  : _recognizeMathOffline,
                            ),
                          IconButton(
                            tooltip: 'Study cards',
                            icon: const Icon(Icons.style_outlined),
                            onPressed: _openStudyCards,
                          ),
                          IconButton(
                            tooltip: 'Saved visualizations',
                            icon: const Icon(Icons.bookmarks_outlined),
                            onPressed: _openVisualStudyLibrary,
                          ),
                          if ((_recognitionResult ?? '').trim().isNotEmpty)
                            IconButton(
                              tooltip: 'Visualize recognized text',
                              icon: const Icon(Icons.auto_graph),
                              onPressed: _openVisualization,
                            ),
                          if (compact || _strokes.isNotEmpty)
                            IconButton(
                              key: const ValueKey('study-tray-toggle'),
                              tooltip: _studyTrayExpanded
                                  ? 'Collapse study tools'
                                  : 'Expand study tools',
                              icon: Icon(_studyTrayExpanded ? Icons.expand_more : Icons.expand_less),
                              onPressed: toggle,
                            )
                          else
                            TextButton(
                              key: const ValueKey('study-tray-toggle'),
                              onPressed: toggle,
                              child: Text(_studyTrayExpanded ? 'Collapse' : 'Expand'),
                            ),
                        ];
                        if (_strokes.isNotEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [title, ...actions],
                            ),
                          );
                        }
                        return Row(
                          children: [
                            const SizedBox(width: 16),
                            Expanded(child: title),
                            ...actions,
                          ],
                        );
                      },
                    ),
                    if (!_studyTrayExpanded && (_recognitionResult ?? '').trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.text_fields, size: 16, color: AppTheme.muted),
                                const SizedBox(width: 8),
                                Expanded(child: Text(
                                  _recognitionResult!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppTheme.muted),
                                )),
                              ],
                            ),
                            if (_recognitionSource != null)
                              Padding(
                                padding: const EdgeInsets.only(left: 24, top: 2),
                                child: Text(
                                  _recognitionSource!,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (_studyTrayExpanded)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.min(
                            260,
                            MediaQuery.sizeOf(context).height * .30,
                          ),
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              ListTile(
                                key: const ValueKey('open-study-content'),
                                leading: const Icon(Icons.edit_note),
                                title: const Text('Typed notes & subjects'),
                                subtitle: Text(
                                  _studyContent.unavailable
                                      ? 'Saved study content unavailable'
                                      : '${_studyContent.sections.length} sections · ${_studyContent.subjects.length} subjects',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _openStudyContent,
                              ),
                              ListTile(
                                key: const ValueKey('open-reading-sources'),
                                leading: const Icon(Icons.menu_book_outlined),
                                title: const Text('Reading sources'),
                                subtitle: const Text(
                                  'Original text and line citations',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _openReadingSources,
                              ),
                              ListTile(
                                key: const ValueKey('open-connected-notes'),
                                leading: const Icon(Icons.link),
                                title: const Text('Connected notes'),
                                subtitle: const Text(
                                  'Connect concepts across notebooks',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _openConnections,
                              ),
                              if (_recognitionError != null)
                                ListTile(
                                  key: const ValueKey('recognition-error'),
                                  leading: const Icon(Icons.info_outline),
                                  title: const Text('Handwriting unavailable'),
                                  subtitle: Text(_recognitionError!),
                                  trailing: IconButton(
                                    tooltip: 'Enter text manually',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: _openVisualization,
                                  ),
                                ),
                              if (_recognitionNeedsModelSetup)
                                ListTile(
                                  key: const ValueKey('setup-google-handwriting'),
                                  leading: const Icon(Icons.download_for_offline_outlined),
                                  title: const Text('Set up Google handwriting'),
                                  subtitle: Text(
                                    _recognitionResult == null
                                        ? 'Download once over Wi-Fi; recognition then runs offline.'
                                        : 'The text above is an image OCR candidate. Set up the stroke model for handwriting recognition.',
                                  ),
                                  trailing: _recognitionModelSetupBusy
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : TextButton(
                                          onPressed: _setupGoogleHandwritingModel,
                                          child: const Text('Set up'),
                                        ),
                                ),
                              if (_recognitionResult != null ||
                                  _plotSpots != null ||
                                  _strokes.isNotEmpty)
                                _ResultPanel(
                                  result: _recognitionResult,
                                  recognitionSource: _recognitionSource,
                                  alternatives: _recognitionAlternatives,
                                  alternativeSources:
                                      _recognitionAlternativeSources,
                                  onUseAlternative: _useRecognitionAlternative,
                                  onEditRecognitionText: _editRecognitionText,
                                  expression: _plotExpression,
                                  spots: _plotSpots,
                                  mathOcrResult: _mathOcrResult,
                                  mathOcrSource: _mathOcrSource,
                                  mathOcrBusy: _isMathOcrBusy,
                                  equationSolution: _equationSolution,
                                  solvingEquation: _isSolvingEquation,
                                  canUseMathOcr: _strokes.isNotEmpty,
                                  canSolveEquation: canSolveEquation,
                                  onMathOcr: _recognizeMathOffline,
                                  onVisualizeMathOcr: _openMathOcrVisualization,
                                  onSolveEquation: _solveEquation,
                                  onVisualize: _openVisualization,
                                  canGenerateCad:
                                      canGenerateCloudCad && _strokes.isNotEmpty,
                                  onGenerateCad: _sendSketchToCad,
                                ),
                              if (_detectedCompoundName != null && _compound == null)
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Text('Detected compound: ${_detectedCompoundName!}'),
                                        const Text('Online lookup sends only this shown term to PubChem, not the full note or ink.'),
                                        OutlinedButton.icon(
                                          key: const ValueKey('pubchem-lookup'),
                                          onPressed: _isCompoundLookupBusy ? null : _lookupDetectedCompound,
                                          icon: const Icon(Icons.public),
                                          label: Text(_isCompoundLookupBusy ? 'Looking up…' : 'Look up in PubChem · online'),
                                        ),
                                        if (_chemistryStatus != null)
                                          Text(_chemistryStatus!),
                                      ],
                                    ),
                                  ),
                                ),
                              if (_compound != null || (_chemistryStatus != null && _detectedCompoundName == null))
                                _MoleculePanel(
                                  compound: _compound,
                                  status: _chemistryStatus,
                                  canView3d: _compound != null,
                                  isAddingStructure: _isAddingMolecule,
                                  onAddStructure: _compound == null
                                      ? null
                                      : () => _insertMoleculeStructure(
                                          _compound!,
                                        ),
                                ),

                              if (_biologyTopic != null)
                                _BiologyPanel(
                                  topic: _biologyTopic!,
                                  onAdd: () =>
                                      _insertBiologyDiagram(_biologyTopic!),
                                ),

                              if (_biologyError != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    _biologyError!,
                                    style: const TextStyle(
                                      color: Colors.orangeAccent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
          ),
        ),
      ),
    );
  }

  Widget _modeBtn(IconData icon, ToolMode mode) {
    return IconButton(
      icon: Icon(
        icon,
        color: _mode == mode ? Theme.of(context).colorScheme.primary : null,
      ),
      tooltip: mode.name,
      onPressed: () {
        if (_mode != mode) unawaited(HapticFeedback.selectionClick());
        setState(() {
          _mode = mode;
          if (mode == ToolMode.pen) _brushType = BrushType.pen;
          if (mode == ToolMode.eraser) _brushType = BrushType.eraser;
        });
      },
    );
  }
}

// ─── Style bar ───────────────────────────────────────────────────────────────

class _StyleBar extends StatelessWidget {
  final bool expanded;
  final bool penSelected, eraserSelected;
  final VoidCallback onToggleExpanded;
  final Color color;
  final double width;
  final BrushType brushType;
  final double opacity;
  final bool showGrid;
  final bool lightPaper;
  final Widget panAction;
  final VoidCallback onTogglePaper;
  final VoidCallback onToggleGrid;
  final bool canUndo;
  final bool canRedo;
  final void Function(Color) onColorChanged;
  final void Function(double) onWidthChanged;
  final void Function(double) onOpacityChanged;
  final void Function(BrushType) onBrushChanged;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;
  const _StyleBar({
    required this.expanded,
    required this.penSelected,
    required this.eraserSelected,
    required this.onToggleExpanded,
    required this.color,
    required this.width,
    required this.brushType,
    required this.opacity,
    required this.showGrid,
    required this.lightPaper,
    required this.panAction,
    required this.onTogglePaper,
    required this.onToggleGrid,
    required this.canUndo,
    required this.canRedo,
    required this.onColorChanged,
    required this.onWidthChanged,
    required this.onOpacityChanged,
    required this.onBrushChanged,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF38BDF8),
      Color(0xFFA78BFA),
      Color(0xFF34D399),
      Color(0xFFFBBF24),
      Color(0xFFF87171),
      Colors.white,
    ];
    void choose(BrushType brush) {
      if (brush != brushType) unawaited(HapticFeedback.selectionClick());
      onBrushChanged(brush);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const ValueKey('quick-pen'),
                  tooltip: 'Pen',
                  isSelected: penSelected,
                  onPressed: () => choose(BrushType.pen),
                  icon: const Icon(Icons.edit_outlined),
                  selectedIcon: const Icon(Icons.edit),
                ),
                IconButton(
                  key: const ValueKey('quick-eraser'),
                  tooltip: 'Eraser',
                  isSelected: eraserSelected,
                  onPressed: () => choose(BrushType.eraser),
                  icon: const Icon(Icons.auto_fix_normal),
                ),
                IconButton(
                  icon: const Icon(Icons.undo),
                  tooltip: 'Undo stroke edit',
                  onPressed: canUndo ? onUndo : null,
                ),
                IconButton(
                  icon: const Icon(Icons.redo),
                  tooltip: 'Redo stroke edit',
                  onPressed: canRedo ? onRedo : null,
                ),
                panAction,
                IconButton(
                  key: const ValueKey('writing-options-toggle'),
                  tooltip: expanded ? 'Hide writing options' : 'More writing options',
                  icon: Icon(expanded ? Icons.expand_less : Icons.tune),
                  onPressed: onToggleExpanded,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final brush in BrushType.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _BrushTypeChip(
                        brushType: brush,
                        selected: brushType == brush,
                        onSelected: () => choose(brush),
                      ),
                    ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(showGrid ? Icons.grid_4x4 : Icons.grid_off),
                    tooltip: showGrid ? 'Hide canvas grid' : 'Show canvas grid',
                    onPressed: onToggleGrid,
                  ),
                  IconButton(
                    icon: Icon(lightPaper ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
                    tooltip: lightPaper ? 'Dark paper' : 'Light paper',
                    onPressed: onTogglePaper,
                  ),
                  const Text('Color:', style: TextStyle(fontSize: 13)),
                  const SizedBox(width: 8),
                  for (final c in colors)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _Dot(color: c, sel: color == c, onTap: () => onColorChanged(c)),
                    ),
                  const SizedBox(width: 16),
                  const Text('Width:', style: TextStyle(fontSize: 13)),
                  SizedBox(
                    width: 100,
                    child: Slider(key: const ValueKey('strokeWidthSlider'), value: width,
                      min: 0.5, max: 30, divisions: 59, onChanged: onWidthChanged),
                  ),
                  if (brushType == BrushType.watercolor || brushType == BrushType.airbrush) ...[
                    const Text('Opacity:', style: TextStyle(fontSize: 13)),
                    SizedBox(
                      width: 100,
                      child: Slider(key: const ValueKey('brushOpacitySlider'), value: opacity,
                        min: 0.1, max: 1, divisions: 9, onChanged: onOpacityChanged),
                    ),
                  ],
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: 'Clear canvas',
                    onPressed: onClear,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BrushTypeChip extends StatelessWidget {
  const _BrushTypeChip({
    required this.brushType,
    required this.selected,
    required this.onSelected,
  });

  final BrushType brushType;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final icon = switch (brushType) {
      BrushType.pen => Icons.edit,
      BrushType.pencil => Icons.create,
      BrushType.marker => Icons.border_color,
      BrushType.watercolor => Icons.brush,
      BrushType.airbrush => Icons.blur_on,
      BrushType.eraser => Icons.auto_fix_normal,
    };
    final label = brushType.name[0].toUpperCase() + brushType.name.substring(1);
    return Tooltip(
      message: label,
      child: ChoiceChip(
        avatar: Icon(icon, size: 16),
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final bool sel;
  final VoidCallback onTap;
  const _Dot({required this.color, required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: sel,
    label: 'Ink color ${switch (color.toARGB32()) {
      0xFF38BDF8 => 'Sky blue',
      0xFFA78BFA => 'Purple',
      0xFF34D399 => 'Green',
      0xFFFBBF24 => 'Amber',
      0xFFF87171 => 'Red',
      0xFFFFFFFF => 'White',
      _ => 'Custom',
    }}',
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
      width: 48,
      height: 48,
      child: Center(
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: sel
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              width: 2,
            ),
          ),
        ),
      ),
    ),
    ),
  );
}

// ─── Result panel ────────────────────────────────────────────────────────────

class _EditableRecognitionText extends StatefulWidget {
  const _EditableRecognitionText({
    required this.text,
    required this.onChanged,
  });

  final String text;
  final ValueChanged<String> onChanged;

  @override
  State<_EditableRecognitionText> createState() =>
      _EditableRecognitionTextState();
}

class _EditableRecognitionTextState extends State<_EditableRecognitionText> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.text);
  }

  @override
  void didUpdateWidget(covariant _EditableRecognitionText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text && _controller.text != widget.text) {
      _controller.value = TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(offset: widget.text.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('editable-recognition-text'),
    controller: _controller,
    minLines: 1,
    maxLines: 5,
    keyboardType: TextInputType.multiline,
    textCapitalization: TextCapitalization.none,
    autocorrect: false,
    enableSuggestions: false,
    decoration: const InputDecoration(
      labelText: 'Correct recognized text',
      helperText: 'Your corrections are saved with this notebook.',
      alignLabelWithHint: true,
      border: OutlineInputBorder(),
    ),
    style: Theme.of(context).textTheme.bodyLarge,
    onChanged: widget.onChanged,
  );
}

class _ResultPanel extends StatelessWidget {
  final String? result;
  final String? recognitionSource;
  final List<String> alternatives;
  final List<String?> alternativeSources;
  final ValueChanged<int> onUseAlternative;
  final ValueChanged<String> onEditRecognitionText;
  final String? expression;
  final List<FlSpot>? spots;
  final String? mathOcrResult;
  final String? mathOcrSource;
  final bool mathOcrBusy;
  final String? equationSolution;
  final bool solvingEquation;
  final bool canUseMathOcr;
  final bool canSolveEquation;
  final VoidCallback onMathOcr;
  final VoidCallback onVisualizeMathOcr;
  final VoidCallback onSolveEquation;
  final VoidCallback onVisualize;
  final bool canGenerateCad;
  final VoidCallback onGenerateCad;
  const _ResultPanel({
    this.result,
    this.recognitionSource,
    this.alternatives = const [],
    this.alternativeSources = const [],
    this.onUseAlternative = _noopIndex,
    this.onEditRecognitionText = _noopText,
    this.expression,
    this.spots,
    this.mathOcrResult,
    this.mathOcrSource,
    this.mathOcrBusy = false,
    this.equationSolution,
    this.solvingEquation = false,
    this.canUseMathOcr = false,
    this.canSolveEquation = false,
    this.onMathOcr = _noop,
    this.onVisualizeMathOcr = _noop,
    this.onSolveEquation = _noop,
    this.onVisualize = _noop,
    this.canGenerateCad = false,
    this.onGenerateCad = _noop,
  });

  static void _noop() {}
  static void _noopIndex(int _) {}
  static void _noopText(String _) {}

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result != null) ...[
            const Text(
              'Recognition:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            if (recognitionSource != null) ...[
              const SizedBox(height: 2),
              Text(
                recognitionSource!,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            const SizedBox(height: 4),
            _EditableRecognitionText(
              text: result!,
              onChanged: onEditRecognitionText,
            ),
            if (alternatives.isNotEmpty)
              ExpansionTile(
                key: const ValueKey('canvas-recognition-alternatives'),
                tilePadding: EdgeInsets.zero,
                title: Text('Other readings (${alternatives.length})'),
                children: [
                  for (final (index, alternative) in alternatives.indexed)
                    ListTile(
                      key: ValueKey('canvas-recognition-alternative-$index'),
                      contentPadding: EdgeInsets.zero,
                      title: SelectableText(alternative),
                      subtitle: index < alternativeSources.length &&
                              alternativeSources[index] != null
                          ? Text(alternativeSources[index]!)
                          : const Text('Recognition alternative'),
                      trailing: IconButton(
                        tooltip: 'Use this recognition',
                        onPressed: () => onUseAlternative(index),
                        icon: const Icon(Icons.check_circle_outline),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: result!.trim().isEmpty ? null : onVisualize,
                icon: const Icon(Icons.auto_graph),
                label: const Text('Visualize text'),
              ),
            ),
          ],
          if (canGenerateCad) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onGenerateCad,
                icon: const Icon(Icons.view_in_ar_outlined),
                label: const Text('Generate CAD from this sketch'),
              ),
            ),
          ],
          if (canUseMathOcr) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: mathOcrBusy ? null : onMathOcr,
                icon: mathOcrBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.calculate_outlined),
                label: const Text('Recognize equation offline'),
              ),
            ),
            if (canSolveEquation &&
                ((mathOcrResult ?? result)?.contains('=') ?? false)) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: solvingEquation ? null : onSolveEquation,
                  icon: solvingEquation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.functions),
                  label: const Text('Solve with optional SymPy'),
                ),
              ),
            ],
            if (equationSolution != null) ...[
              const SizedBox(height: 8),
              const Text(
                'Solution:',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              SelectableText(
                equationSolution!,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ],
            if (mathOcrResult != null) ...[
              const SizedBox(height: 8),
              const Text(
                'Offline math OCR candidate:',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              if (mathOcrSource != null) ...[
                const SizedBox(height: 2),
                Text(
                  mathOcrSource!,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
              SelectableText(
                mathOcrResult!,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onVisualizeMathOcr,
                icon: const Icon(Icons.auto_graph),
                label: const Text('Review and visualize candidate'),
              ),
            ],
          ],
          if (spots != null && spots!.isNotEmpty) ...[
            Text(
              'Graph: y = ${expression ?? ''}',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'Plot:',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Semantics(
              container: true,
              label:
                  'Plot of y equals ${expression ?? 'the recognized expression'}. '
                  '${spots!.length} plotted samples.',
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 160,
                  child: LineChart(
                    LineChartData(
                      gridData: const FlGridData(show: false),
                      titlesData: const FlTitlesData(show: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: spots!,
                          isCurved: true,
                          curveSmoothness: 0.2,
                          color: Theme.of(context).colorScheme.primary,
                          barWidth: 2,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(show: false),
                        ),
                      ],
                      minX: -10,
                      maxX: 10,
                      minY:
                          spots!.map((s) => s.y).reduce(
                            (a, b) => a < b ? a : b,
                          ) -
                          2,
                      maxY:
                          spots!.map((s) => s.y).reduce(
                            (a, b) => a > b ? a : b,
                          ) +
                          2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _MoleculePanel extends ConsumerStatefulWidget {
  final PubChemCompound? compound;
  final String? status;
  final bool canView3d;
  final bool isAddingStructure;
  final VoidCallback? onAddStructure;

  const _MoleculePanel({
    this.compound,
    this.status,
    this.canView3d = false,
    this.isAddingStructure = false,
    this.onAddStructure,
  });

  @override
  ConsumerState<_MoleculePanel> createState() => _MoleculePanelState();
}

class _MoleculePanelState extends ConsumerState<_MoleculePanel> {
  late Future<String?> _sdfFuture;

  @override
  void initState() {
    super.initState();
    _loadStructure();
  }

  @override
  void didUpdateWidget(covariant _MoleculePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.compound?.cid != widget.compound?.cid ||
        oldWidget.canView3d != widget.canView3d) {
      _loadStructure();
    }
  }

  void _loadStructure() {
    final cid = widget.compound?.cid;
    _sdfFuture = cid == null || !widget.canView3d
        ? Future<String?>.value()
        : ref.read(pubChemServiceProvider).fetch3dSdf(cid);
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.compound;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.36,
      ),
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: value == null
              ? Row(
                  children: [
                    if (widget.status?.startsWith('Looking up') ?? false) ...[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                    ] else ...[
                      const Icon(
                        Icons.science_outlined,
                        color: Color(0xFF34D399),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        widget.status ?? 'Compound lookup unavailable.',
                      ),
                    ),
                  ],
                )
              : FutureBuilder<String?>(
                  future: _sdfFuture,
                  builder: (context, snapshot) {
                    final sdf = snapshot.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                value.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              'PubChem · CID ${value.cid}',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 150,
                          width: double.infinity,
                          child:
                              snapshot.connectionState ==
                                  ConnectionState.waiting
                              ? const Center(child: CircularProgressIndicator())
                              : sdf == null
                              ? Center(
                                  child: Image.network(
                                    value.structureImage.toString(),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.science_outlined,
                                      size: 48,
                                    ),
                                  ),
                                )
                              : _Molecule3DView(sdf: sdf),
                        ),
                        if (sdf != null)
                          const Text(
                            'Drag to rotate · pinch to zoom',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        if (!widget.canView3d)
                          const Row(
                            children: [
                              Icon(
                                Icons.lock_outline,
                                size: 14,
                                color: Colors.white54,
                              ),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '3D molecular models are a Pro feature.',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (value.molecularFormula.isNotEmpty)
                          Text('Formula: ${value.molecularFormula}'),
                        if (value.iupacName.isNotEmpty)
                          Text(
                            value.iupacName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        if (widget.onAddStructure != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: widget.isAddingStructure
                                  ? null
                                  : widget.onAddStructure,
                              icon: widget.isAddingStructure
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.add_to_photos_outlined),
                              label: const Text('Add 2D structure to canvas'),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _BiologyPanel extends StatelessWidget {
  const _BiologyPanel({required this.topic, required this.onAdd});

  final BiologyTopic topic;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              topic.assetPath,
              width: 112,
              height: 112,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox(
                width: 112,
                height: 112,
                child: Icon(Icons.biotech_outlined, size: 42),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Biology diagram',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                Text(
                  topic.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  topic.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_to_photos_outlined, size: 18),
                  label: const Text('Add to canvas'),
                ),
                InkWell(
                  onTap: () => _showAttribution(context, topic),
                  child: const Text(
                    'Image attribution',
                    style: TextStyle(color: Color(0xFF7DD3FC), fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAttribution(BuildContext context, BiologyTopic topic) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(topic.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Image by ${topic.author}. ${topic.license}.'),
              const SizedBox(height: 12),
              const Text('Source'),
              SelectableText(topic.sourceUrl),
              const SizedBox(height: 8),
              const Text('License'),
              SelectableText(topic.licenseUrl),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _Molecule3DView extends StatefulWidget {
  const _Molecule3DView({required this.sdf});

  final String sdf;

  @override
  State<_Molecule3DView> createState() => _Molecule3DViewState();
}

class _DesmosGraphView extends StatefulWidget {
  const _DesmosGraphView({
    required this.apiKey,
    required this.expression,
    required this.spots,
  });

  final String apiKey;
  final String expression;
  final List<FlSpot> spots;

  @override
  State<_DesmosGraphView> createState() => _DesmosGraphViewState();
}

class _DesmosGraphViewState extends State<_DesmosGraphView> {
  late final WebViewController _controller;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B1220))
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (_) {
            if (mounted && !_loadFailed) setState(() => _loadFailed = true);
          },
          onPageFinished: (_) async {
            try {
              final isAvailable = await _controller
                  .runJavaScriptReturningResult(
                    "typeof Desmos !== 'undefined'",
                  );
              if (mounted && isAvailable != true) {
                setState(() => _loadFailed = true);
              }
            } on Object {
              if (mounted) setState(() => _loadFailed = true);
            }
          },
        ),
      );
    _controller.loadHtmlString(
      DesmosGraphEmbed.buildHtml(
        apiKey: widget.apiKey,
        expression: widget.expression,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _loadFailed
      ? Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Interactive graph unavailable. Showing the offline graph.',
              ),
            ),
            Expanded(child: _staticGraph(widget.spots, context)),
          ],
        )
      : ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: WebViewWidget(controller: _controller),
        );
}

class _Molecule3DViewState extends State<_Molecule3DView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    final sdfBase64 = base64Encode(utf8.encode(widget.sdf));
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF1E293B))
      ..loadHtmlString('''
        <!doctype html>
        <html><head><meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body,#viewer{margin:0;width:100%;height:100%;overflow:hidden;background:#1E293B}</style>
        <script src="https://cdnjs.cloudflare.com/ajax/libs/3Dmol/2.0.1/3Dmol-min.js"></script></head>
        <body><div id="viewer"></div><script>
          if (window.\$3Dmol) {
            const sdf = atob('$sdfBase64');
            const viewer = \$3Dmol.createViewer('viewer', {backgroundColor:'#1E293B'});
            viewer.addModel(sdf, 'sdf');
            viewer.setStyle({}, {stick:{radius:0.16}, sphere:{scale:0.24}});
            viewer.zoomTo(); viewer.render();
          } else {
            document.getElementById('viewer').textContent = '3D viewer unavailable';
          }
        </script></body></html>
      ''');
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: WebViewWidget(controller: _controller),
  );
}
