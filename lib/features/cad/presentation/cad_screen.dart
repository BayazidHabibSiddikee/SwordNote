import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as image_codec;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';

import 'package:swordnote/core/platform/platform_file_adapter.dart';
import 'package:swordnote/features/cad/cad_feature.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/services/api/cad_api_client.dart';

import 'cad_widgets.dart';

/// Orthographic view slots students fill from technical-drawing class.
const kCadViewLabels = ['front', 'top', 'side', 'iso', 'back', 'bottom'];

/// CAD screen — upload multi-view drawing photos, get editable CadQuery.
class CadScreen extends ConsumerStatefulWidget {
  const CadScreen({super.key, this.initialSketch, this.fileAdapter});

  final Uint8List? initialSketch;
  final PlatformFileAdapter? fileAdapter;

  @override
  ConsumerState<CadScreen> createState() => _CadScreenState();
}

class _CadScreenState extends ConsumerState<CadScreen> {
  final Map<String, Uint8List> _views = {};
  String? _code;
  bool _working = false;
  bool _picking = false;
  PlatformFileAdapter get _files =>
      widget.fileAdapter ?? PlatformFileAdapter.current();
  bool? _executeOk;
  String? _error;
  BackendHealth? _health;

  @override
  void initState() {
    super.initState();
    if (widget.initialSketch case final Uint8List sketch) {
      _views['iso'] = sketch;
    }
    // No implicit network probe when opening an unconfigured or offline app.
  }

  Future<void> _refreshHealth() async {
    try {
      final h = await ref.read(cadApiClientProvider).health();
      if (mounted) setState(() => _health = h);
    } catch (_) {
      if (mounted) setState(() => _health = null);
    }
  }

  static const _maxImageBytes = 5 * 1024 * 1024;
  static const _maxImagePixels = 20 * 1000 * 1000;

  Future<void> _pick(String label) async {
    if (_picking || _working || !_files.canImport) return;
    setState(() => _picking = true);
    try {
      final image = await _files.openFile(
        const XTypeGroup(
          label: 'Images',
          extensions: ['png', 'jpg', 'jpeg', 'webp'],
          mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
          uniformTypeIdentifiers: ['public.image'],
        ),
      );
      if (image == null || !mounted) return;
      final length = await image.length();
      if (!mounted) return;
      if (length == 0 || length > _maxImageBytes) {
        setState(() => _error = 'Choose a non-empty image under 5 MB.');
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > _maxImageBytes) {
        setState(() => _error = 'Choose a non-empty image under 5 MB.');
        return;
      }
      // Portable header parsing: Flutter's encoded ImageDescriptor width and
      // height throw UnsupportedError on web. Never decode full-sized pixels
      // solely to check dimensions.
      final decoders = <image_codec.Decoder>[
        image_codec.PngDecoder(),
        image_codec.JpegDecoder(),
        image_codec.WebPDecoder(),
      ];
      final decoder = decoders.where((d) => d.isValidFile(bytes)).firstOrNull;
      final info = decoder?.startDecode(bytes);
      if (info == null || info.width <= 0 || info.height <= 0) {
        throw const FormatException('Invalid image');
      }
      if (info.width * info.height > _maxImagePixels || info.numFrames > 1) {
        setState(() => _error = 'Choose a still image below 20 megapixels.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _views[label] = bytes;
        _code = null;
        _executeOk = null;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not open this image. Your previous sketch is unchanged.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _clear(String label) {
    if (_picking || _working) return;
    setState(() {
      _views.remove(label);
      _code = null;
      _executeOk = null;
      _error = null;
    });
  }

  Future<void> _generate() async {
    if (_views.isEmpty || _working || _picking) return;
    setState(() {
      _working = true;
      _error = null;
      _code = null;
      _executeOk = null;
    });
    try {
      final feature = ref.read(cadFeatureProvider);
      final code = await feature.sketchToCad(
        _views.values.toList(),
        labels: _views.keys.toList(),
      );
      if (!mounted) return;
      setState(() {
        _working = false;
        if (code == null) {
          _error = 'CAD backend unavailable or request denied. Your original sketch is unchanged.';
        } else {
          _code = code;
        }
      });
    } catch (e) {
      if (mounted)
        setState(() {
          _working = false;
          _error = 'Generation failed: $e';
        });
    }
  }

  Future<void> _validate() async {
    if (_code == null) return;
    setState(() => _working = true);
    try {
      final ok = await ref.read(cadApiClientProvider).execute(_code!);
      if (mounted)
        setState(() {
          _working = false;
          _executeOk = ok;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _working = false;
          _executeOk = false;
        });
    }
  }

  Future<void> _exportStep() async {
    final code = _code;
    if (code == null || _working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(cadApiClientProvider).exportStep(code);
      if (!mounted) return;
      final saved = await _files.saveBytes(
        fileName: 'swordnote-model.step',
        bytes: bytes,
        mimeType: 'application/step',
        type: const XTypeGroup(
          label: 'STEP model',
          extensions: ['step', 'stp'],
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved == true ? 'STEP model saved.' : 'STEP export cancelled.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = 'STEP export failed: $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _health?.ready ?? false;
    final configured = ref.watch(cadApiClientProvider).isConfigured;
    final isPro = ref.watch(subscriptionStatusProvider).isPro;
    return Scaffold(
      appBar: AppBar(
        title: const Text('CAD Sketch to Code'),
        actions: [
          IconButton(
            icon: Icon(
              Icons.cloud_outlined,
              color: ready ? Colors.green : Colors.orange,
            ),
            tooltip: !configured
                ? 'CAD backend not configured'
                : _health == null
                ? 'Check backend status'
                : _health!.device,
            onPressed: configured ? _refreshHealth : null,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            !configured
                ? 'Cloud CAD is unavailable until an HTTPS backend is configured. Local study tools still work.'
                : isPro
                ? 'Photograph orthographic projections (1-8 views).'
                : 'CAD generation and STEP export require SwordNote Pro.',
            style: TextStyle(color: Colors.grey[400], fontSize: 13),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: kCadViewLabels.length,
            itemBuilder: (context, i) {
              final label = kCadViewLabels[i];
              final bytes = _views[label];
              return ViewSlot(
                label: label,
                bytes: bytes,
                onTap: (_working || _picking || !_files.canImport)
                    ? null
                    : () => _pick(label),
                onClear: (bytes == null || _working || _picking)
                    ? null
                    : () => _clear(label),
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed:
                (_views.isEmpty ||
                    _working ||
                    _picking ||
                    !isPro ||
                    !configured)
                ? null
                : _generate,
            icon: _working
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.architecture),
            label: Text(_working ? 'Generating...' : 'Generate CadQuery'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          if (_code != null)
            CodePanel(
              code: _code!,
              executeOk: _executeOk,
              working: _working,
              onValidate: _validate,
              onExport: _exportStep,
            ),
        ],
      ),
    );
  }
}
