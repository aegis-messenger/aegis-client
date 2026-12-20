// Aegis Signal FFI Bridge 1.0.0 (Stateful PQXDH/X3DH + Double Ratchet + Safety Numbers)
// SPDX-License-Identifier: AGPL-3.0-only

use std::collections::HashMap;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::{SystemTime, UNIX_EPOCH};

use base64::Engine as _;
use base64::engine::general_purpose::STANDARD as B64;
use futures::executor::block_on;
use libsignal_protocol::{
    CiphertextMessage, CiphertextMessageType, DeviceId, Fingerprint, GenericSignedPreKey,
    IdentityKey, IdentityKeyPair, IdentityKeyStore, InMemSignalProtocolStore, KeyPair,
    KyberPreKeyRecord, KyberPreKeyStore, PreKeyBundle, PreKeyRecord, PreKeySignalMessage,
    PreKeyStore, ProtocolAddress, PublicKey, SignalMessage, SignalProtocolError,
    SignedPreKeyRecord, SignedPreKeyStore, Timestamp, kem, message_decrypt, message_encrypt,
    process_prekey_bundle,
};
use rand::rngs::OsRng;
use rand::{Rng, TryRngCore as _};
use serde::{Deserialize, Serialize};

struct ClientState {
    local_address: ProtocolAddress,
    store: InMemSignalProtocolStore,
}

static NEXT_HANDLE: AtomicU64 = AtomicU64::new(1);
static CLIENTS: OnceLock<Mutex<HashMap<u64, ClientState>>> = OnceLock::new();

fn registry() -> &'static Mutex<HashMap<u64, ClientState>> {
    CLIENTS.get_or_init(|| Mutex::new(HashMap::new()))
}

#[derive(Serialize, Deserialize)]
struct WirePreKeyBundle {
    registration_id: u32,
    device_id: u32,
    identity_key_b64: String,
    pre_key_id: Option<u32>,
    pre_key_b64: Option<String>,
    signed_pre_key_id: u32,
    signed_pre_key_b64: String,
    signed_pre_key_sig_b64: String,
    kyber_pre_key_id: u32,
    kyber_pre_key_b64: String,
    kyber_pre_key_sig_b64: String,
}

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

fn read_str<'a>(ptr: *const c_char) -> Result<&'a str, String> {
    if ptr.is_null() {
        return Err("null string pointer".to_owned());
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_str()
        .map_err(|_| "invalid UTF-8 string".to_owned())
}

fn into_c_string(s: String) -> *mut c_char {
    CString::new(s)
        .unwrap_or_else(|_| CString::new("{\"ok\":false,\"error\":\"interior nul\"}").unwrap())
        .into_raw()
}

fn ok_json<T: Serialize>(value: &T) -> *mut c_char {
    into_c_string(serde_json::to_string(value).unwrap_or_else(|_| "{\"ok\":false}".to_owned()))
}

fn err_json(msg: impl ToString) -> *mut c_char {
    into_c_string(
        serde_json::json!({ "ok": false, "error": msg.to_string() }).to_string(),
    )
}

async fn make_bundle(
    store: &mut InMemSignalProtocolStore,
    device_id: DeviceId,
) -> Result<(PreKeyBundle, WirePreKeyBundle), SignalProtocolError> {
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
    let reg_id = store.get_local_registration_id().await?;
    let now_ms = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as u64;

    let bundle = PreKeyBundle::new(
        reg_id,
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
                Timestamp::from_epoch_millis(now_ms),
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
                Timestamp::from_epoch_millis(now_ms),
                &kyber_pre_key_pair,
                &kyber_sig,
            ),
        )
        .await?;

    let wire = WirePreKeyBundle {
        registration_id: reg_id,
        device_id: u32::from(device_id),
        identity_key_b64: B64.encode(identity.identity_key().serialize()),
        pre_key_id: Some(pre_key_id),
        pre_key_b64: Some(B64.encode(pre_key_pair.public_key.serialize())),
        signed_pre_key_id,
        signed_pre_key_b64: B64.encode(signed_pre_key_pair.public_key.serialize()),
        signed_pre_key_sig_b64: B64.encode(&signed_sig),
        kyber_pre_key_id,
        kyber_pre_key_b64: B64.encode(kyber_pre_key_pair.public_key.serialize()),
        kyber_pre_key_sig_b64: B64.encode(&kyber_sig),
    };

    Ok((bundle, wire))
}

