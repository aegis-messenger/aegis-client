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
      expect(bridge.version(), contains('aegis_signal_ffi/0.1.0'));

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
}
