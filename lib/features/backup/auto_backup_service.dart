import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';

/// Daily local JSON copies with rotation. Manual export stays the canonical
/// path; this only reduces the cost of forgetting to export.
class AutoBackupService {
  AutoBackupService(this._backupService, {Directory? directory, DateTime Function()? clock})
    : _directoryOverride = directory,
      _clock = clock ?? DateTime.now;

  static const prefix = 'sundial-auto-';
  static const extension = '.json';

  final BackupService _backupService;
  final Directory? _directoryOverride;
  final DateTime Function() _clock;

  Future<Directory> _directory() async {
    final override = _directoryOverride;
    if (override != null) return override;
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'backups'));
  }

  Future<List<File>> listBackups() async {
    final dir = await _directory();
    if (!dir.existsSync()) return const [];
    final files = await dir
        .list()
        .where((entry) => entry is File && _isBackup(entry.path))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Writes once per local calendar day. Returns true when a copy was written.
  Future<bool> runIfDue({required bool enabled, required int keep}) async {
    if (!enabled) return false;
    final files = await listBackups();
    final now = _clock();
    if (files.isNotEmpty) {
      final newest = _backupDay(files.first);
      if (newest != null && newest.year == now.year && newest.month == now.month && newest.day == now.day) {
        return false;
      }
    }
    await runNow(keep: keep);
    return true;
  }

  /// The day encoded in `sundial-auto-YYYYMMDD-HHMMSS.json`. File mtimes change
  /// when a copy is restored or synced, while the name is the actual write day.
  static DateTime? _backupDay(File file) {
    final name = p.basenameWithoutExtension(file.path);
    if (!name.startsWith(prefix)) return null;
    final stamp = name.substring(prefix.length);
    final day = stamp.length >= 8 ? stamp.substring(0, 8) : '';
    if (day.length != 8) return null;
    return DateTime.tryParse('${day.substring(0, 4)}-${day.substring(4, 6)}-${day.substring(6, 8)}');
  }

  /// Removes every automatic copy. Used by the explicit delete-all action.
  Future<void> deleteAll() async {
    final dir = await _directory();
    if (!dir.existsSync()) return;
    await dir.delete(recursive: true);
  }

  Future<File> runNow({int keep = 5}) async {
    final dir = await _directory();
    if (!dir.existsSync()) await dir.create(recursive: true);
    final now = _clock();
    final stamp =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final target = File(p.join(dir.path, '$prefix$stamp$extension'));
    final part = File('${target.path}.part');
    String json;
    try {
      json = await _backupService.exportJson();
    } on BackupMediaLimitException {
      // Keep the plan protected even when the photo library exceeds the media
      // caps; manual export remains the full copy-including-media path.
      json = await _backupService.exportJson(includeMedia: false);
    }
    await part.writeAsString(json, flush: true);
    await part.rename(target.path);

    final files = await listBackups();
    for (var index = keep; index < files.length; index++) {
      await files[index].delete();
    }
    return target;
  }

  static bool _isBackup(String path) {
    final name = p.basename(path);
    return name.startsWith(prefix) && name.endsWith(extension);
  }
}
