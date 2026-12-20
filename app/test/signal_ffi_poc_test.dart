import 'dart:io';

import 'package:aegis/signal_ffi.dart';
import 'package:flutter_test/flutter_test.dart';

String? _locateNativeLibrary() {
  final libName = SignalFfiBridge.defaultLibraryName();
  final candidates = [
    '../rust/aegis_signal_ffi/target/release/$libName',
    '../rust/aegis_signal_ffi/target/debug/$libName',
    'rust/aegis_signal_ffi/target/release/$libName',
    'rust/aegis_signal_ffi/target/debug/$libName',
  ];
  for (final path in candidates) {
    if (File(path).existsSync()) {
      return File(path).absolute.path;
    }
  }
  return null;
}

void main() {
  final libPath = _locateNativeLibrary();

  test(
    'Rust libsignal FFI PoC completes PQXDH + Double Ratchet roundtrip',
    () {
      final bridge = SignalFfiBridge.open(libPath!);
      expect(bridge.version(), contains('aegis_signal_ffi/1.0.0'));

      final report = bridge.pocRoundtrip('Hello Aegis Double Ratchet!');
      expect(report['ok'], isTrue, reason: 'FFI error: ${report['error']}');
      expect(report['bob_decrypted'], equals('Hello Aegis Double Ratchet!'));
      expect(
        report['alice_decrypted_reply'],
        equals('ack:Hello Aegis Double Ratchet!'),
      );
      expect(report['replay_rejected'], isTrue);
      expect(report['alice_to_bob_ciphertext_bytes'], greaterThan(0));
      expect(report['bob_to_alice_ciphertext_bytes'], greaterThan(0));
    },
    skip: libPath == null
        ? 'Native library not built yet; run `cargo build --release` in rust/aegis_signal_ffi'
        : false,
  );

  test(
    'Stateful SignalSessionStore handles X3DH, Double Ratchet, Forward Secrecy, and Safety Numbers',
    () {
      final bridge = SignalFfiBridge.open(libPath!);
      final alice = bridge.createStore('aegis:alice');
      final bob = bridge.createStore('aegis:bob');
      addTearDown(() {
        alice.dispose();
        bob.dispose();
      });

      final aliceBundle = alice.generatePreKeyBundle();
      final bobBundle = bob.generatePreKeyBundle();

      alice.processPreKeyBundle('aegis:bob', bobBundle);
      final enc1 = alice.encrypt('aegis:bob', 'First PQXDH message');
      expect(enc1['type'], equals('prekey'));
      expect(
        bob.decrypt(
          'aegis:alice',
          enc1['type'] as String,
          enc1['ciphertext_b64'] as String,
        ),
        equals('First PQXDH message'),
      );

      final enc2 = bob.encrypt('aegis:alice', 'DH-ratcheted reply');
      expect(enc2['type'], equals('whisper'));
      expect(
        alice.decrypt(
          'aegis:bob',
          enc2['type'] as String,
          enc2['ciphertext_b64'] as String,
        ),
        equals('DH-ratcheted reply'),
      );

      // Forward Secrecy: replaying message #1 must throw
      expect(
        () => bob.decrypt(
          'aegis:alice',
          enc1['type'] as String,
          enc1['ciphertext_b64'] as String,
        ),
        throwsStateError,
      );

      // Symmetric 60-digit Safety Numbers
      final fpA = alice.safetyNumber(
        'aegis:bob',
        bobBundle['identity_key_b64'] as String,
      );
      final fpB = bob.safetyNumber(
        'aegis:alice',
        aliceBundle['identity_key_b64'] as String,
      );
      expect(fpA, equals(fpB));
      expect(fpA.length, equals(60));
    },
    skip: libPath == null
        ? 'Native library not built yet; run `cargo build --release` in rust/aegis_signal_ffi'
        : false,
  );
}
