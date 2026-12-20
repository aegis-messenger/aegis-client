# Aegis 1.0.0 STRIDE Threat Model

| Threat Actor | Attack Vector | Implemented Mitigation | Residual Risk / Audit Scope |
|---|---|---|---|
| **Malicious Archive Node** | Forge or MITM X3DH/PQXDH PreKeyBundles | Every PreKeyBundle is signed by the account's Ed25519 identity key and verified client-side before session setup; 60-digit Safety Numbers detect MITM. | First-contact TOFU until users verify Safety Numbers out-of-band. |
| **Malicious Archive Node** | Correlate sender/receiver & message lengths | Sealed-sender ephemeral X25519 envelopes hide sender identity; fixed-bucket padding (`256B–64KiB`) hides exact message length; zero request logging. | Timing correlation still exists without cover traffic or mixnets. |
| **Network Observer / ISP** | Traffic analysis & censorship | Native Tor/SOCKS5/obfs4 bridge support + WebSocket `/ws` over TLS + multi-node failover via `official-nodes`. | Direct non-Tor connections expose node IP to ISP. |
| **Compromised Device / Theft** | Extract historical 1:1 messages | `FS-Only` mode prevents duplicating 1:1 Double Ratchet messages into the 24-word archive; Disappearing Messages TTL purges local history; `zeroize()` scrubs key buffers. | OS-level root/malware can capture screen/RAM while unlocked. |
| **Sybil / Spam Attacker** | Flood free v2 blocks or farm accounts | Per-IP rate limiter (`429`), disk & bandwidth budgets, `--max-reorg` guard, and privacy-preserving Email/Phone OTP attestation (`auth.sqlite`). | Distributed botnets across many IPs require additional PoW tuning. |
| **Malicious Plugin** | Exfiltrate keys or 24 recovery words | Capability-based Dart Plugin SDK (`packages/aegis_plugin_sdk`) never passes `Account`, `deviceSecret`, or DB handles to plugins. | Dynamic third-party mobile plugins require WASM sandboxing in v1.1. |
