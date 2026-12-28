import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';

import '../integration/learning_workspace_test.dart'
    show openHost, makeNote, forceModel;

ChemistrySnapshot dilution() => ChemistrySnapshot.dilution(
  source: 'Dilution of NaCl',
  amount: 58.44,
  amountUnit: AmountUnit.grams,
  initialVolume: 500,
  initialUnit: SolutionVolumeUnit.millilitres,
  finalVolume: 2,
  finalUnit: SolutionVolumeUnit.litres,
);
ChemistrySnapshot composition() => ChemistrySnapshot.composition(
  source: 'Composition of Ca(OH)2',
  amount: 2.123456789,
  amountUnit: AmountUnit.moles,
);

void main() {
  test('both chemistry families retain exact input, reference, unit and calculation', () {
    for (final original in [dilution(), composition()]) {
      final saved = ChemistrySnapshot.decode(original.encode());
      expect(saved.encode(), original.encode());
      expect(saved.source, original.source);
      expect(saved.amount, original.amount);
      expect(saved.amountUnit, original.amountUnit);
      expect(saved.composition.molarMass, original.composition.molarMass);
      expect(saved.convertedAmount, original.convertedAmount);
    }
    final d = ChemistrySnapshot.decode(dilution().encode());
    expect(d.initialVolume, 500);
    expect(d.initialUnit, SolutionVolumeUnit.millilitres);
    expect(d.finalUnit, SolutionVolumeUnit.litres);
    expect(d.concentration!.dilutionFactor, 4);
  });

  test('invalid reference, schema, source, units, or impossible dilution fails closed', () {
    final raw = jsonDecode(dilution().encode()) as Map<String, dynamic>;
    for (final change in [
      {'version': 2},
      {'version': 1.0},
      {'reference': 'different'},
      {'formula': 'H2O'},
      {'source': 'Molar mass of NaCl'},
      {'worksheet': 'other'},
      {'amount': '1e-400'},
      {'amount': 'NaN'},
      {'amount': '1.000000000000000000001'},
      {'initialUnit': 'gallons'},
      {'finalUnit': 'mL'},
      {'initialVolume': '0.0'},
      {'finalVolume': '0.1'},
      {'amountUnit': 'unknown'},
      {'result': 10},
    ]) {
      expect(
        () => ChemistrySnapshot.decode(jsonEncode({...raw, ...change})),
        throwsFormatException,
        reason: change.toString(),
      );
    }
    final compositionRaw =
        jsonDecode(composition().encode()) as Map<String, dynamic>;
    expect(
      () => ChemistrySnapshot.decode(
        jsonEncode({...compositionRaw, 'initialVolume': '1.0'}),
      ),
      throwsFormatException,
    );
  });

  test('real SQLite stores four pin variants, preserves ownership and archive integrity', () async {
    final repo = await openHost();
    await repo.save(makeNote('chem-note', 'Chemistry experiments', 'alice'));
    await repo.save(makeNote('foreign', 'Foreign', 'bob'));
    await repo.saveFormulaPin('chem-note', 'alice', forceModel());
    await repo.saveVectorPin(
      'chem-note',
      'alice',
      VectorSnapshot.capture(
        source: 'Vectors (1, 2) + (3, 4)',
        model: VectorStudy.parse('Vectors (1, 2) + (3, 4)'),
      ),
    );
    await repo.saveChemistryPin('chem-note', 'alice', composition());
    await repo.saveChemistryPin('chem-note', 'alice', dilution());
    await expectLater(
      repo.saveChemistryPin('chem-note', 'bob', dilution()),
      throwsStateError,
    );
    expect(await repo.listFormulaPins('chem-note', 'bob'), isEmpty);
    final pins = await repo.listFormulaPins('chem-note', 'alice');
    expect(pins.length, 4);
    expect(
      pins
          .where((p) => p.chemistrySnapshot != null)
          .map((p) => p.chemistrySnapshot!.encode())
          .toSet(),
      {composition().encode(), dilution().encode()},
    );
    final archive = await repo.archive.capture('alice');
    expect(archive.counts['note_formula_pins'], 4);
    final revised = jsonDecode(utf8.decode(archive.bytes));
    final row = (revised['tables']['note_formula_pins'] as List).firstWhere(
      (r) => jsonDecode(r['payload'])['kind'] == 'chemistry',
    );
    row['payload'] = jsonEncode({
      ...jsonDecode(row['payload']),
      'reference': 'tampered',
    });
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(revised))),
      throwsFormatException,
    );
    await repo.archive.restore(archive, 'bob');
    final note = (await repo.listNotesForUser('bob'))
        .singleWhere((n) => n.title == 'Chemistry experiments');
    final restored = await repo.listFormulaPins(note.id, 'bob');
    expect(
      restored
          .where((p) => p.chemistrySnapshot != null)
          .map((p) => p.chemistrySnapshot!.encode())
          .toSet(),
      {composition().encode(), dilution().encode()},
    );
    expect(restored.where((p) => p.snapshot != null).length, 1);
    expect(restored.where((p) => p.vectorSnapshot != null).length, 1);
    final pin = pins.firstWhere((p) => p.chemistrySnapshot != null);
    await repo.removeFormulaPin('foreign', 'bob', pin.id);
    expect((await repo.listFormulaPins('chem-note', 'alice')).length, 4);
    await repo.removeFormulaPin('chem-note', 'alice', pin.id);
    expect((await repo.listFormulaPins('chem-note', 'alice')).length, 3);
    expect(
      (await repo.getById('chem-note', ownerId: 'alice'))!.strokes.length,
      1,
    );
  });
}