fn wire_to_bundle(wire: &WirePreKeyBundle) -> Result<PreKeyBundle, String> {
    let device_id = DeviceId::new(wire.device_id.clamp(1, 127) as u8)
        .map_err(|e| format!("invalid device_id: {e}"))?;
    let id_bytes = B64.decode(&wire.identity_key_b64).map_err(|e| e.to_string())?;
    let identity_key = IdentityKey::decode(&id_bytes).map_err(|e| e.to_string())?;

    let pre_key = match (wire.pre_key_id, &wire.pre_key_b64) {
        (Some(id), Some(b64)) => {
            let bytes = B64.decode(b64).map_err(|e| e.to_string())?;
            let pub_key = PublicKey::deserialize(&bytes).map_err(|e| e.to_string())?;
            Some((id.into(), pub_key))
        }
        _ => None,
    };

    let spk_bytes = B64.decode(&wire.signed_pre_key_b64).map_err(|e| e.to_string())?;
    let spk_pub = PublicKey::deserialize(&spk_bytes).map_err(|e| e.to_string())?;
    let spk_sig = B64.decode(&wire.signed_pre_key_sig_b64).map_err(|e| e.to_string())?;

    let kpk_bytes = B64.decode(&wire.kyber_pre_key_b64).map_err(|e| e.to_string())?;
    let kpk_pub = kem::PublicKey::deserialize(&kpk_bytes).map_err(|e| e.to_string())?;
    let kpk_sig = B64.decode(&wire.kyber_pre_key_sig_b64).map_err(|e| e.to_string())?;

    PreKeyBundle::new(
        wire.registration_id,
        device_id,
        pre_key,
        wire.signed_pre_key_id.into(),
        spk_pub,
        spk_sig,
        wire.kyber_pre_key_id.into(),
        kpk_pub,
        kpk_sig,
        identity_key,
    )
    .map_err(|e| e.to_string())
}

