// Runs GoLahore in the browser, using the app code in ../lib unchanged.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:golahore/firebase_options.dart';
import 'package:golahore/main.dart' show GoLahoreApp;
import 'package:golahore/services/database_helper.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The shared-worker version fails to start in the browser, so run SQLite in the page.
  databaseFactory = databaseFactoryFfiWebNoWebWorker;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await DatabaseHelper.instance.database;
  runApp(const GoLahoreApp());
}
