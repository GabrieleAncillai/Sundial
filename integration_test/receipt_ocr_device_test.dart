import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:sundial/features/finance/capture/receipt_image_processor.dart';
import 'package:sundial/features/finance/capture/receipt_ocr_service.dart';
import 'package:sundial_core/sundial_core.dart';

/// Builds a photographed-looking receipt using the same fonts as the app's
/// widget tests; ASCII only, because the bitmap font has no accents.
List<int> _receiptJpeg() {
  final image = img.Image(width: 1000, height: 1600, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(250, 250, 245));
  var y = 60;
  void line(String text, {img.BitmapFont? font, int step = 70}) {
    img.drawString(image, text, font: font ?? img.arial24, x: 60, y: y, color: img.ColorRgb8(20, 20, 20));
    y += step;
  }

  line('SUPERMERCADO LA CANASTA', font: img.arial48, step: 110);
  line('NIT 900.123.456-7');
  line('Calle 10 # 43-20');
  line('');
  line('Arroz              12.000');
  line('Leche               8.500');
  line('Pan                 4.200');
  line('--------------------------------', step: 50);
  line('TOTAL A PAGAR      184.300,00', font: img.arial48, step: 90);
  line('14 dic 2026');
  line('COP');
  line('');
  line('Gracias por su compra');
  return img.encodeJpg(image, quality: 90);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PP-OCRv6 reads a generated receipt on device', (tester) async {
    expect(ReceiptOcrService.isSupported, isTrue, reason: 'Run this integration test on Android');
    final temp = await Directory.systemTemp.createTemp('sundial_ocr_device_');
    addTearDown(() => temp.delete(recursive: true));
    // Exercise the same preprocessing the capture page applies before OCR.
    final prepared = prepareReceiptImage(Uint8List.fromList(_receiptJpeg()));
    final file = File('${temp.path}/receipt.jpg')..writeAsBytesSync(prepared);

    final result = await ReceiptOcrService().recognize(file);

    expect(result, isNotNull);
    expect(result!.text, contains('SUPERMERCADO LA CANASTA'));
    expect(result.text, contains('184.300,00'));
    expect(result.confidence, greaterThan(0.5));

    final parsed = parseReceipt(result.text, defaultCurrency: 'COP');
    expect(parsed.merchant, 'SUPERMERCADO LA CANASTA');
    expect(parsed.totalMinor, 184300);
    expect(parsed.currency, 'COP');
    expect(parsed.date, const LocalDate(2026, 12, 14));
  });
}
