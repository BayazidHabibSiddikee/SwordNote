import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swordnote/services/model/handwriting_preparation.dart';
import 'package:swordnote/services/model/model_service.dart';

class _Model implements ModelService {
  int checks = 0, downloads = 0;
  bool ready = false;
  Completer<bool>? pending;
  @override
  Future<bool> isModelReady() async {
    checks++;
    return ready;
  }

  @override
  Future<bool> load() async {
    downloads++;
    return pending == null ? ready : await pending!.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  HandwritingPreparation make(_Model model, {bool supported = true}) =>
      HandwritingPreparation(
        model: model,
        loadPreferences: SharedPreferences.getInstance,
        supported: supported,
      );
  test(
    'default never downloads, opt-in persists, opt-out prevents next startup',
    () async {
      final m = _Model();
      final s = make(m);
      await s.initialize();
      expect(m.downloads, 0);
      expect(s.autoPrepare, false);
      await s.setAutoPrepare(true);
      expect(m.downloads, 1);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          HandwritingPreparation.preferenceKey,
        ),
        true,
      );
      await s.setAutoPrepare(false);
      expect(m.downloads, 1);
      s.dispose();
      final next = make(m);
      await next.initialize();
      expect(next.autoPrepare, false);
      expect(m.downloads, 1);
      next.dispose();
    },
  );
  test('enabled startup shares one preparation attempt, a ready model skips download', () async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(HandwritingPreparation.preferenceKey, true);
    final m = _Model()..pending = Completer<bool>();
    final s = make(m);
    final startup = s.initialize();
    expect(identical(startup, s.initialize()), true);
    await Future<void>.delayed(Duration.zero);
    expect(s.busy, true);
    await s.prepare();
    expect(m.downloads, 1);
    m.pending!.complete(true);
    await startup;
    expect(s.ready, true);
    s.dispose();
    m.ready = true;
    final again = make(m);
    await again.initialize();
    expect(m.downloads, 1);
    expect(again.ready, true);
    again.dispose();
  });
  test('unsupported platform never touches native model; dispose ignores late work', () async {
    final m = _Model();
    final disabled = make(m, supported: false);
    await disabled.initialize();
    await disabled.prepare();
    expect(m.checks, 0);
    expect(m.downloads, 0);
    disabled.dispose();
    final p = await SharedPreferences.getInstance();
    await p.setBool(HandwritingPreparation.preferenceKey, true);
    m.pending = Completer<bool>();
    final s = make(m);
    final startup = s.initialize();
    await Future<void>.delayed(Duration.zero);
    s.dispose();
    m.pending!.complete(true);
    await startup;
  });
}
