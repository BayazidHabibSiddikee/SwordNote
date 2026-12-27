import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_ffi/sqflite_ffi.dart' as ffi;

Future<String> _databasePath(String name) async {
  if (defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows) {
    final supportDirectory = await getApplicationSupportDirectory();
    final databaseDirectory = Directory(
      path.join(supportDirectory.path, 'databases'),
    );
    await databaseDirectory.create(recursive: true);
    return path.join(databaseDirectory.path, name);
  }

  return path.join(await sqflite.getDatabasesPath(), name);
}

Future<sqflite.Database> openLocalDatabase(
  String name, {
  required sqflite.OpenDatabaseOptions options,
}) async {
  final databasePath = await _databasePath(name);
  if (defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows) {
    return ffi.sqfliteDatabaseFactoryFfi.openDatabase(
      databasePath,
      options: options,
    );
  }

  return sqflite.openDatabase(databasePath, options: options);
}

Future<void> deleteLocalDatabase(String name) async {
  final databasePath = await _databasePath(name);
  if (defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.windows) {
    await ffi.sqfliteDatabaseFactoryFfi.deleteDatabase(databasePath);
    return;
  }
  await sqflite.deleteDatabase(databasePath);
}
