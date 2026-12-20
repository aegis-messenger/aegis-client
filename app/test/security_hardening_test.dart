import 'dart:typed_data';

import 'package:aegis/security_hardening.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('padToBucket hides exact plaintext length and unpads losslessly', () {
    final shortMsg = Uint8List.fromList('ok'.codeUnits);
    final medMsg = Uint8List.fromList(List.filled(200, 65));
    final paddedShort = padToBucket(shortMsg);
    final paddedMed = padToBucket(medMsg);

    // Both fit in the 256-byte bucket -> indistinguishable sizes on the wire
    expect(paddedShort.length, equals(256));
    expect(paddedMed.length, equals(256));

    expect(unpadFromBucket(paddedShort), equals(shortMsg));
    expect(unpadFromBucket(paddedMed), equals(medMsg));

    final larger = Uint8List.fromList(List.filled(300, 66));
    expect(padToBucket(larger).length, equals(1024));
    expect(unpadFromBucket(padToBucket(larger)), equals(larger));
  });

  test('sealSenderEnvelope hides sender from wire format and verifies on open', () async {
    final dh = X25519();
    final recipient = await dh.newKeyPair();
    final recipientPub = (await recipient.extractPublicKey()).bytes;

    final envelope = await sealSenderEnvelope(
      recipientX25519PublicBytes: recipientPub,
      innerPayload: {
        'sender': 'aegis:alice-secret-address',
        'body': 'Top secret double-ratchet ciphertext',
      },
    );

    // Wire format must not leak sender address in plaintext
    expect(envelope.toString(), isNot(contains('alice-secret-address')));

    final opened = await openSealedSenderEnvelope(
      recipientKeyPair: recipient,
      envelope: envelope,
    );
    expect(opened['sender'], equals('aegis:alice-secret-address'));
    expect(opened['body'], equals('Top secret double-ratchet ciphertext'));

    // Wrong recipient key must fail AEAD authentication
    final attacker = await dh.newKeyPair();
    await expectLater(
      openSealedSenderEnvelope(recipientKeyPair: attacker, envelope: envelope),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test('zeroize scrubs sensitive byte buffers and purgeExpiredMessages removes expired items', () {
    final secret = Uint8List.fromList([1, 2, 3, 4, 255, 128]);
    zeroize(secret);
    expect(secret.every((b) => b == 0), isTrue);

    final now = 1_700_000_100_000;
    final msgs = [
      {'id': 'expired', 'sentAt': now - 60_000, 'ttl': 30},
      {'id': 'active', 'sentAt': now - 10_000, 'ttl': 30},
      {'id': 'permanent', 'sentAt': now - 999_999, 'ttl': 0},
    ];
    final kept = purgeExpiredMessages(msgs, defaultTtlSeconds: 0, nowMs: now);
    expect(kept.map((m) => m['id']), equals(['active', 'permanent']));
  });
}
