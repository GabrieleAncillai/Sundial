import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'image_guard.dart';

/// Largest photo accepted for a memory. Journal photos travel inside backups,
/// so this stays below the per-file backup media cap (12 MiB).
const maxJournalImageBytes = 10 * 1024 * 1024;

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
  final directory = targetDirectory ?? await journalImageDirectory();
  final root = p.normalize(directory.absolute.path);
  if (p.isWithin(root, p.normalize(source.absolute.path))) return source.path;
  if (await source.length() > maxJournalImageBytes) {
    throw const FormatException('Image is too large');
  }
  // Validate the bytes as an image before copying, so a picker entry with a
  // misleading extension or a decompression bomb never reaches the journal.
  inspectEncodedImage(await source.readAsBytes(), maxBytes: maxJournalImageBytes);
  if (!directory.existsSync()) await directory.create(recursive: true);
  final extension = p.extension(source.path).toLowerCase();
  final safeExtension = const {'.jpg', '.jpeg', '.png', '.webp', '.gif'}.contains(extension)
      ? extension
      : '.img';
  final target = File(p.join(directory.path, '${const Uuid().v4()}$safeExtension'));
  await source.copy(target.path);
  return target.path;
}

/// Deletes a photo this app copied into its journal folder. Files outside the
/// managed journal folder (a picker path the user has not saved yet, or an
/// unrelated path that merely contains a media/journal segment) are never
/// removed.
Future<void> deleteJournalImageFile(String path, {Directory? targetDirectory}) async {
  final directory = targetDirectory ?? await journalImageDirectory();
  final root = p.normalize(directory.absolute.path);
  final candidate = p.normalize(File(path).absolute.path);
  if (!p.isWithin(root, candidate)) return;
  try {
    final file = File(candidate);
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // A leftover photo is harmless; deleting the row is what matters.
  }
}
