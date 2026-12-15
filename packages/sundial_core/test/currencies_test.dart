import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  group('catalog', () {
    test('carries the full Frankfurter asset list with kinds and symbols', () {
      expect(currencyAssets.length, 200);
      expect(currencyAssetsOfKind(CurrencyKind.fiat).length, 161);
      expect(currencyAssetsOfKind(CurrencyKind.crypto).length, 35);
      expect(currencyAssetsOfKind(CurrencyKind.metal).length, 4);
      final btc = currencyAssetFor('btc')!;
      expect(btc.name, 'Bitcoin');
      expect(btc.kind, CurrencyKind.crypto);
      expect(btc.symbol, '₿');
      expect(currencyAssetFor('USDC')!.name, 'USD Coin');
      expect(currencyAssetFor('XAU')!.kind, CurrencyKind.metal);
      expect(currencyAssetFor('COP')!.name, 'Colombian Peso');
      expect(currencyAssetFor('NOPE'), isNull);
    });

    test('the most-used currencies stay first for quick picking', () {
      expect(currencyAssets.take(4).map((asset) => asset.code), ['USD', 'COP', 'EUR', 'MXN']);
    });

    test('exponents follow ISO rules, COP has none and crypto uses its own', () {
      expect(minorUnitsFor('COP'), 0);
      expect(minorUnitsFor('JPY'), 0);
      expect(minorUnitsFor('USD'), 2);
      expect(minorUnitsFor('KWD'), 3);
      expect(minorUnitsFor('BTC'), 8);
      expect(minorUnitsFor('ETH'), 8);
      expect(minorUnitsFor('USDC'), 6);
      expect(minorUnitsFor('USDT'), 6);
      expect(minorUnitsFor('XRP'), 6);
      expect(minorUnitsFor('XAU'), 4);
      expect(minorUnitsFor('ZZZ'), 2);
    });
  });
}
