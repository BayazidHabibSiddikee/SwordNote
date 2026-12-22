import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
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
      final request = await _client.postUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/x-www-form-urlencoded');
      request.write('smiles=${Uri.encodeQueryComponent(smiles)}');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.notFound) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw PubChemException('PubChem returned HTTP ${response.statusCode}.');
      }
      final body = await utf8.decoder.bind(response).join().timeout(_timeout);
      final json = jsonDecode(body);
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
      final request = await _client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.notFound) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw PubChemException('PubChem returned HTTP ${response.statusCode}.');
      }

      final body = await utf8.decoder.bind(response).join().timeout(_timeout);
      final json = jsonDecode(body);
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
      final request = await _client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'chemical/x-mdl-sdfile');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.notFound) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw PubChemException(
          'PubChem 3D structure returned HTTP ${response.statusCode}.',
        );
      }
      final sdf = await utf8.decoder.bind(response).join().timeout(_timeout);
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
      final request = await _client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'image/png');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw PubChemException(
          'PubChem 2D structure returned HTTP ${response.statusCode}.',
        );
      }
      final bytes = await response
          .fold<BytesBuilder>(
            BytesBuilder(copy: false),
            (builder, chunk) => builder..add(chunk),
          )
          .timeout(_timeout);
      if (bytes.length == 0) {
        throw const PubChemException(
          'PubChem returned an empty structure image.',
        );
      }
      return bytes.takeBytes();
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