#[unsafe(no_mangle)]
pub extern "C" fn aegis_signal_version() -> *mut c_char {
    into_c_string("aegis_signal_ffi/1.0.0 (libsignal-protocol 0.99.4)".to_owned())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_store_new(address_ptr: *const c_char, device_id: u32) -> u64 {
    let Ok(addr) = read_str(address_ptr) else {
        return 0;
    };
    let Ok(dev) = DeviceId::new(device_id.clamp(1, 127) as u8) else {
        return 0;
    };
    let mut csprng = OsRng.unwrap_err();
    let reg_id = (csprng.random::<u16>() & 0x3fff).max(1) as u32;
    let Ok(store) = InMemSignalProtocolStore::new(IdentityKeyPair::generate(&mut csprng), reg_id)
    else {
        return 0;
    };
    let handle = NEXT_HANDLE.fetch_add(1, Ordering::Relaxed);
    let mut map = registry().lock().unwrap();
    map.insert(
        handle,
        ClientState {
            local_address: ProtocolAddress::new(addr.to_owned(), dev),
            store,
        },
    );
    handle
}

#[unsafe(no_mangle)]
pub extern "C" fn aegis_signal_store_free(handle: u64) {
    if handle != 0 {
        let mut map = registry().lock().unwrap();
        map.remove(&handle);
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn aegis_signal_generate_bundle(handle: u64) -> *mut c_char {
    let mut map = registry().lock().unwrap();
    let Some(client) = map.get_mut(&handle) else {
        return err_json("invalid store handle");
    };
    let dev = client.local_address.device_id();
    match block_on(make_bundle(&mut client.store, dev)) {
        Ok((_, wire)) => ok_json(&serde_json::json!({ "ok": true, "bundle": wire })),
        Err(e) => err_json(e),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_process_bundle(
    handle: u64,
    remote_addr_ptr: *const c_char,
    remote_device_id: u32,
    bundle_json_ptr: *const c_char,
) -> *mut c_char {
    let (Ok(remote_name), Ok(bundle_str)) = (read_str(remote_addr_ptr), read_str(bundle_json_ptr))
    else {
        return err_json("invalid string argument");
    };
    let Ok(dev) = DeviceId::new(remote_device_id.clamp(1, 127) as u8) else {
        return err_json("invalid remote device_id");
    };
    let wire: WirePreKeyBundle = match serde_json::from_str(bundle_str) {
        Ok(w) => w,
        Err(e) => return err_json(format!("invalid bundle JSON: {e}")),
    };
    let bundle = match wire_to_bundle(&wire) {
        Ok(b) => b,
        Err(e) => return err_json(e),
    };
    let remote = ProtocolAddress::new(remote_name.to_owned(), dev);
    let mut map = registry().lock().unwrap();
    let Some(client) = map.get_mut(&handle) else {
        return err_json("invalid store handle");
    };
    let mut csprng = OsRng.unwrap_err();
    match block_on(process_prekey_bundle(
        &remote,
        &client.local_address,
        &mut client.store.session_store,
        &mut client.store.identity_store,
        &bundle,
        SystemTime::now(),
        &mut csprng,
    )) {
        Ok(()) => ok_json(&serde_json::json!({ "ok": true })),
        Err(e) => err_json(e),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_encrypt(
    handle: u64,
    remote_addr_ptr: *const c_char,
    remote_device_id: u32,
    plaintext_ptr: *const c_char,
) -> *mut c_char {
    let (Ok(remote_name), Ok(plaintext)) = (read_str(remote_addr_ptr), read_str(plaintext_ptr))
    else {
        return err_json("invalid string argument");
    };
    let Ok(dev) = DeviceId::new(remote_device_id.clamp(1, 127) as u8) else {
        return err_json("invalid remote device_id");
    };
    let remote = ProtocolAddress::new(remote_name.to_owned(), dev);
    let mut map = registry().lock().unwrap();
    let Some(client) = map.get_mut(&handle) else {
        return err_json("invalid store handle");
    };
    let mut csprng = OsRng.unwrap_err();
    match block_on(message_encrypt(
        plaintext.as_bytes(),
        &remote,
        &client.local_address,
        &mut client.store.session_store,
        &mut client.store.identity_store,
        SystemTime::now(),
        &mut csprng,
    )) {
        Ok(msg) => {
            let kind = match msg.message_type() {
                CiphertextMessageType::PreKey => "prekey",
                CiphertextMessageType::Whisper => "whisper",
                other => return err_json(format!("unsupported ciphertext type: {other:?}")),
            };
            ok_json(&serde_json::json!({
                "ok": true,
                "type": kind,
                "ciphertext_b64": B64.encode(msg.serialize()),
            }))
        }
        Err(e) => err_json(e),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_decrypt(
    handle: u64,
    remote_addr_ptr: *const c_char,
    remote_device_id: u32,
    msg_type_ptr: *const c_char,
    ciphertext_b64_ptr: *const c_char,
) -> *mut c_char {
    let (Ok(remote_name), Ok(msg_type), Ok(ct_b64)) = (
        read_str(remote_addr_ptr),
        read_str(msg_type_ptr),
        read_str(ciphertext_b64_ptr),
    ) else {
        return err_json("invalid string argument");
    };
    let Ok(dev) = DeviceId::new(remote_device_id.clamp(1, 127) as u8) else {
        return err_json("invalid remote device_id");
    };
    let ct_bytes = match B64.decode(ct_b64) {
        Ok(b) => b,
        Err(e) => return err_json(format!("invalid base64: {e}")),
    };
    let parsed = match msg_type {
        "prekey" => match PreKeySignalMessage::try_from(ct_bytes.as_slice()) {
            Ok(m) => CiphertextMessage::PreKeySignalMessage(m),
            Err(e) => return err_json(e),
        },
        "whisper" => match SignalMessage::try_from(ct_bytes.as_slice()) {
            Ok(m) => CiphertextMessage::SignalMessage(m),
            Err(e) => return err_json(e),
        },
        _ => return err_json("unknown message type"),
    };
    let remote = ProtocolAddress::new(remote_name.to_owned(), dev);
    let mut map = registry().lock().unwrap();
    let Some(client) = map.get_mut(&handle) else {
        return err_json("invalid store handle");
    };
    let mut csprng = OsRng.unwrap_err();
    match block_on(message_decrypt(
        &parsed,
        &remote,
        &client.local_address,
        &mut client.store.session_store,
        &mut client.store.identity_store,
        &mut client.store.pre_key_store,
        &client.store.signed_pre_key_store,
        &mut client.store.kyber_pre_key_store,
        &mut csprng,
    )) {
        Ok(plain) => ok_json(&serde_json::json!({
            "ok": true,
            "plaintext": String::from_utf8_lossy(&plain),
        })),
        Err(e) => err_json(e),
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_safety_number(
    handle: u64,
    remote_addr_ptr: *const c_char,
    remote_identity_b64_ptr: *const c_char,
) -> *mut c_char {
    let (Ok(remote_name), Ok(remote_id_b64)) = (
        read_str(remote_addr_ptr),
        read_str(remote_identity_b64_ptr),
    ) else {
        return err_json("invalid string argument");
    };
    let remote_bytes = match B64.decode(remote_id_b64) {
        Ok(b) => b,
        Err(e) => return err_json(format!("invalid base64: {e}")),
    };
    let remote_key = match IdentityKey::decode(&remote_bytes) {
        Ok(k) => k,
        Err(e) => return err_json(e),
    };
    let map = registry().lock().unwrap();
    let Some(client) = map.get(&handle) else {
        return err_json("invalid store handle");
    };
    let local_pair = match block_on(client.store.get_identity_key_pair()) {
        Ok(p) => p,
        Err(e) => return err_json(e),
    };
    match Fingerprint::new(
        1,
        5200,
        client.local_address.name().as_bytes(),
        local_pair.identity_key(),
        remote_name.as_bytes(),
        &remote_key,
    ) {
        Ok(fp) => match fp.display_string() {
            Ok(digits) => ok_json(&serde_json::json!({ "ok": true, "safety_number": digits })),
            Err(e) => err_json(e),
        },
        Err(e) => err_json(e),
    }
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

    let (bob_bundle, _) = make_bundle(&mut bob_store, device_id).await?;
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

#[unsafe(no_mangle)]
pub unsafe extern "C" fn aegis_signal_poc_roundtrip(plaintext_ptr: *const c_char) -> *mut c_char {
    let plaintext = read_str(plaintext_ptr).unwrap_or("hello-aegis");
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
    ok_json(&report)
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

    fn take_json(ptr: *mut c_char) -> serde_json::Value {
        let s = unsafe { CStr::from_ptr(ptr) }.to_str().unwrap().to_owned();
        unsafe { aegis_signal_free_string(ptr) };
        serde_json::from_str(&s).unwrap()
    }

    #[test]
    fn test_stateful_sessions_forward_secrecy_and_safety_numbers() {
        let alice_c = CString::new("aegis:alice").unwrap();
        let bob_c = CString::new("aegis:bob").unwrap();
        let alice = unsafe { aegis_signal_store_new(alice_c.as_ptr(), 1) };
        let bob = unsafe { aegis_signal_store_new(bob_c.as_ptr(), 1) };
        assert!(alice > 0 && bob > 0);

        let alice_bundle_res = take_json(aegis_signal_generate_bundle(alice));
        let bob_bundle_res = take_json(aegis_signal_generate_bundle(bob));
        assert_eq!(alice_bundle_res["ok"], true);
        assert_eq!(bob_bundle_res["ok"], true);

        let bob_bundle_str = CString::new(bob_bundle_res["bundle"].to_string()).unwrap();
        let init = take_json(unsafe {
            aegis_signal_process_bundle(alice, bob_c.as_ptr(), 1, bob_bundle_str.as_ptr())
        });
        assert_eq!(init["ok"], true);

        let p1 = CString::new("Secret #1 from Alice").unwrap();
        let enc1 = take_json(unsafe { aegis_signal_encrypt(alice, bob_c.as_ptr(), 1, p1.as_ptr()) });
        assert_eq!(enc1["ok"], true);
        assert_eq!(enc1["type"], "prekey");

        let t1 = CString::new(enc1["type"].as_str().unwrap()).unwrap();
        let c1 = CString::new(enc1["ciphertext_b64"].as_str().unwrap()).unwrap();
        let dec1 = take_json(unsafe {
            aegis_signal_decrypt(bob, alice_c.as_ptr(), 1, t1.as_ptr(), c1.as_ptr())
        });
        assert_eq!(dec1["plaintext"], "Secret #1 from Alice");

        // Bob replies -> triggers DH ratchet step (whisper message)
        let p2 = CString::new("Reply #2 from Bob").unwrap();
        let enc2 = take_json(unsafe { aegis_signal_encrypt(bob, alice_c.as_ptr(), 1, p2.as_ptr()) });
        assert_eq!(enc2["type"], "whisper");
        let t2 = CString::new("whisper").unwrap();
        let c2 = CString::new(enc2["ciphertext_b64"].as_str().unwrap()).unwrap();
        let dec2 = take_json(unsafe {
            aegis_signal_decrypt(alice, bob_c.as_ptr(), 1, t2.as_ptr(), c2.as_ptr())
        });
        assert_eq!(dec2["plaintext"], "Reply #2 from Bob");

        // Forward Secrecy: replaying message #1 must fail
        let replay = take_json(unsafe {
            aegis_signal_decrypt(bob, alice_c.as_ptr(), 1, t1.as_ptr(), c1.as_ptr())
        });
        assert_eq!(replay["ok"], false);

        // Symmetric 60-digit Safety Numbers
        let bob_id = CString::new(bob_bundle_res["bundle"]["identity_key_b64"].as_str().unwrap()).unwrap();
        let alice_id = CString::new(alice_bundle_res["bundle"]["identity_key_b64"].as_str().unwrap()).unwrap();
        let fp_alice = take_json(unsafe { aegis_signal_safety_number(alice, bob_c.as_ptr(), bob_id.as_ptr()) });
        let fp_bob = take_json(unsafe { aegis_signal_safety_number(bob, alice_c.as_ptr(), alice_id.as_ptr()) });
        assert_eq!(fp_alice["ok"], true);
        assert_eq!(fp_alice["safety_number"], fp_bob["safety_number"]);
        assert_eq!(fp_alice["safety_number"].as_str().unwrap().len(), 60);

        aegis_signal_store_free(alice);
        aegis_signal_store_free(bob);
    }
}
