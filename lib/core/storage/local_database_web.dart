import 'package:sqflite/sqflite.dart' show Database, OpenDatabaseOptions;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<Database> openLocalDatabase(
  String name, {
  required OpenDatabaseOptions options,
}) => databaseFactoryFfiWeb.openDatabase(name, options: options);

Future<void> deleteLocalDatabase(String name) =>
    databaseFactoryFfiWeb.deleteDatabase(name);
