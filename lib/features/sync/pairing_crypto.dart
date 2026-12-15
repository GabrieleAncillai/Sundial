import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

/// PIN hashing, pairing-key derivation, payload encryption and request
/// signatures.
///
/// The PIN itself never leaves the device. It is stored as a salted PBKDF2
/// hash and only checked locally before a pairing or settings action. Pairing
/// follows KDE Connect's verification-key scheme: both devices derive the same
/// short verification code from both TLS certificate fingerprints and a fresh
/// nonce, the user compares it on both screens, and the guest proves possession
/// of its device certificate with mutual TLS. No reusable secret travels in the
/// pairing request.
abstract final class PairingCrypto {
  static const pinIterations = 210000;
  static const pairingIterations = 150000;

  static final _random = Random.secure();

  static Uint8List randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(length, (_) => _random.nextInt(256)));

  static String randomBase64(int length) => base64Encode(randomBytes(length));

  /// URL-safe, unpadded. Used for request ids and approval tokens that travel
  /// in a path or a JSON body.
  static String randomBase64Url(int length) => base64UrlEncode(randomBytes(length)).replaceAll('=', '');

  static String newPinSalt() => randomBase64(16);

  /// A fresh random value mixed into the pairing verification code. It is not
  /// a secret; it only makes old transcripts unusable for a new pairing.
  static String newPairingNonce() => randomBase64Url(18);

  static String newSharedKey() => randomBase64(32);

  static String newMcpToken() => randomBase64(24);

  /// The short code shown on both devices during pairing, derived from both
  /// certificate fingerprints and the request nonce (the KDE Connect
  /// verification-key pattern). The sorted order makes both sides compute the
  /// same value without knowing who is host or guest. 12 hex chars = 48 bits.
  static String verificationCode({
    required String hostFingerprint,
    required String guestFingerprint,
    required String nonce,
  }) {
    final fingerprints = [hostFingerprint, guestFingerprint]..sort();
    final digest = crypto.sha256.convert(
      utf8.encode('sundial-verify-v2|${fingerprints[0]}|${fingerprints[1]}|$nonce'),
    );
    return digest.toString().substring(0, 12).toUpperCase();
  }

  static Future<String> hashPin(
    String pin, {
    required String saltBase64,
    int iterations = pinIterations,
  }) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: base64Decode(saltBase64));
    return base64Encode(await key.extractBytes());
  }

  /// Compares two byte sequences without an early exit.
  static bool constantTimeEquals(List<int> first, List<int> second) {
    if (first.length != second.length) return false;
    var difference = 0;
    for (var index = 0; index < first.length; index++) {
      difference |= first[index] ^ second[index];
    }
    return difference == 0;
  }

  /// Compares short ASCII tokens, such as an approval token, in constant time.
  static bool constantTimeStringEquals(String first, String second) =>
      constantTimeEquals(utf8.encode(first), utf8.encode(second));

  static Future<bool> verifyPin({
    required String pin,
    required String saltBase64,
    required String expectedHashBase64,
    int iterations = pinIterations,
  }) async {
    final actual = await hashPin(pin, saltBase64: saltBase64, iterations: iterations);
    return constantTimeEquals(base64Decode(actual), base64Decode(expectedHashBase64));
  }

  static Future<String> hmacBase64(String keyBase64, String message) async {
    final mac = await Hmac.sha256().calculateMac(
      utf8.encode(message),
      secretKey: SecretKey(base64Decode(keyBase64)),
    );
    return base64Encode(mac.bytes);
  }

  static Future<bool> verifyHmac(String keyBase64, String message, String expectedMacBase64) async {
    final actual = await hmacBase64(keyBase64, message);
    return constantTimeEquals(base64Decode(actual), base64Decode(expectedMacBase64));
  }

  /// Derives the short-lived transport key for the pairing exchange from both
  /// certificate fingerprints and the fresh nonce. The guest certificate is
  /// verified by mutual TLS before `/pair` is accepted, and both users match
  /// the verification code; the key only protects the shared-key payload in
  /// transit.
  static Future<String> derivePairingKey({
    required String hostFingerprint,
    required String guestFingerprint,
    required String nonce,
  }) async {
    final digest = await Sha256().hash(
      utf8.encode('sundial-pair-v2|$hostFingerprint|$guestFingerprint|$nonce'),
    );
    return base64Encode(digest.bytes);
  }

  static String pairRequestMessage({
    required String hostFingerprint,
    required String guestFingerprint,
    required String username,
    required String guestDeviceId,
    required String nonce,
  }) => 'pair|$hostFingerprint|$guestFingerprint|$username|$guestDeviceId|$nonce';

  static String pairAckMessage({
    required String hostFingerprint,
    required String guestFingerprint,
    required String nonce,
  }) => 'paired|$hostFingerprint|$guestFingerprint|$nonce';

  static Future<EncryptedPayload> encryptSharedKey({
    required String pairingKeyBase64,
    required String sharedKeyBase64,
  }) async {
    final nonce = randomBytes(12);
    final box = await AesGcm.with256bits().encrypt(
      base64Decode(sharedKeyBase64),
      secretKey: SecretKey(base64Decode(pairingKeyBase64)),
      nonce: nonce,
    );
    return EncryptedPayload(
      nonceBase64: base64Encode(box.nonce),
      cipherTextBase64: base64Encode(box.cipherText),
      macBase64: base64Encode(box.mac.bytes),
    );
  }

  static Future<String> decryptSharedKey({
    required String pairingKeyBase64,
    required EncryptedPayload payload,
  }) async {
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(
        base64Decode(payload.cipherTextBase64),
        nonce: base64Decode(payload.nonceBase64),
        mac: Mac(base64Decode(payload.macBase64)),
      ),
      secretKey: SecretKey(base64Decode(pairingKeyBase64)),
    );
    return base64Encode(clear);
  }

  static Future<String> bodyDigest(String body) async {
    final hash = await Sha256().hash(utf8.encode(body));
    return base64Encode(hash.bytes);
  }

  static Future<String> signRequest({
    required String sharedKeyBase64,
    required String method,
    required String path,
    required int timestamp,
    required String nonce,
    required String body,
  }) async {
    final canonical = '$method\n$path\n$timestamp\n$nonce\n${await bodyDigest(body)}';
    return hmacBase64(sharedKeyBase64, canonical);
  }

  static Future<bool> verifyRequest({
    required String sharedKeyBase64,
    required String method,
    required String path,
    required int timestamp,
    required String nonce,
    required String body,
    required String signatureBase64,
  }) async {
    final expected = await signRequest(
      sharedKeyBase64: sharedKeyBase64,
      method: method,
      path: path,
      timestamp: timestamp,
      nonce: nonce,
      body: body,
    );
    return constantTimeEquals(base64Decode(expected), base64Decode(signatureBase64));
  }
}

class EncryptedPayload {
  const EncryptedPayload({
    required this.nonceBase64,
    required this.cipherTextBase64,
    required this.macBase64,
  });

  final String nonceBase64;
  final String cipherTextBase64;
  final String macBase64;

  Map<String, Object?> toJson() => {'nonce': nonceBase64, 'cipherText': cipherTextBase64, 'mac': macBase64};

  factory EncryptedPayload.fromJson(Map<String, Object?> json) => EncryptedPayload(
    nonceBase64: '${json['nonce']}',
    cipherTextBase64: '${json['cipherText']}',
    macBase64: '${json['mac']}',
  );
}
