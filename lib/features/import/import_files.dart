import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

/// Largest calendar/companion/CSV file the importer will read into memory.
const maxImportFileBytes = 16 * 1024 * 1024;

/// Reads a local text file chosen by the user, or null when cancelled.
///
/// No network access is involved: the file picker returns bytes or a path.
Future<String?> pickTextFile(List<String> extensions, {List<String> androidMimeTypes = const []}) async {
  // Android turns every allowed extension into an Intent MIME filter, and some
  // pickers do not map "ics" to text/calendar, which greys the file out. Use
  // the real MIME type on Android so calendar files stay selectable.
  final allowed = Platform.isAndroid && androidMimeTypes.isNotEmpty ? androidMimeTypes : extensions;
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: allowed,
    withData: true,
  );
  final file = result?.files.single;
  if (file == null) return null;
  if (file.size > maxImportFileBytes) {
    throw const FormatException('Import file is too large');
  }
  final bytes = file.bytes;
  if (bytes != null) {
    if (bytes.length > maxImportFileBytes) {
      throw const FormatException('Import file is too large');
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
  final path = file.path;
  if (path == null) return null;
  final source = File(path);
  if (await source.length() > maxImportFileBytes) {
    throw const FormatException('Import file is too large');
  }
  return source.readAsString();
}

Future<String?> pickIcsText() =>
    pickTextFile(const ['ics', 'ical'], androidMimeTypes: const ['text/calendar']);

Future<String?> pickCompanionText() => pickTextFile(const ['json']);

Future<String?> pickGymManeText() => pickTextFile(const ['json']);

Future<String?> pickCsvText() => pickTextFile(const ['csv']);
