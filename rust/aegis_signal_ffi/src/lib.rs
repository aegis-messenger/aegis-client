// Aegis Signal FFI Bridge (PoC)
// SPDX-License-Identifier: AGPL-3.0-only

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::time::SystemTime;

use futures::executor::block_on;
use libsignal_protocol::{
    CiphertextMessage, CiphertextMessageType, DeviceId, GenericSignedPreKey, IdentityKeyPair,
    IdentityKeyStore, InMemSignalProtocolStore, KeyPair, KyberPreKeyRecord, KyberPreKeyStore,
    PreKeyBundle, PreKeyRecord, PreKeySignalMessage, PreKeyStore, ProtocolAddress, SignalMessage,
    SignalProtocolError, SignedPreKeyRecord, SignedPreKeyStore, Timestamp, kem, message_decrypt,
    message_encrypt, process_prekey_bundle,
};
use rand::rngs::OsRng;
use rand::{Rng, TryRngCore as _};
use serde::Serialize;

#[derive(Serialize)]
struct RoundtripReport {
    ok: bool,
    protocol: String,
    alice_to_bob_type: String,
    alice_to_bob_ciphertext_bytes: usize,
    bob_decrypted: String,
    bob_to_alice_type: String,
    bob_to_alice_ciphertext_bytes: usize,
    alice_decrypted_reply: String,
    replay_rejected: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<String>,
}

async fn make_bundle(
    store: &mut InMemSignalProtocolStore,
    device_id: DeviceId,
) -> Result<PreKeyBundle, SignalProtocolError> {
    let mut csprng = OsRng.unwrap_err();
    let pre_key_pair = KeyPair::generate(&mut csprng);
    let signed_pre_key_pair = KeyPair::generate(&mut csprng);
    let kyber_pre_key_pair = kem::KeyPair::generate(kem::KeyType::Kyber1024, &mut csprng);

    let identity = store.get_identity_key_pair().await?;
    let signed_sig = identity
        .private_key()
        .calculate_signature(&signed_pre_key_pair.public_key.serialize(), &mut csprng)?;
    let kyber_sig = identity
        .private_key()
        .calculate_signature(&kyber_pre_key_pair.public_key.serialize(), &mut csprng)?;

    let pre_key_id: u32 = csprng.random();
    let signed_pre_key_id: u32 = csprng.random();
    let kyber_pre_key_id: u32 = csprng.random();

    let bundle = PreKeyBundle::new(
        store.get_local_registration_id().await?,
        device_id,
        Some((pre_key_id.into(), pre_key_pair.public_key)),
        signed_pre_key_id.into(),
        signed_pre_key_pair.public_key,
        signed_sig.to_vec(),
        kyber_pre_key_id.into(),
        kyber_pre_key_pair.public_key.clone(),
        kyber_sig.to_vec(),
        *identity.identity_key(),
    )?;

    store
        .save_pre_key(pre_key_id.into(), &PreKeyRecord::new(pre_key_id.into(), &pre_key_pair))
        .await?;
    store
        .save_signed_pre_key(
            signed_pre_key_id.into(),
            &SignedPreKeyRecord::new(
                signed_pre_key_id.into(),
                Timestamp::from_epoch_millis(1_700_000_000_000),
                &signed_pre_key_pair,
                &signed_sig,
            ),
        )
        .await?;
    store
        .save_kyber_pre_key(
            kyber_pre_key_id.into(),
            &KyberPreKeyRecord::new(
                kyber_pre_key_id.into(),
                Timestamp::from_epoch_millis(1_700_000_000_000),
                &kyber_pre_key_pair,
                &kyber_sig,
            ),
        )
        .await?;

    Ok(bundle)
}

