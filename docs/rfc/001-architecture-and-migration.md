# RFC-001: Aegis 1.0.0 Hybrid Architecture, Licensing, and Migration

- **Status:** Adopted (v1.0.0)
- **Author:** Lexus (Creator of Aegis)
- **Scope:** `aegis-client`, `aegis-node`, `official-nodes`, `aegis-bots`, `aegis-messenger.github.io`

## 1. Overview
Aegis 1.0.0 separates the ecosystem into focused open-source repositories under **GNU AGPLv3**:
- `aegis-client`: Flutter/Dart client + Rust `libsignal-protocol` FFI bridge + OpenMLS + Material You UI + Dart Plugin SDK.
- `aegis-node`: Python archive node with proof-of-work ledger, WebSocket `/ws` topic push, API v1, SQLite X3DH/PQXDH PreKeyStore, and rate limiting.
- `official-nodes`: Public verified node directory (`nodes.json`).
- `aegis-bots`: Bot library, protocol docs, and extension templates.
- `aegis-messenger.github.io`: Official project website.

## 2. Cryptographic Architecture
- **1:1 Direct Chats:** `libsignal-protocol v0.99.4` (PQXDH / X3DH + Double Ratchet + 60-digit symmetric Safety Numbers) via `rust/aegis_signal_ffi`.
- **Group Chats:** OpenMLS (`MLS_128_DHKEMX25519_AES128GCM_SHA256_Ed25519`).
- **24-Word Recovery:** BIP-39 256-bit entropy with HKDF-SHA256 domain separation (`payments`, `history`, `signal-identity/v1`, `mls-identity/v1`).
- **Forward Secrecy vs. Recoverable Archive:** 1:1 transport always uses Double Ratchet; duplicating messages into the 24-word encrypted archive is an explicit user-selectable mode.

## 3. Licensing & Security Notice
- Relicensed from MIT to **GNU AGPLv3** for full compatibility with `libsignal-protocol`.
- No code is copied from Signal-Android or exteraGram; no Signal or Telegram trademarks are used.
- Aegis 1.0.0 operates on testnet `aegis-lab-1` and requires an independent third-party security audit before high-risk production use.
