import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  group('a Colombian supermarket receipt', () {
    const text = '''
SUPERMERCADO ÉXITO
NIT 900.123.456-7
Factura de venta 12345
12/12/2026 15:42
Arroz 12.000
Leche 8.500
TOTAL 184.300,00
COP
''';

    test('reads merchant, total, date and currency', () {
      final receipt = parseReceipt(text, defaultCurrency: 'COP');
      expect(receipt.merchant, 'SUPERMERCADO ÉXITO');
      expect(receipt.merchantConfidence, ReceiptConfidence.medium);
      expect(receipt.totalMinor, 18430000);
      expect(receipt.totalConfidence, ReceiptConfidence.high);
      expect(receipt.currency, 'COP');
      expect(receipt.currencyConfidence, ReceiptConfidence.high);
      expect(receipt.currencyAmbiguous, isFalse);
      expect(receipt.date, LocalDate.parse('2026-12-12'));
      expect(receipt.dateConfidence, ReceiptConfidence.medium);
    });

    test('the total is not confused with the item count', () {
      const withCount = 'Panadería\nTotal artículos 3\nTOTAL 184.300,00\nCOP';
      final receipt = parseReceipt(withCount, defaultCurrency: 'COP');
      expect(receipt.totalMinor, 18430000);
    });

    test('total a pagar outranks a plain subtotal-free total line', () {
      const withDiscount = 'Tienda\nTotal descuento 5.000\nTotal a pagar 179.300,00\nCOP';
      final receipt = parseReceipt(withDiscount, defaultCurrency: 'COP');
      expect(receipt.totalMinor, 17930000);
      expect(receipt.totalConfidence, ReceiptConfidence.high);
    });
  });

  group('an English receipt with a bare dollar sign', () {
    const text = '''
Corner Cafe
INVOICE 0042
Date 02/12/2026
Coffee 3.50
Total \$1,284.00
''';

    test('flags the ambiguous currency and uses the default', () {
      final receipt = parseReceipt(text, defaultCurrency: 'USD');
      expect(receipt.merchant, 'Corner Cafe');
      expect(receipt.totalMinor, 128400);
      expect(receipt.currency, 'USD');
      expect(receipt.currencyAmbiguous, isTrue);
      expect(receipt.currencyConfidence, ReceiptConfidence.medium);
      expect(receipt.date, LocalDate.parse('2026-12-02'));
    });

    test('honours the month-first convention when asked', () {
      final receipt = parseReceipt(text, defaultCurrency: 'USD', dayFirst: false);
      expect(receipt.date, LocalDate.parse('2026-02-12'));
    });
  });

  test('an explicit ISO code overrides the default', () {
    final receipt = parseReceipt('Desk lamp\nTotal USD 45.50\n3 Jan 2025', defaultCurrency: 'COP');
    expect(receipt.currency, 'USD');
    expect(receipt.currencyConfidence, ReceiptConfidence.high);
    expect(receipt.totalMinor, 4550);
    expect(receipt.date, LocalDate.parse('2025-01-03'));
  });

  test('a named Spanish month is a high-confidence date', () {
    final receipt = parseReceipt(
      'Panadería La 18\n3 septiembre 2025\nTotal a pagar 12.000',
      defaultCurrency: 'COP',
    );
    expect(receipt.date, LocalDate.parse('2025-09-03'));
    expect(receipt.dateConfidence, ReceiptConfidence.high);
    expect(receipt.totalMinor, 1200000);
  });

  test('the ISO date form is preferred over the numeric one', () {
    final receipt = parseReceipt('Shop\n2025-01-09\n12/12/2026\nTotal 10.00', defaultCurrency: 'USD');
    expect(receipt.date, LocalDate.parse('2025-01-09'));
    expect(receipt.dateConfidence, ReceiptConfidence.high);
  });

  test('without a total keyword the largest number is proposed with low confidence', () {
    final receipt = parseReceipt('Panadería\nCafé 12.000\nJugo 8.000', defaultCurrency: 'COP');
    expect(receipt.totalMinor, 1200000);
    expect(receipt.totalConfidence, ReceiptConfidence.low);
    expect(receipt.date, isNull);
    expect(receipt.currency, 'COP');
    expect(receipt.currencyConfidence, ReceiptConfidence.low);
  });

  test('a date alone does not become the total', () {
    final receipt = parseReceipt('12/12/2026', defaultCurrency: 'COP');
    expect(receipt.totalMinor, isNull);
    expect(receipt.date, LocalDate.parse('2026-12-12'));
  });

  test('an impossible date is ignored instead of throwing', () {
    final receipt = parseReceipt('Shop\n32/13/2026\nTotal 10.00', defaultCurrency: 'USD');
    expect(receipt.date, isNull);
    expect(receipt.totalMinor, 1000);
  });

  test('empty or junk text yields an empty result', () {
    expect(parseReceipt('   \n  ').isEmpty, isTrue);
    expect(parseReceipt('', defaultCurrency: 'COP').isEmpty, isTrue);
  });

  test('a four-digit year is never taken as an amount', () {
    final receipt = parseReceipt('Shop\n2026\nTOTAL 10.00', defaultCurrency: 'USD');
    expect(receipt.totalMinor, 1000);
  });

  test('euro and pound symbols map to their currencies', () {
    expect(parseReceipt('Panadería\nTotal 12,50 €').currency, 'EUR');
    expect(parseReceipt('Bakery\nTotal £12.50').currency, 'GBP');
  });

  test('a total label whose amount sits on the next line still wins', () {
    final receipt = parseReceipt(
      'SUPERMERCADO LA CANASTA\nNIT 900.123.456-7\nTOTAL\n184.300,00\nCOP',
      defaultCurrency: 'COP',
    );
    expect(receipt.totalMinor, 18430000);
    expect(receipt.merchant, 'SUPERMERCADO LA CANASTA');
    expect(receipt.totalConfidence, ReceiptConfidence.medium);
  });

  test('a label-only line never borrows an amount from a wordy next line', () {
    final receipt = parseReceipt('Shop\nTOTAL\nCliente frecuente 99\nCOP', defaultCurrency: 'COP');
    // No keyword line yields a total; the low-confidence fallback takes 99.
    expect(receipt.totalMinor, 9900);
    expect(receipt.totalConfidence, ReceiptConfidence.low);
  });

  test('a keyword line directly below stops the look-ahead', () {
    final receipt = parseReceipt('Shop\nTOTAL\nSUBTOTAL 50.00\nCOP', defaultCurrency: 'COP');
    expect(receipt.totalMinor, 5000);
  });

  test('a two-column OCR dump still yields the total, not the NIT', () {
    final receipt = parseReceipt(
      'SUPERMERCADO LA CANASTA\nNIT 900.123.456-7\nFactura de venta 4521\n'
      '14/12/2026 15:31\nArroz\nLeche\nPan\nTOTAL\nCOP\n12.000\n8.500\n4.200\n184.300,00',
      defaultCurrency: 'COP',
    );
    expect(receipt.totalMinor, 18430000);
    expect(receipt.totalConfidence, ReceiptConfidence.medium);
    expect(receipt.merchant, 'SUPERMERCADO LA CANASTA');
    expect(receipt.date, LocalDate.parse('2026-12-14'));
  });
}
