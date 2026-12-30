import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sundial/features/finance/capture/receipt_image_processor.dart';
import 'package:sundial/features/finance/capture/receipt_ocr_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';

Uint8List _pngReceipt({int width = 300, int height = 500}) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(250, 250, 245));
  img.fillRect(image, x1: 20, y1: 40, x2: width - 20, y2: 70, color: img.ColorRgb8(20, 20, 20));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('prepareReceiptImage', () {
    test('caps the long edge and re-encodes as JPEG', () {
      final source = _pngReceipt(width: 3000, height: 1200);
      final processed = prepareReceiptImage(source);

      expect(processed.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
      final decoded = img.decodeJpg(processed)!;
      expect(decoded.width, 2000);
      expect(decoded.height, 800);
    });

    test('leaves a small image at its size', () {
      final source = _pngReceipt(width: 200, height: 100);
      final decoded = img.decodeJpg(prepareReceiptImage(source))!;
      expect(decoded.width, 200);
      expect(decoded.height, 100);
    });

    test('rejects bytes that are not an image', () {
      expect(() => prepareReceiptImage(Uint8List.fromList([1, 2, 3, 4])), throwsFormatException);
    });
  });

  group('prepareReceiptForStorage', () {
    test('caps the long edge at 2048 and keeps colour', () {
      final image = img.Image(width: 3000, height: 1200, numChannels: 3);
      img.fill(image, color: img.ColorRgb8(200, 30, 30));
      final stored = prepareReceiptForStorage(Uint8List.fromList(img.encodePng(image)));
      expect(stored.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
      final decoded = img.decodeJpg(stored)!;
      expect(decoded.width, 2048);
      expect(decoded.height, 819);
      final pixel = decoded.getPixel(20, 20);
      expect(pixel.r, greaterThan(pixel.b));
    });

    test('leaves a small image at its size', () {
      final stored = prepareReceiptForStorage(_pngReceipt(width: 200, height: 100));
      final decoded = img.decodeJpg(stored)!;
      expect(decoded.width, 200);
      expect(decoded.height, 100);
    });

    test('rejects bytes that are not an image', () {
      expect(() => prepareReceiptForStorage(Uint8List.fromList([1, 2, 3, 4])), throwsFormatException);
    });
  });

  group('ReceiptStore', () {
    late Directory directory;
    late ReceiptStore store;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('sundial-receipts');
      store = ReceiptStore(root: () async => directory);
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    test('stores content-addressed bytes and returns the same id twice', () async {
      final bytes = _pngReceipt(width: 40, height: 40);
      final first = await store.save(bytes);
      final second = await store.save(bytes);

      expect(first, second);
      expect(ReceiptStore.isReceiptId(first), isTrue);
      expect(directory.listSync().length, 1);

      final file = await store.fileFor(first);
      expect(file, isNotNull);
      expect(await file!.readAsBytes(), bytes);
    });

    test('accepts JPEG magic bytes', () async {
      final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10, 0x4A, 0x46]);
      final id = await store.save(jpeg);
      expect((await store.fileFor(id))!.path, endsWith('.jpg'));
    });

    test('rejects oversized and non-image input', () async {
      await expectLater(store.save(Uint8List(maxReceiptBytes + 1)), throwsA(isA<ReceiptTooLargeException>()));
      await expectLater(store.save(Uint8List.fromList([1, 2, 3])), throwsA(isA<ReceiptFormatException>()));
    });

    test('refuses ids that are not content addresses', () async {
      expect(await store.fileFor('../../etc/passwd'), isNull);
      expect(await store.fileFor('a' * 63), isNull);
    });

    test('deletes a stored receipt', () async {
      final id = await store.save(_pngReceipt(width: 20, height: 20));
      await store.delete(id);
      expect(await store.fileFor(id), isNull);
    });
  });

  test('OCR is unsupported off Android and returns null instead of throwing', () async {
    expect(ReceiptOcrService.isSupported, isFalse);
    final temp = await Directory.systemTemp.createTemp('sundial-ocr');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/receipt.jpg')..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
    expect(await ReceiptOcrService().recognize(file), isNull);
  });

  group('ReceiptOcrService platform channel', () {
    const channel = MethodChannel('sundial/receipt_ocr');

    test('sends the receipt path and decodes text and confidence', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final temp = await Directory.systemTemp.createTemp('sundial-ocr-channel');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/receipt.jpg')..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
      MethodCall? seen;
      messenger.setMockMethodCallHandler(channel, (call) async {
        seen = call;
        return {'text': 'SUPERMERCADO\nTotal 12,50', 'confidence': 0.875, 'lineCount': 2};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final result = await ReceiptOcrService(supportedOverride: true).recognize(file);

      expect(seen?.method, 'read');
      expect((seen?.arguments as Map)['path'], file.path);
      expect(result?.text, 'SUPERMERCADO\nTotal 12,50');
      expect(result?.confidence, 0.875);
    });

    test('returns an empty result for an empty payload and tolerates missing fields', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final temp = await Directory.systemTemp.createTemp('sundial-ocr-empty');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/receipt.jpg')..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
      messenger.setMockMethodCallHandler(channel, (call) async => <String, dynamic>{});
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final result = await ReceiptOcrService(supportedOverride: true).recognize(file);

      expect(result?.text, '');
      expect(result?.confidence, 0);
    });

    test('surfaces a native failure instead of pretending OCR is unavailable', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final temp = await Directory.systemTemp.createTemp('sundial-ocr-error');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/receipt.jpg')..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'ocr_failed', message: 'model load failed');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await expectLater(
        ReceiptOcrService(supportedOverride: true).recognize(file),
        throwsA(isA<PlatformException>()),
      );
    });
  });
}
