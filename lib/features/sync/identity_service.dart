import 'dart:io';
import 'dart:isolate';

import 'package:uuid/uuid.dart';

import '../../models/local_identity.dart';
import '../../services/planner_repository.dart';
import 'device_certificate.dart';
import 'pairing_crypto.dart';

class IdentityException implements Exception {
  const IdentityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Creates and updates this device's local identity.
class IdentityService {
  IdentityService(
    this._repository, {
    DateTime Function()? clock,
    this.certificateKeySize = 2048,
    String Function()? deviceId,
  }) : _clock = clock ?? DateTime.now,
       _deviceId = deviceId ?? (() => const Uuid().v4());

  final PlannerRepository _repository;
  final DateTime Function() _clock;
  final String Function() _deviceId;
  final int certificateKeySize;

  static const minPinLength = 6;
  static const maxPinLength = 12;
  static const legacyMinPinLength = 4;
  static const maxPinAttempts = 5;
  static const pinLockout = Duration(minutes: 1);

  int _failedPinAttempts = 0;
  DateTime? _lockedUntil;

  Future<LocalIdentity?> read() => _repository.readIdentity();

  static String defaultDeviceName() {
    final host = Platform.localHostname.trim();
    return host.isEmpty ? 'This device' : host;
  }

  Future<LocalIdentity> create({
    required String username,
    required String deviceName,
    required String pin,
  }) async {
    if (await _repository.readIdentity() != null) {
      throw const IdentityException('This device already has an identity');
    }
    _validate(username, deviceName);
    final normalizedPin = _validateNewPin(pin);

    final id = _deviceId();
    final salt = PairingCrypto.newPinSalt();
    final keySize = certificateKeySize;
    // RSA key generation and PBKDF2 are CPU-bound; keep them off the UI
    // isolate so the first frame and dialog stay responsive. Only plain values
    // cross the isolate boundary (never the repository/database handle).
    final material = await Isolate.run(() async {
      final hash = await PairingCrypto.hashPin(normalizedPin, saltBase64: salt);
      final certificate = await generateDeviceCertificate(deviceId: id, keySize: keySize);
      return [hash, certificate.certificatePem, certificate.privateKeyPem];
    });
    final now = _clock().toUtc();
    final identity = LocalIdentity(
      deviceId: id,
      deviceName: deviceName.trim(),
      username: username.trim(),
      pinSalt: salt,
      pinHash: material[0],
      certificatePem: material[1],
      privateKeyPem: material[2],
      mcpToken: PairingCrypto.newMcpToken(),
      createdAt: now,
      updatedAt: now,
    );
    await _repository.saveIdentity(identity);
    return identity;
  }

  Future<bool> verifyPin(LocalIdentity identity, String pin) async {
    final now = _clock().toUtc();
    final lockedUntil = _lockedUntil;
    if (lockedUntil != null) {
      if (now.isBefore(lockedUntil)) return false;
      _lockedUntil = null;
      _failedPinAttempts = 0;
    }
    final normalized = pin.trim();
    if (!_isPinFormat(normalized, minLength: legacyMinPinLength)) return false;
    final salt = identity.pinSalt;
    final hash = identity.pinHash;
    final valid = await Isolate.run(
      () => PairingCrypto.verifyPin(pin: normalized, saltBase64: salt, expectedHashBase64: hash),
    );
    if (valid) {
      _failedPinAttempts = 0;
      _lockedUntil = null;
    } else {
      _failedPinAttempts++;
      if (_failedPinAttempts >= maxPinAttempts) {
        _failedPinAttempts = 0;
        _lockedUntil = now.add(pinLockout);
      }
    }
    return valid;
  }

  Future<LocalIdentity> updateProfile(
    LocalIdentity identity, {
    required String username,
    required String deviceName,
  }) async {
    _validate(username, deviceName);
    final updated = identity.copyWith(
      username: username.trim(),
      deviceName: deviceName.trim(),
      updatedAt: _clock().toUtc(),
    );
    await _repository.saveIdentity(updated);
    return updated;
  }

  Future<LocalIdentity> changePin(LocalIdentity identity, String pin) async {
    final normalized = _validateNewPin(pin);
    final salt = PairingCrypto.newPinSalt();
    final hash = await Isolate.run(() => PairingCrypto.hashPin(normalized, saltBase64: salt));
    final updated = identity.copyWith(pinSalt: salt, pinHash: hash, updatedAt: _clock().toUtc());
    await _repository.saveIdentity(updated);
    return updated;
  }

  Future<LocalIdentity> rotateMcpToken(LocalIdentity identity) async {
    final updated = identity.copyWith(mcpToken: PairingCrypto.newMcpToken(), updatedAt: _clock().toUtc());
    await _repository.saveIdentity(updated);
    return updated;
  }

  void _validate(String username, String deviceName) {
    if (username.trim().isEmpty) throw const IdentityException('Choose a username');
    if (deviceName.trim().isEmpty) throw const IdentityException('Name this device');
  }

  static bool _isPinFormat(String value, {required int minLength}) =>
      value.length >= minLength && value.length <= maxPinLength && RegExp(r'^\d+$').hasMatch(value);

  static String _validateNewPin(String pin) {
    final normalized = pin.trim();
    if (normalized.length < minPinLength) {
      throw const IdentityException('The PIN needs at least six digits');
    }
    if (normalized.length > maxPinLength) {
      throw const IdentityException('The PIN cannot be longer than 12 digits');
    }
    if (!RegExp(r'^\d+$').hasMatch(normalized)) {
      throw const IdentityException('The PIN can only contain digits');
    }
    return normalized;
  }
}

/// A friendly short form of a SHA-256 fingerprint for screenshots and labels.
String shortFingerprint(String fingerprint) {
  if (fingerprint.length <= 16) return fingerprint;
  return '${fingerprint.substring(0, 8)}…${fingerprint.substring(fingerprint.length - 8)}';
}

/// A compact greeting that avoids exposing the full username in logs.
String identityLabel(LocalIdentity identity) => '${identity.username} · ${identity.deviceName}';
