import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/journal_images.dart';

import 'support/media_fixture.dart';

void main() {
  late Directory root;
  late Directory journalFolder;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sundial-journal-images');
    journalFolder = Directory('${root.path}/media/journal');
    await journalFolder.create(recursive: true);
  });

  tearDown(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('copies a picked photo into the journal folder and keeps its extension', () async {
    final picked = File('${root.path}/IMG_0001.JPG')..writeAsBytesSync(tinyPng);
    final stored = await copyJournalImage(picked.path, targetDirectory: journalFolder);

    expect(stored, startsWith(journalFolder.path));
    expect(stored, endsWith('.jpg'));
    expect(File(stored).readAsBytesSync(), tinyPng);
    expect(File(picked.path).existsSync(), isTrue, reason: 'the picked original is left alone');
  });

  test('rejects a picked file that is not an image', () async {
    final picked = File('${root.path}/fake.png')..writeAsBytesSync([1, 2, 3]);
    await expectLater(
      copyJournalImage(picked.path, targetDirectory: journalFolder),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects a picked photo larger than the journal size cap', () async {
    final big = File('${root.path}/big.png');
    final handle = await big.open(mode: FileMode.write);
    await handle.truncate(maxJournalImageBytes + 1);
    await handle.close();
    await expectLater(
      copyJournalImage(big.path, targetDirectory: journalFolder),
      throwsA(isA<FormatException>()),
    );
  });

  test('returns a file already inside the journal folder untouched', () async {
    final inside = File('${journalFolder.path}/existing.png')..writeAsBytesSync(tinyPng);
    expect(await copyJournalImage(inside.path, targetDirectory: journalFolder), inside.path);
  });

  test('only deletes files the app copied into its journal folder', () async {
    final outside = File('${root.path}/outside.png')..writeAsBytesSync([6]);
    await deleteJournalImageFile(outside.path, targetDirectory: journalFolder);
    expect(outside.existsSync(), isTrue);

    final decoyFolder = Directory('${root.path}/other/media/journal')..createSync(recursive: true);
    final decoy = File('${decoyFolder.path}/decoy.png')..writeAsBytesSync([8]);
    await deleteJournalImageFile(decoy.path, targetDirectory: journalFolder);
    expect(decoy.existsSync(), isTrue, reason: 'path segments alone do not grant deletion');

    final inside = File('${journalFolder.path}/inside.png')..writeAsBytesSync([7]);
    await deleteJournalImageFile(inside.path, targetDirectory: journalFolder);
    expect(inside.existsSync(), isFalse);
  });
}
