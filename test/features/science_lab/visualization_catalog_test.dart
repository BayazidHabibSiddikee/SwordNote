import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visualization_catalog.dart';
import 'package:swordnote/features/science_lab/visualization_catalog_screen.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('catalog has unique explicit entries, case-insensitive tokens and subject filtering', () {
    final entries = VisualizationCatalog.entries;
    expect(entries.map((e) => e.id).toSet().length, entries.length);
    expect(entries.map((e) => e.example).toSet().length, entries.length);
    expect(entries.map((e) => e.subject).toSet(), VisualSubject.values.toSet());
    expect(
      VisualizationCatalog.find('CAPACITOR circuit', null).single.id,
      'rc',
    );
    expect(
      VisualizationCatalog.find('linear fit', VisualSubject.data).single.id,
      'scatter',
    );
    expect(
      VisualizationCatalog.find('capacitor', VisualSubject.biology),
      isEmpty,
    );
    expect(VisualizationCatalog.find('       ', null).length, entries.length);
    expect(
      VisualizationCatalog.find('unsupported quantum teleportation', null),
      isEmpty,
    );
    expect(entries.where((e) => !e.saveable).map((e) => e.id).toSet(), {
      'projectile',
      'pendulum',
      'geometry',
      'reaction',
      'combustion',
      'dc-circuit',
    });
  });
  testWidgets('every catalog example is accepted by actual composer', (
    t,
  ) async {
    for (final entry in VisualizationCatalog.entries) {
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            key: ValueKey(entry.id),
            initialText: entry.example,
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      expect(
        t.widget<FilledButton>(submit).onPressed,
        isNotNull,
        reason: entry.example,
      );
      expect(
        find.text('Validated input'),
        findsOneWidget,
        reason: entry.example,
      );
    }
    expect(t.takeException(), isNull);
  });
  testWidgets('search, filter, empty and reset on compact layout', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: VisualizationCatalogScreen()));
    await t.pumpAndSettle();
    final search = find.byKey(const ValueKey('catalog-search'));
    await t.enterText(search, 'capacitor circuit');
    t.testTextInput.hide();
    await t.pumpAndSettle();
    expect(find.text('1 supported model'), findsOneWidget);
    final rc = find.byKey(const ValueKey('catalog-use-rc'));
    await reveal(t, rc);
    expect(find.text('RC capacitor charging'), findsOneWidget);
    await reveal(t, search);
    await t.enterText(search, 'not actually supported');
    t.testTextInput.hide();
    await t.pumpAndSettle();
    await reveal(t, find.text('Reset filters'));
    expect(find.text('0 supported models'), findsOneWidget);
    await t.tap(find.text('Reset filters'));
    await t.pumpAndSettle();
    final electrical = find.byKey(const ValueKey('catalog-electrical'));
    await reveal(t, electrical);
    await t.tap(electrical);
    await t.pumpAndSettle();
    expect(find.text('4 supported models'), findsOneWidget);
    expect(find.text('Weight and gravity'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'catalog preserves existing draft unless explicitly replaced; selected model opens real RC',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'F = mg')),
      );
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('visualization-input'));
      Future<void> choose() async {
        await t.tap(find.byTooltip('Browse visualization library'));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const ValueKey('catalog-search')),
          'capacitor',
        );
        t.testTextInput.hide();
        await t.pumpAndSettle();
        final rc = find.byKey(const ValueKey('catalog-use-rc'));
        await reveal(t, rc);
        await t.tap(rc);
        await t.pumpAndSettle();
        expect(
          find.text('Replace current visualization input?'),
          findsOneWidget,
        );
      }

      await choose();
      await t.tap(find.text('Keep input'));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(field).controller!.text, 'F = mg');
      await choose();
      await t.tap(find.text('Use example'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(field).controller!.text,
        RcChargeStudy.example,
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('rc-tau')));
      expect(find.text('Time constant: 1.000 s'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
