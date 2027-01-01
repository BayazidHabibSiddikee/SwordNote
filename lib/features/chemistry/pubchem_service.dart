import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class PubChemCompound {
  final int cid;
  final String title;
  final String molecularFormula;
  final String smiles;
  final String iupacName;
  final Uri structureImage;

  const PubChemCompound({
    required this.cid,
    required this.title,
    required this.molecularFormula,
    required this.smiles,
    required this.iupacName,
    required this.structureImage,
  });
}

class PubChemService {
  static const _host = 'pubchem.ncbi.nlm.nih.gov';
  static const _timeout = Duration(seconds: 15);

  PubChemService({Dio? client})
    : _client = client ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              sendTimeout: _timeout,
              receiveTimeout: _timeout,
            ),
          );

  final Dio _client;
  final Map<String, Future<PubChemCompound?>> _cache = {};

  Future<PubChemCompound?> lookup(String compoundName) async {
    final name = compoundName.trim();
    if (name.isEmpty) return null;
    final key = name.toLowerCase();
    final cached = _cache[key];
    if (cached != null) return cached;

    final pending = _fetch(name);
    _cache[key] = pending;
    try {
      return await pending;
    } on Object {
      _cache.remove(key);
      rethrow;
    }
  }

  Future<PubChemCompound?> lookupSmiles(String smiles) async {
    final structure = smiles.trim();
    if (structure.isEmpty) return null;
    final key = 'smiles:${structure.toLowerCase()}';
    final cached = _cache[key];
    if (cached != null) return cached;
    final pending = _fetchBySmiles(structure);
    _cache[key] = pending;
    try {
      return await pending;
    } on Object {
      _cache.remove(key);
      rethrow;
    }
  }

  Future<PubChemCompound?> _fetchBySmiles(String smiles) async {
    final uri = Uri.https(
      _host,
      '/rest/pug/compound/smiles/property/Title,MolecularFormula,SMILES,IUPACName/JSON',
    );
    try {
      final response = await _client
          .postUri<String>(
            uri,
            data: 'smiles=${Uri.encodeQueryComponent(smiles)}',
            options: Options(
              responseType: ResponseType.plain,
              contentType: 'application/x-www-form-urlencoded',
              headers: {'Accept': 'application/json'},
              validateStatus: (_) => true,
            ),
          )
          .timeout(_timeout);
      final status = response.statusCode ?? 0;
      if (status == 404) return null;
      if (status != 200) {
        throw PubChemException('PubChem returned HTTP $status.');
      }
      final json = jsonDecode(response.data ?? '');
      if (json is! Map<String, dynamic>) return null;
      final properties = (json['PropertyTable'] as Map?)?['Properties'];
      if (properties is! List || properties.isEmpty || properties.first is! Map) return null;
      final first = Map<String, dynamic>.from(properties.first as Map);
      final cid = first['CID'];
      final canonicalSmiles = first['SMILES'];
      if (cid is! int || canonicalSmiles is! String || canonicalSmiles.isEmpty) return null;
      return PubChemCompound(
        cid: cid,
        title: first['Title'] is String ? first['Title'] as String : smiles,
        molecularFormula: first['MolecularFormula'] is String ? first['MolecularFormula'] as String : '',
        smiles: canonicalSmiles,
        iupacName: first['IUPACName'] is String ? first['IUPACName'] as String : '',
        structureImage: Uri.https(_host, '/rest/pug/compound/cid/$cid/PNG', {'image_size': '300x300'}),
      );
    } on PubChemException {
      rethrow;
    } on Object catch (error) {
      throw PubChemException('PubChem structure lookup failed: $error');
    }
  }

  Future<PubChemCompound?> _fetch(String name) async {
    final encodedName = Uri.encodeComponent(name);
    final uri = Uri.parse(
      'https://$_host/rest/pug/compound/name/$encodedName/property/'
      'Title,MolecularFormula,SMILES,IUPACName/JSON',
    );

    try {
      final response = await _client
          .getUri<String>(
            uri,
            options: Options(
              responseType: ResponseType.plain,
              headers: {'Accept': 'application/json'},
              validateStatus: (_) => true,
            ),
          )
          .timeout(_timeout);
      final status = response.statusCode ?? 0;
      if (status == 404) return null;
      if (status != 200) {
        throw PubChemException('PubChem returned HTTP $status.');
      }

      final json = jsonDecode(response.data ?? '');
      if (json is! Map<String, dynamic>) {
        throw const PubChemException('PubChem returned an invalid response.');
      }
      final propertyTable = json['PropertyTable'];
      if (propertyTable is! Map<String, dynamic>) return null;
      final properties = propertyTable['Properties'];
      if (properties is! List || properties.isEmpty) return null;
      final first = properties.first;
      if (first is! Map<String, dynamic>) {
        throw const PubChemException('PubChem returned invalid compound data.');
      }

      final cid = first['CID'];
      final smiles = first['SMILES'];
      final title = first['Title'];
      final formula = first['MolecularFormula'];
      final iupacName = first['IUPACName'];
      if (cid is! int || smiles is! String || smiles.isEmpty) {
        throw const PubChemException(
          'PubChem did not return a usable structure.',
        );
      }

      return PubChemCompound(
        cid: cid,
        title: title is String ? title : name,
        molecularFormula: formula is String ? formula : '',
        smiles: smiles,
        iupacName: iupacName is String ? iupacName : '',
        structureImage: Uri.https(_host, '/rest/pug/compound/cid/$cid/PNG', {
          'image_size': '300x300',
        }),
      );
    } on PubChemException {
      rethrow;
    } on Object catch (error) {
      throw PubChemException('PubChem lookup failed: $error');
    }
  }

  Future<String?> fetch3dSdf(int cid) async {
    final uri = Uri.https(_host, '/rest/pug/compound/cid/$cid/SDF', {
      'record_type': '3d',
    });
    try {
      final response = await _client
          .getUri<String>(
            uri,
            options: Options(
              responseType: ResponseType.plain,
              headers: {'Accept': 'chemical/x-mdl-sdfile'},
              validateStatus: (_) => true,
            ),
          )
          .timeout(_timeout);
      final status = response.statusCode ?? 0;
      if (status == 404) return null;
      if (status != 200) {
        throw PubChemException(
          'PubChem 3D structure returned HTTP $status.',
        );
      }
      final sdf = response.data ?? '';
      return sdf.contains(r'$$$$') ? sdf : null;
    } on PubChemException {
      rethrow;
    } on Object catch (error) {
      throw PubChemException('PubChem 3D structure lookup failed: $error');
    }
  }

  Future<Uint8List> fetch2dStructure(int cid) async {
    final uri = Uri.https(_host, '/rest/pug/compound/cid/$cid/PNG', {
      'image_size': '300x300',
    });
    try {
      final response = await _client
          .getUri<List<int>>(
            uri,
            options: Options(
              responseType: ResponseType.bytes,
              headers: {'Accept': 'image/png'},
              validateStatus: (_) => true,
            ),
          )
          .timeout(_timeout);
      final status = response.statusCode ?? 0;
      if (status != 200) {
        throw PubChemException(
          'PubChem 2D structure returned HTTP $status.',
        );
      }
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const PubChemException(
          'PubChem returned an empty structure image.',
        );
      }
      return Uint8List.fromList(bytes);
    } on PubChemException {
      rethrow;
    } on Object catch (error) {
      throw PubChemException('PubChem 2D structure lookup failed: $error');
    }
  }

  void close() {
    _client.close(force: true);
  }
}

class PubChemException implements Exception {
  final String message;

  const PubChemException(this.message);

  @override
  String toString() => message;
}
