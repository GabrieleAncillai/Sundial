import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/error_text.dart';
import 'package:sundial/l10n/app_localizations_en.dart';
import 'package:sundial/l10n/app_localizations_es.dart';

void main() {
  test('maps common sync, backup and import errors to localized text', () {
    final english = AppLocalizationsEn();
    final spanish = AppLocalizationsEs();

    expect(
      localizedErrorText(english, 'LanClientException: The PIN is not correct'),
      'The PIN is not correct',
    );
    expect(
      localizedErrorText(spanish, 'IdentityException: The PIN needs at least six digits'),
      contains('seis'),
    );
    expect(
      localizedErrorText(english, 'BackupFormatException: Not a Sundial backup'),
      'That file is not a Sundial backup',
    );
    expect(
      localizedErrorText(spanish, 'BackupMediaLimitException: Backup media is too large'),
      contains('fotos'),
    );
    expect(localizedErrorText(spanish, 'FormatException: CSV file has too many rows'), contains('filas'));
    expect(localizedErrorText(english, 'some unknown failure'), 'some unknown failure');
  });
}
