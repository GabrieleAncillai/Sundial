import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/journal_images.dart';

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
    final picked = File('${root.path}/IMG_0001.JPG')..writeAsBytesSync([1, 2, 3]);
    final stored = await copyJournalImage(picked.path, targetDirectory: journalFolder);

    expect(stored, startsWith(journalFolder.path));
    expect(stored, endsWith('.jpg'));
    expect(File(stored).readAsBytesSync(), [1, 2, 3]);
    expect(File(picked.path).existsSync(), isTrue, reason: 'the picked original is left alone');
  });

  test('returns a file already inside the journal folder untouched', () async {
    final inside = File('${journalFolder.path}/existing.png')..writeAsBytesSync([4, 5]);
    expect(await copyJournalImage(inside.path, targetDirectory: journalFolder), inside.path);
  });

  test('only deletes files the app copied into its journal folder', () async {
    final outside = File('${root.path}/outside.png')..writeAsBytesSync([6]);
    await deleteJournalImageFile(outside.path);
    expect(outside.existsSync(), isTrue);

    final inside = File('${journalFolder.path}/inside.png')..writeAsBytesSync([7]);
    await deleteJournalImageFile(inside.path);
    expect(inside.existsSync(), isFalse);
  });

  test('recognises the journal folder by its media/journal segment', () {
    expect(isJournalImagePath('/home/u/.local/share/app/media/journal/a.png'), isTrue);
    expect(isJournalImagePath('/home/u/media/photos/journalish/a.png'), isFalse);
    expect(isJournalImagePath('/home/u/Pictures/a.png'), isFalse);
  });
}