async fn run_roundtrip(plaintext: &str) -> Result<RoundtripReport, SignalProtocolError> {
    let mut csprng = OsRng.unwrap_err();
    let device_id = DeviceId::new(1).unwrap();

    let alice_addr = ProtocolAddress::new("aegis:alice".to_owned(), device_id);
    let bob_addr = ProtocolAddress::new("aegis:bob".to_owned(), device_id);

    let mut alice_store = InMemSignalProtocolStore::new(
        IdentityKeyPair::generate(&mut csprng),
        csprng.random::<u8>() as u32 + 1,
    )?;
    let mut bob_store = InMemSignalProtocolStore::new(
        IdentityKeyPair::generate(&mut csprng),
        csprng.random::<u8>() as u32 + 1,
    )?;

    let bob_bundle = make_bundle(&mut bob_store, device_id).await?;

    // 1. X3DH / PQXDH session initiation (Alice processes Bob's PreKeyBundle)
    process_prekey_bundle(
        &bob_addr,
        &alice_addr,
        &mut alice_store.session_store,
        &mut alice_store.identity_store,
        &bob_bundle,
        SystemTime::now(),
        &mut csprng,
    )
    .await?;

    // 2. Alice -> Bob (PreKeySignalMessage)
    let msg1 = message_encrypt(
        plaintext.as_bytes(),
        &bob_addr,
        &alice_addr,
        &mut alice_store.session_store,
        &mut alice_store.identity_store,
        SystemTime::now(),
        &mut csprng,
    )
    .await?;
    let msg1_type = format!("{:?}", msg1.message_type());
    let msg1_bytes = msg1.serialize().to_vec();
    let msg1_parsed = CiphertextMessage::PreKeySignalMessage(
        PreKeySignalMessage::try_from(msg1_bytes.as_slice())?,
    );

    let bob_plain = message_decrypt(
        &msg1_parsed,
        &alice_addr,
        &bob_addr,
        &mut bob_store.session_store,
        &mut bob_store.identity_store,
        &mut bob_store.pre_key_store,
        &bob_store.signed_pre_key_store,
        &mut bob_store.kyber_pre_key_store,
        &mut csprng,
    )
    .await?;

    // 3. Bob -> Alice reply (triggers Double Ratchet DH step)
    let reply_text = format!("ack:{plaintext}");
    let msg2 = message_encrypt(
        reply_text.as_bytes(),
        &alice_addr,
        &bob_addr,
        &mut bob_store.session_store,
        &mut bob_store.identity_store,
        SystemTime::now(),
        &mut csprng,
    )
    .await?;
    let msg2_type = format!("{:?}", msg2.message_type());
    let msg2_bytes = msg2.serialize().to_vec();
    let msg2_parsed = match msg2.message_type() {
        CiphertextMessageType::Whisper => {
            CiphertextMessage::SignalMessage(SignalMessage::try_from(msg2_bytes.as_slice())?)
        }
        _ => CiphertextMessage::PreKeySignalMessage(
            PreKeySignalMessage::try_from(msg2_bytes.as_slice())?,
        ),
    };

    let alice_plain = message_decrypt(
        &msg2_parsed,
        &bob_addr,
        &alice_addr,
        &mut alice_store.session_store,
        &mut alice_store.identity_store,
        &mut alice_store.pre_key_store,
        &alice_store.signed_pre_key_store,
        &mut alice_store.kyber_pre_key_store,
        &mut csprng,
    )
    .await?;

    // 4. Forward Secrecy / Replay check: re-decrypting msg1 must fail
    let replay_result = message_decrypt(
        &msg1_parsed,
        &alice_addr,
        &bob_addr,
        &mut bob_store.session_store,
        &mut bob_store.identity_store,
        &mut bob_store.pre_key_store,
        &bob_store.signed_pre_key_store,
        &mut bob_store.kyber_pre_key_store,
        &mut csprng,
    )
    .await;

    Ok(RoundtripReport {
        ok: true,
        protocol: "libsignal-protocol v0.99.4 (PQXDH + Double Ratchet)".to_owned(),
        alice_to_bob_type: msg1_type,
        alice_to_bob_ciphertext_bytes: msg1_bytes.len(),
        bob_decrypted: String::from_utf8_lossy(&bob_plain).into_owned(),
        bob_to_alice_type: msg2_type,
        bob_to_alice_ciphertext_bytes: msg2_bytes.len(),
        alice_decrypted_reply: String::from_utf8_lossy(&alice_plain).into_owned(),
        replay_rejected: replay_result.is_err(),
        error: None,
    })
}

fn into_c_string(s: String) -> *mut c_char {
    CString::new(s)
        .unwrap_or_else(|_| CString::new("{\"ok\":false,\"error\":\"interior nul\"}").unwrap())
        .into_raw()
}

#[unsafe(no_mangle)]
pub extern "C" fn aegis_signal_version() -> *mut c_char {
    into_c_string("aegis_signal_ffi/0.1.0 (libsignal-protocol 0.99.4)".to_owned())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_poc_roundtrip(plaintext_ptr: *const c_char) -> *mut c_char {
    let plaintext = if plaintext_ptr.is_null() {
        "hello-aegis"
    } else {
        match unsafe { CStr::from_ptr(plaintext_ptr) }.to_str() {
            Ok(s) => s,
            Err(_) => {
                return into_c_string(
                    r#"{"ok":false,"error":"invalid UTF-8 input"}"#.to_owned(),
                );
            }
        }
    };

    let report = match block_on(run_roundtrip(plaintext)) {
        Ok(r) => r,
        Err(err) => RoundtripReport {
            ok: false,
            protocol: "libsignal-protocol v0.99.4".to_owned(),
            alice_to_bob_type: String::new(),
            alice_to_bob_ciphertext_bytes: 0,
            bob_decrypted: String::new(),
            bob_to_alice_type: String::new(),
            bob_to_alice_ciphertext_bytes: 0,
            alice_decrypted_reply: String::new(),
            replay_rejected: false,
            error: Some(err.to_string()),
        },
    };

    into_c_string(serde_json::to_string(&report).unwrap_or_else(|_| "{}".to_owned()))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            let _ = CString::from_raw(ptr);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_pqxdh_double_ratchet_roundtrip() {
        let report = block_on(run_roundtrip("Привет, Aegis!")).expect("roundtrip must succeed");
        assert!(report.ok);
        assert_eq!(report.bob_decrypted, "Привет, Aegis!");
        assert_eq!(report.alice_decrypted_reply, "ack:Привет, Aegis!");
        assert!(report.replay_rejected, "replaying consumed PreKey message must fail");
    }
}
