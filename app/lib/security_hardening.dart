import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Defense-in-depth security primitives for Aegis Client 1.0.0:
/// - Fixed-bucket traffic padding (prevents ciphertext size correlation)
/// - Sealed-sender ephemeral X25519 + AES-256-GCM envelopes (hides sender from relay nodes)
/// - Ephemeral disappearing message filtering
/// - Best-effort memory scrubbing for sensitive byte buffers

const List<int> kPaddingBuckets = [256, 1024, 4096, 16384, 65536];
final _rng = Random.secure();
final _x25519 = X25519();
final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
final _aesGcm = AesGcm.with256bits();

/// Overwrites every byte of a sensitive buffer with zeros.
void zeroize(Uint8List buffer) {
  for (var i = 0; i < buffer.length; i++) {
    buffer[i] = 0;
  }
}

/// Pads [plaintext] into a fixed power-of-four size bucket using a 4-byte
/// big-endian length prefix + cryptographically random filler bytes.
Uint8List padToBucket(Uint8List plaintext) {
  final needed = 4 + plaintext.length;
  var bucket = kPaddingBuckets.last;
  for (final b in kPaddingBuckets) {
    if (needed <= b) {
      bucket = b;
      break;
    }
  }
  if (needed > bucket) {
    // Round up to next 16 KiB multiple for very large payloads
    bucket = ((needed + 16383) ~/ 16384) * 16384;
  }
  final out = Uint8List(bucket);
  final bd = ByteData.sublistView(out);
  bd.setUint32(0, plaintext.length, Endian.big);
  out.setRange(4, 4 + plaintext.length, plaintext);
  for (var i = 4 + plaintext.length; i < bucket; i++) {
    out[i] = _rng.nextInt(256);
  }
  return out;
}

/// Removes bucket padding and returns the exact original plaintext bytes.
Uint8List unpadFromBucket(Uint8List padded) {
  if (padded.length < 4) {
    throw const FormatException('Truncated padded payload');
  }
  final len = ByteData.sublistView(padded).getUint32(0, Endian.big);
  if (4 + len > padded.length) {
    throw const FormatException('Corrupt padding length');
  }
  return Uint8List.fromList(padded.sublist(4, 4 + len));
}

/// Encrypts [innerPayload] (which carries sender identity + ciphertext) inside
/// an anonymous ephemeral X25519 + AES-256-GCM envelope so relay nodes cannot
/// observe the sender's address or exact message length.
Future<Map<String, String>> sealSenderEnvelope({
  required List<int> recipientX25519PublicBytes,
  required Map<String, dynamic> innerPayload,
  String context = 'aegis-sealed-sender-v1',
}) async {
  final ephemeral = await _x25519.newKeyPair();
  final ephPub = (await ephemeral.extractPublicKey()).bytes;
  final recipientPub = SimplePublicKey(
    recipientX25519PublicBytes,
    type: KeyPairType.x25519,
  );
  final shared = await _x25519.sharedSecretKey(
    keyPair: ephemeral,
    remotePublicKey: recipientPub,
  );
  final aad = utf8.encode('$context/${base64Encode(ephPub)}');
  final symKey = await _hkdf.deriveKey(secretKey: shared, info: aad);
  final padded = padToBucket(Uint8List.fromList(utf8.encode(jsonEncode(innerPayload))));
  try {
    final box = await _aesGcm.encrypt(padded, secretKey: symKey, aad: aad);
    return {
      'v': '1',
      'epk': base64Encode(ephPub),
      'ct': base64Encode(box.concatenation()),
    };
  } finally {
    zeroize(padded);
  }
}

/// Opens a sealed-sender envelope using the recipient's X25519 key pair.
Future<Map<String, dynamic>> openSealedSenderEnvelope({
  required SimpleKeyPair recipientKeyPair,
  required Map<String, dynamic> envelope,
  String context = 'aegis-sealed-sender-v1',
}) async {
  if (envelope['v'] != '1' ||
      envelope['epk'] is! String ||
      envelope['ct'] is! String) {
    throw const FormatException('Invalid sealed-sender envelope');
  }
  final ephPubBytes = base64Decode(envelope['epk'] as String);
  final shared = await _x25519.sharedSecretKey(
    keyPair: recipientKeyPair,
    remotePublicKey: SimplePublicKey(ephPubBytes, type: KeyPairType.x25519),
  );
  final aad = utf8.encode('$context/${envelope['epk']}');
  final symKey = await _hkdf.deriveKey(secretKey: shared, info: aad);
  final box = SecretBox.fromConcatenation(
    base64Decode(envelope['ct'] as String),
    nonceLength: 12,
    macLength: 16,
  );
  final padded = Uint8List.fromList(
    await _aesGcm.decrypt(box, secretKey: symKey, aad: aad),
  );
  try {
    final raw = unpadFromBucket(padded);
    return jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
  } finally {
    zeroize(padded);
  }
}

/// Filters out messages whose disappearing TTL has elapsed relative to [nowMs].
List<Map<String, dynamic>> purgeExpiredMessages(
  List<Map<String, dynamic>> messages, {
  required int defaultTtlSeconds,
  required int nowMs,
}) {
  return messages.where((m) {
    final ttl = (m['ttl'] is int ? m['ttl'] as int : defaultTtlSeconds);
    if (ttl <= 0) return true;
    final sentAt = m['sentAt'];
    if (sentAt is! int) return true;
    return nowMs - sentAt < ttl * 1000;
  }).toList();
}
