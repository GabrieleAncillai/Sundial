import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/timezone/timezone_country_codes.dart';
import 'package:sundial/core/timezone/timezone_flags.dart';

void main() {
  test('maps a zone id to its primary country flag', () {
    expect(timeZoneFlagEmoji('Europe/Madrid'), '🇪🇸');
    expect(timeZoneFlagEmoji('America/Bogota'), '🇨🇴');
    expect(timeZoneFlagEmoji('Asia/Kolkata'), '🇮🇳');
  });

  test('has no flag for country-less zones', () {
    expect(timeZoneFlagEmoji('Etc/UTC'), isNull);
    expect(timeZoneFlagEmoji('UTC'), isNull);
    expect(timeZoneFlagEmoji('not/a-zone'), isNull);
  });

  test('every mapped country code is a valid ISO alpha-2 pair', () {
    expect(timeZoneCountryCodes, isNotEmpty);
    for (final entry in timeZoneCountryCodes.entries) {
      expect(entry.value, matches(RegExp(r'^[A-Z]{2}$')), reason: entry.key);
    }
  });
}
