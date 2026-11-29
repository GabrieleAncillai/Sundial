import 'timezone_country_codes.dart';

/// The flag emoji for an IANA zone id, or `null` when the zone has no country.
///
/// Zones that span countries show the flag of the primary country; `UTC` and
/// the `Etc/*` families return `null` so callers can show a neutral marker.
String? timeZoneFlagEmoji(String timeZoneId) {
  final code = timeZoneCountryCodes[timeZoneId];
  return code == null ? null : _flagEmoji(code);
}

String _flagEmoji(String countryCode) =>
    String.fromCharCodes(countryCode.codeUnits.map((unit) => 0x1F1E6 + unit - 0x41));
