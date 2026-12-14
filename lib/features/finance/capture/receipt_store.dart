import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Receipt bytes above this are rejected instead of truncated.
const maxReceiptBytes = 6 * 1024 * 1024;

final _receiptId = RegExp(r'^[0-9a-f]{64}$');

class ReceiptTooLargeException implements Exception {
  const ReceiptTooLargeException(this.byteSize);

  final int byteSize;

  @override
  String toString() => 'ReceiptTooLargeException($byteSize)';
}

class ReceiptFormatException implements Exception {
  const ReceiptFormatException(this.message);

  final String message;

  @override
  String toString() => 'ReceiptFormatException($message)';
}

/// Content-addressed storage for invoice photos.
///
/// The id is the SHA-256 of the bytes, the same content address the sync media
/// protocol uses, so a receipt can later travel to a paired device without a
/// schema change. Files live under the app's private support directory and are
/// never uploaded anywhere.
class ReceiptStore {
  ReceiptStore({Future<Directory> Function()? root}) : _root = root ?? _defaultRoot;

  final Future<Directory> Function() _root;

  static Future<Directory> _defaultRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'receipts'));
  }

  static bool isReceiptId(String value) => _receiptId.hasMatch(value);

  /// Stores [bytes] (JPEG or PNG) and returns its content id.
  Future<String> save(Uint8List bytes) async {
    if (bytes.length > maxReceiptBytes) throw ReceiptTooLargeException(bytes.length);
    final extension = _sniffExtension(bytes);
    final id = sha256.convert(bytes).toString();
    final directory = await _root();
    if (!directory.existsSync()) await directory.create(recursive: true);
    final file = File(p.join(directory.path, '$id.$extension'));
    if (!file.existsSync()) await file.writeAsBytes(bytes, flush: true);
    return id;
  }

  Future<File?> fileFor(String id) async {
    if (!isReceiptId(id)) return null;
    final directory = await _root();
    for (final extension in const ['jpg', 'png']) {
      final file = File(p.join(directory.path, '$id.$extension'));
      if (file.existsSync()) return file;
    }
    return null;
  }

  Future<void> delete(String id) async {
    if (!isReceiptId(id)) return;
    final directory = await _root();
    for (final extension in const ['jpg', 'png']) {
      final file = File(p.join(directory.path, '$id.$extension'));
      if (file.existsSync()) await file.delete();
    }
  }

  static String _sniffExtension(Uint8List bytes) {
    if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'jpg';
    }
    const pngMagic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (bytes.length >= pngMagic.length) {
      var isPng = true;
      for (var i = 0; i < pngMagic.length; i++) {
        if (bytes[i] != pngMagic[i]) {
          isPng = false;
          break;
        }
      }
      if (isPng) return 'png';
    }
    throw const ReceiptFormatException('Only JPEG and PNG receipts are accepted');
  }
}
