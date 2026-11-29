import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

import 'support/media_fixture.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late Directory root;
  late AppDatabase database;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sundial-media-reference');
    database = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: root),
    );
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('editing a context keeps its media id when the display copy is gone', () async {
    final display = await writePng(root, 'context.png', tinyPng);
    await database.saveContext(
      PlannerContext(
        id: 'person',
        spaceId: 'personal',
        name: 'Person',
        colorValue: 0xFF000000,
        imagePath: display.path,
      ),
    );
    final first = await (database.select(
      database.contextRecords,
    )..where((row) => row.id.equals('person'))).getSingle();
    expect(first.imageMediaId, MediaStore.hashBytes(tinyPng));

    await display.delete();
    await database.saveContext(
      PlannerContext(
        id: 'person',
        spaceId: 'personal',
        name: 'Renamed',
        colorValue: 0xFF000000,
        imagePath: display.path,
      ),
    );
    final second = await (database.select(
      database.contextRecords,
    )..where((row) => row.id.equals('person'))).getSingle();
    expect(second.imageMediaId, first.imageMediaId);

    await database.saveContext(
      const PlannerContext(id: 'person', spaceId: 'personal', name: 'No image', colorValue: 0xFF000000),
    );
    final third = await (database.select(
      database.contextRecords,
    )..where((row) => row.id.equals('person'))).getSingle();
    expect(third.imageMediaId, isNull);
  });
}
