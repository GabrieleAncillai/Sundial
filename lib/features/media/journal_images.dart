import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Photos attached to a journal memory.
///
/// They live in `.../media/journal/` as ordinary files: a camera image is far
/// larger than the content-addressed PNG cache the LAN protocol moves between
/// devices, so memories keep their photos on the device that took them and in
/// the backup, not in the live sync feed.
Future<Directory> journalImageDirectory() async {
  final support = await getApplicationSupportDirectory();
  return Directory(p.join(support.path, 'media', 'journal'));
}

/// True when [path] belongs to the app's own journal photo folder.
bool isJournalImagePath(String path) {
  final segments = p.split(p.normalize(path));
  for (var index = 1; index < segments.length; index++) {
    if (segments[index - 1] == 'media' && segments[index] == 'journal') return true;
  }
  return false;
}

/// Opens the platform picker and returns the chosen files, or an empty list.
Future<List<String>> pickJournalImages() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    allowMultiple: true,
    withData: false,
  );
  if (result == null) return const <String>[];
  return [
    for (final file in result.files)
      if (file.path != null && file.path!.trim().isNotEmpty) file.path!,
  ];
}

/// Copies a picked image into the app's journal folder and returns its path.
/// A file already inside that folder is returned untouched. [targetDirectory]
/// lets a test use a temporary folder instead of the platform app directory.
Future<String> copyJournalImage(String sourcePath, {Directory? targetDirectory}) async {
  final source = File(sourcePath);
  if (isJournalImagePath(source.path)) return source.path;
  final directory = targetDirectory ?? await journalImageDirectory();
  if (!directory.existsSync()) await directory.create(recursive: true);
  final extension = p.extension(source.path).toLowerCase();
  final safeExtension = extension.isEmpty || extension.length > 8 ? '.img' : extension;
  final target = File(p.join(directory.path, '${const Uuid().v4()}$safeExtension'));
  await source.copy(target.path);
  return target.path;
}

/// Deletes a photo this app copied into its journal folder. Files outside the
/// folder (a picker path the user has not saved yet) are never removed.
Future<void> deleteJournalImageFile(String path) async {
  if (!isJournalImagePath(path)) return;
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // A leftover photo is harmless; deleting the row is what matters.
  }
}
