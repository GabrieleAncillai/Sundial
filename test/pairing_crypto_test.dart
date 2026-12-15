import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/sync/pairing_crypto.dart';

void main() {
  test('hashes and verifies a PIN without keeping the PIN', () async {
    final salt = PairingCrypto.newPinSalt();
    final hash = await PairingCrypto.hashPin('4821', saltBase64: salt, iterations: 1000);
    expect(hash, isNot(contains('4821')));
    expect(
      await PairingCrypto.verifyPin(
        pin: '4821',
        saltBase64: salt,
        expectedHashBase64: hash,
        iterations: 1000,
      ),
      isTrue,
    );
    expect(
      await PairingCrypto.verifyPin(
        pin: '4822',
        saltBase64: salt,
        expectedHashBase64: hash,
        iterations: 1000,
      ),
      isFalse,
    );
  });

  test('compares byte sequences without early exit', () {
    expect(PairingCrypto.constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
    expect(PairingCrypto.constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
    expect(PairingCrypto.constantTimeEquals([1, 2], [1, 2, 3]), isFalse);
  });

  test('compares short string tokens in constant time', () {
    expect(PairingCrypto.constantTimeStringEquals('token-abc', 'token-abc'), isTrue);
    expect(PairingCrypto.constantTimeStringEquals('token-abc', 'token-abd'), isFalse);
    expect(PairingCrypto.constantTimeStringEquals('token-abc', 'token-ab'), isFalse);
  });

  test('creates url-safe unpadded request ids and approval tokens', () {
    final first = PairingCrypto.randomBase64Url(24);
    final second = PairingCrypto.randomBase64Url(24);
    expect(first, matches(RegExp(r'^[A-Za-z0-9_-]{32}$')));
    expect(second, matches(RegExp(r'^[A-Za-z0-9_-]{32}$')));
    expect(first, isNot(second));
  });

  test('both sides derive the same verification code from certificates and nonce', () {
    final host = PairingCrypto.verificationCode(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'b' * 64,
      nonce: 'nonce-1234567890',
    );
    final guest = PairingCrypto.verificationCode(
      hostFingerprint: 'b' * 64,
      guestFingerprint: 'a' * 64,
      nonce: 'nonce-1234567890',
    );
    expect(host, guest);
    expect(host, matches(RegExp(r'^[0-9A-F]{12}$')));

    final wrongNonce = PairingCrypto.verificationCode(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'b' * 64,
      nonce: 'nonce-1234567891',
    );
    expect(wrongNonce, isNot(host));

    final wrongCert = PairingCrypto.verificationCode(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'c' * 64,
      nonce: 'nonce-1234567890',
    );
    expect(wrongCert, isNot(host));
  });

  test('both sides derive the same pairing key only with the same inputs', () async {
    final host = await PairingCrypto.derivePairingKey(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'b' * 64,
      nonce: 'nonce-1234567890',
    );
    final guest = await PairingCrypto.derivePairingKey(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'b' * 64,
      nonce: 'nonce-1234567890',
    );
    expect(host, guest);

    final wrongNonce = await PairingCrypto.derivePairingKey(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'b' * 64,
      nonce: 'nonce-1234567891',
    );
    expect(wrongNonce, isNot(host));

    final wrongCert = await PairingCrypto.derivePairingKey(
      hostFingerprint: 'a' * 64,
      guestFingerprint: 'c' * 64,
      nonce: 'nonce-1234567890',
    );
    expect(wrongCert, isNot(host));
  });

  test('encrypts the shared key for the pairing key only', () async {
    final key = PairingCrypto.randomBase64(32);
    final shared = PairingCrypto.randomBase64(32);
    final payload = await PairingCrypto.encryptSharedKey(pairingKeyBase64: key, sharedKeyBase64: shared);
    expect(await PairingCrypto.decryptSharedKey(pairingKeyBase64: key, payload: payload), shared);

    final other = PairingCrypto.randomBase64(32);
    await expectLater(
      PairingCrypto.decryptSharedKey(pairingKeyBase64: other, payload: payload),
      throwsA(anything),
    );
  });

  test('signs a request and rejects a changed body, path or key', () async {
    final key = PairingCrypto.randomBase64(32);
    const path = '/sundial/v1/query?resource=summary';
    final signature = await PairingCrypto.signRequest(
      sharedKeyBase64: key,
      method: 'GET',
      path: path,
      timestamp: 1700000000,
      nonce: 'abcdefgh12345678',
      body: '',
    );
    expect(
      await PairingCrypto.verifyRequest(
        sharedKeyBase64: key,
        method: 'GET',
        path: path,
        timestamp: 1700000000,
        nonce: 'abcdefgh12345678',
        body: '',
        signatureBase64: signature,
      ),
      isTrue,
    );
    expect(
      await PairingCrypto.verifyRequest(
        sharedKeyBase64: key,
        method: 'GET',
        path: '$path&start=2026-11-09',
        timestamp: 1700000000,
        nonce: 'abcdefgh12345678',
        body: '',
        signatureBase64: signature,
      ),
      isFalse,
    );
    expect(
      await PairingCrypto.verifyRequest(
        sharedKeyBase64: PairingCrypto.randomBase64(32),
        method: 'GET',
        path: path,
        timestamp: 1700000000,
        nonce: 'abcdefgh12345678',
        body: '',
        signatureBase64: signature,
      ),
      isFalse,
    );
  });
}
