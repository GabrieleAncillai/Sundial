import 'l10n.dart';

/// Maps the exception strings thrown by sync, import and backup services to
/// localized text. Unknown errors fall back to the exception message without
/// the technical class prefix.
String localizedErrorText(AppLocalizations l10n, Object error) {
  final raw = error.toString();
  if (raw.startsWith('BackupVersionException:')) return l10n.errorBackupNewerVersion;
  var message = raw;
  for (final prefix in const [
    'BackupFormatException: ',
    'BackupMediaLimitException: ',
    'FormatException: ',
    'IdentityException: ',
    'LanClientException: ',
  ]) {
    if (message.startsWith(prefix)) {
      message = message.substring(prefix.length);
      break;
    }
  }
  if (message.startsWith('Unsupported schema version')) return l10n.errorBackupUnsupportedVersion;
  if (message.startsWith('The device sent invalid')) return l10n.errorInvalidSyncData;
  switch (message) {
    case 'The other device needs a Sundial update before it can pair':
      return l10n.errorPeerNeedsUpdate;
    case 'The other device is already handling a pairing request':
      return l10n.errorPairingBusy;
    case 'Both devices must use the same username':
      return l10n.errorUsernameMismatch;
    case 'The pairing request was not accepted':
      return l10n.errorPairingNotAccepted;
    case 'Unexpected answer from the device':
    case 'The device did not identify itself after pairing':
      return l10n.errorUnexpectedResponse;
    case 'The device could not prove the pairing code':
    case 'The code was not accepted':
      return l10n.errorPairingCodeMismatch;
    case 'The device did not answer in time':
      return l10n.errorDeviceTimeout;
    case 'Could not reach the device on this network':
      return l10n.errorDeviceUnreachable;
    case 'The device is offline':
      return l10n.errorDeviceOffline;
    case 'The device certificate changed':
    case 'The device certificate changed during pairing':
    case 'The device certificate did not match the pinned one':
    case 'The certificate fingerprint did not match':
    case 'No certificate was presented':
      return l10n.errorCertificateChanged;
    case 'That address is not a Sundial device':
      return l10n.errorNotSundialDevice;
    case 'The pairing request was not approved':
      return l10n.errorPairingNotApproved;
    case 'The pairing is no longer valid':
      return l10n.errorPairingInvalid;
    case 'The pairing request is no longer available':
      return l10n.errorPairingExpired;
    case 'That is this device':
      return l10n.errorSelfPair;
    case 'The PIN is not correct':
    case 'PIN is incorrect':
      return l10n.errorPinIncorrect;
    case 'The PIN needs at least six digits':
      return l10n.errorPinTooShort;
    case 'The PIN cannot be longer than 12 digits':
      return l10n.errorPinTooLong;
    case 'The PIN can only contain digits':
      return l10n.errorPinDigitsOnly;
    case 'Choose a username':
      return l10n.errorChooseUsername;
    case 'Name this device':
      return l10n.errorNameDevice;
    case 'Set a username and PIN first':
      return l10n.errorSetupIdentity;
    case 'This device already has an identity':
      return l10n.errorIdentityExists;
    case 'The device sent an oversized response':
      return l10n.errorResponseTooLarge;
    case 'The device rejected the sync request':
      return l10n.errorSyncRejected;
    case 'Backup file is too large':
      return l10n.errorBackupTooLarge;
    case 'Not a Sundial backup':
      return l10n.errorNotBackup;
    case 'Backup media is too large':
    case 'A media file is too large for a backup':
    case 'Backup contains too many media files':
      return l10n.errorBackupMediaTooLarge;
    case 'Import file is too large':
      return l10n.errorImportTooLarge;
    case 'CSV file has too many rows':
      return l10n.errorImportTooManyRows;
  }
  return message;
}
