import 'package:sqflite/sqflite.dart' show Database, OpenDatabaseOptions;

Future<Database> openLocalDatabase(
  String name, {
  required OpenDatabaseOptions options,
}) => throw UnsupportedError('Local SQLite is unavailable on this target.');

Future<void> deleteLocalDatabase(String name) =>
    throw UnsupportedError('Local SQLite is unavailable on this target.');
