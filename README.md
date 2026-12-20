# Aegis Client 1.0.0

Cross-platform Flutter client for the [Aegis Messenger](https://aegis-messenger.github.io/aegis/) hybrid decentralized network (Android, Linux, Windows, macOS, iOS).

## Highlights (v1.0.0)
- **1:1 Cryptography (libsignal Rust FFI):** PQXDH/X3DH + Double Ratchet via [rust/aegis_signal_ffi](rust/aegis_signal_ffi) (`libsignal-protocol v0.99.4`) and [app/lib/signal_ffi.dart](app/lib/signal_ffi.dart).
- **Group Cryptography:** OpenMLS (`MLS_128_DHKEMX25519_AES128GCM_SHA256_Ed25519`).
- **24-Word Recovery & Decentralized Archive:** BIP-39 phrase recovery, Tor/SOCKS5 & WebSocket `/ws` transport, WebRTC calls, stickers, QR contacts.
- **Customizable Material You UI:** Light / Dark / AMOLED Pure Black modes, 7 accents, 4 icon packs (`AegisIconPack`), density presets, and `.aegistheme` JSON import/export ([app/lib/appearance.dart](app/lib/appearance.dart)).
- **Plugin System & SDK:** Capability-based Dart Plugin SDK ([packages/aegis_plugin_sdk](packages/aegis_plugin_sdk)) and client host ([app/lib/plugins.dart](app/lib/plugins.dart)) with zero access to cryptographic keys.

## Ecosystem
- **Landing & Docs:** https://github.com/aegis-messenger/aegis
- **Archive Node:** https://github.com/aegis-messenger/aegis-node
- **Public Node Directory:** https://github.com/aegis-messenger/aegis-nodes
- **Bots & Plugins:** https://github.com/aegis-messenger/aegis-bots
- **License:** GNU AGPLv3 ([LICENSE](LICENSE))

> **Security notice:** Aegis 1.0.0 is an open-source decentralized prototype pending an independent third-party security audit.

## Build & Verify

```bash
# 1. Build & test Rust libsignal FFI bridge
cd rust/aegis_signal_ffi
cargo test && cargo build --release

# 2. Analyze & test Flutter client
cd ../../app
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
```
