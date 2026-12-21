import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel, PlatformException, rootBundle;
import 'package:path_provider/path_provider.dart';
import 'models.dart';

// Platform channel name must match the Kotlin plugin channel name.
const platform = MethodChannel('com.swordnote.swordnote/model_service');

// On-device model service — mirrors CupCake's LlamaEngine pattern.
///
/// Loads a GGUF model from app bundle, runs inference via JNI (C++ llama.cpp),
/// and exposes a simple `recognizeContent` API for the canvas feature.
///
/// The bundled Qwen text model is loaded through the Android JNI bridge.
/// Raster image recognition remains unavailable until an OCR or vision model
/// is integrated.
class ModelService {
  static const _kModelFileName = 'qwen2.5-0.5b-q4_0.gguf';

  bool _loaded = false;
  String? _errorMessage;
  String? _modelFilePath;

  String? get modelFilePath => _modelFilePath;

  /// Copy the bundled GGUF model from assets to the app's files dir.
  Future<File> _copyModelFromAssets() async {
    final dir = await getApplicationDocumentsDirectory();
    final modelDir = Directory('${dir.path}/models');
    await modelDir.create(recursive: true);
    final modelFile = File('${modelDir.path}/$_kModelFileName');

    if (modelFile.existsSync() && modelFile.lengthSync() > 1_000_000) {
      debugPrint('ModelService: model already exists (${modelFile.lengthSync()} bytes)');
      return modelFile;
    }

    debugPrint('ModelService: copying model from assets…');
    final data = await rootBundle.load('assets/models/$_kModelFileName');
    await modelFile.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    debugPrint('ModelService: model copied (${modelFile.lengthSync()} bytes)');
    return modelFile;
  }

  /// Check if the bundled model file exists and is valid (4-byte GGUF magic).
  Future<bool> _isValidGguf(File file) async {
    if (!file.existsSync() || file.lengthSync() < 8) return false;
    final bytes = await file.readAsBytes();
    return bytes.length >= 4 &&
        bytes[0] == 0x47 && bytes[1] == 0x47 &&
        bytes[2] == 0x55 && bytes[3] == 0x46; // 'GGUF'
  }

  /// Load the model into native memory. Returns true on success.
  Future<bool> load() async {
    if (_loaded) return true;
    _errorMessage = null;
    try {
      final modelFile = await _copyModelFromAssets();
      if (!await _isValidGguf(modelFile)) {
        throw const FormatException('Bundled model is not a valid GGUF file.');
      }
      _modelFilePath = modelFile.path;
      _loaded = await platform.invokeMethod<bool>(
            'loadModel',
            {'modelPath': modelFile.path},
          ) ??
          false;
      if (!_loaded) _errorMessage = 'Native model failed to load.';
    } on PlatformException catch (e) {
      _loaded = false;
      _errorMessage = 'Failed to initialize native model: ${e.message}';
    } on Object catch (e) {
      _loaded = false;
      _errorMessage = 'Failed to load model: $e';
    }

    return _loaded;
  }

  /// Check if model is loaded and ready.
  Future<bool> isModelReady() async => _loaded;

  /// Get last error message, if any.
  String? get errorMessage => _errorMessage;

  /// Recognize STEM content from an image.
  /// Returns a [RecognitionResult] with extracted text and optional chart data.
  Future<RecognitionResult> recognizeContent(Uint8List imageBytes) async {
    if (!_loaded) {
      return const RecognitionResult(text: '(model not loaded)');
    }
    // The current bundled Qwen2.5 text model cannot consume raster images.
    // Keep the image bytes out of the text-only JNI API until an OCR model is wired in.
    return const RecognitionResult(
      text: 'Image recognition is not available with the bundled text model.',
    );
  }

  /// Release native model resources.
  Future<void> unload() async {
    try {
      await platform.invokeMethod<void>('releaseModel');
    } on PlatformException catch (e) {
      _errorMessage = 'Failed to release native model: ${e.message}';
    }
    _loaded = false;
  }
}
