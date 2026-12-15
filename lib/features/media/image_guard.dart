import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Largest encoded image accepted from a picker, receipt or journal import.
const maxEncodedImageBytes = 20 * 1024 * 1024;
const maxEncodedImageEdge = 12000;
const maxEncodedImagePixels = 40 * 1000 * 1000;

class EncodedImageInfo {
  const EncodedImageInfo({required this.width, required this.height});

  final int width;
  final int height;
}

/// Inspects the image header before decoding pixels. This rejects crafted
/// decompression bombs (tiny files claiming enormous dimensions) without
/// allocating a full-size bitmap first.
EncodedImageInfo inspectEncodedImage(
  Uint8List bytes, {
  int maxBytes = maxEncodedImageBytes,
  int maxEdge = maxEncodedImageEdge,
  int maxPixels = maxEncodedImagePixels,
}) {
  if (bytes.isEmpty) throw const FormatException('Not an image');
  if (bytes.length > maxBytes) throw const FormatException('Image is too large');
  img.Decoder? decoder;
  try {
    decoder = img.findDecoderForData(bytes);
  } catch (_) {
    throw const FormatException('Not an image');
  }
  if (decoder == null) throw const FormatException('Not an image');
  img.DecodeInfo? info;
  try {
    info = decoder.startDecode(bytes);
  } catch (_) {
    throw const FormatException('Not an image');
  }
  if (info == null) throw const FormatException('Not an image');
  final width = info.width;
  final height = info.height;
  if (width <= 0 || height <= 0) throw const FormatException('Not an image');
  if (width > maxEdge || height > maxEdge || width * height > maxPixels) {
    throw const FormatException('Image dimensions are too large');
  }
  return EncodedImageInfo(width: width, height: height);
}

/// Decodes an image after checking its header bounds.
img.Image decodeCheckedImage(
  Uint8List bytes, {
  int maxBytes = maxEncodedImageBytes,
  int maxEdge = maxEncodedImageEdge,
  int maxPixels = maxEncodedImagePixels,
}) {
  inspectEncodedImage(bytes, maxBytes: maxBytes, maxEdge: maxEdge, maxPixels: maxPixels);
  img.Decoder? decoder;
  img.Image? decoded;
  try {
    decoder = img.findDecoderForData(bytes);
    decoded = decoder?.decode(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) throw const FormatException('Not an image');
  return decoded;
}
