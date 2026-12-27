import 'package:sqflite/sqflite.dart';

import 'local_database_stub.dart'
    if (dart.library.io) 'local_database_io.dart'
    if (dart.library.js_interop) 'local_database_web.dart'
    as platform;

/// Opens SwordNote's local database using the storage backend for this target.
///
/// Mobile and macOS retain the existing sqflite path and schema. Linux and
/// Windows use an app-support database, while web stores the same SQLite
/// schema in origin-scoped browser storage.
Future<Database> openLocalDatabase(
  String name, {
  required OpenDatabaseOptions options,
}) => platform.openLocalDatabase(name, options: options);

Future<void> deleteLocalDatabase(String name) =>
    platform.deleteLocalDatabase(name);
