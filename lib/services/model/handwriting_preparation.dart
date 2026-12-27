import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model_service.dart';

/// Device-local, opt-in model preparation. Never a startup dependency.
class HandwritingPreparation extends ChangeNotifier {
  HandwritingPreparation({
    required this.model,
    required this.loadPreferences,
    required this.supported,
  });

  static const preferenceKey = 'handwriting.autoPrepareWifi.v1';
  final ModelService model;
  final Future<SharedPreferences> Function() loadPreferences;
  final bool supported;

  bool? autoPrepare;
  bool? ready;
  bool busy = false;
  bool saving = false;
  String? error;
  bool _disposed = false;
  int _statusRevision = 0;
  Future<void>? _initializing;
  SharedPreferences? _preferences;
  bool get canChangeAutoPrepare => _preferences != null && !saving;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// One attempt per app session, after the workspace has rendered.
  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    if (!supported) {
      autoPrepare = false;
      ready = false;
      _changed();
      return;
    }
    final readiness = refresh();
    try {
      final prefs = await loadPreferences();
      if (_disposed) return;
      _preferences = prefs;
      autoPrepare = prefs.getBool(preferenceKey) ?? false;
    } catch (_) {
      if (_disposed) return;
      error = 'Automatic setup settings are unavailable. Try again later.';
      autoPrepare = false;
    }
    _changed();
    await readiness;
    if (!_disposed && autoPrepare == true && ready != true) {
      await prepare();
    }
  }

  Future<void> refresh() async {
    if (!supported || _disposed || busy) return;
    final revision = ++_statusRevision;
    try {
      final available = await model.isModelReady();
      if (_disposed || busy || revision != _statusRevision) return;
      ready = available;
    } catch (_) {
      if (_disposed || busy || revision != _statusRevision) return;
      ready = false;
    }
    _changed();
  }

  Future<void> setAutoPrepare(bool enabled) async {
    if (_disposed || !supported || saving || _preferences == null) return;
    saving = true;
    error = null;
    _changed();
    try {
      final success = await _preferences!.setBool(preferenceKey, enabled);
      if (_disposed) return;
      if (!success) throw StateError('Preference write failed');
      autoPrepare = enabled;
    } catch (_) {
      if (!_disposed) error = 'Could not save this preference. Try again.';
    } finally {
      saving = false;
      _changed();
    }
    if (!_disposed && autoPrepare == true && ready != true && error == null) {
      await prepare();
    }
  }

  /// Shared with the manual Settings action; the service itself coalesces
  /// calls from other routes (for example, selected ink).
  Future<void> prepare() async {
    if (_disposed || !supported || busy || ready == true) return;
    _statusRevision++;
    busy = true;
    error = null;
    _changed();
    try {
      final available = await model.load();
      if (_disposed) return;
      ready = available;
      if (!available)
        error = 'Handwriting setup could not complete. Retry on Wi-Fi.';
    } catch (_) {
      if (!_disposed) {
        ready = false;
        error = 'Handwriting setup is unavailable. Retry on Wi-Fi.';
      }
    } finally {
      busy = false;
      _changed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
