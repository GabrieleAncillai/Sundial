import 'package:sundial_core/sundial_core.dart';

/// Backwards-compatible names for the shared asset catalog in sundial_core.
///
/// The full list (fiat, metals and crypto) lives in
/// `packages/sundial_core/lib/src/finance/currencies.dart` so the database,
/// conversions and the picker all agree on codes, kinds and decimals.
typedef CurrencyInfo = CurrencyAsset;

const List<CurrencyAsset> currencyCatalog = currencyAssets;

CurrencyAsset? currencyInfoFor(String code) => currencyAssetFor(code);
