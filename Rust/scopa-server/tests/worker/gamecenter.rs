//! gamecenter.test.ts: the verification path end to end without Apple: a certificate and key
//! made here, a signature made the way Game Center makes one, checked by the server's code.

use std::process::Command;
use std::sync::Arc;
use std::time::Duration;

use base64::Engine;
use base64::engine::general_purpose::STANDARD;
use scopa_server::error::ApiError;
use scopa_server::gamecenter::{Verifier, subject_public_key_info};
use serde_json::{Value, json};

use crate::common::{BUNDLE_ID, KEY_URL, fetch, sign, signer};

const NOW: f64 = 1_800_000_000_000.0;
const SALT: [u8; 8] = [1, 2, 3, 4, 5, 6, 7, 8];

fn identity(overrides: Value) -> Value {
    let mut identity = json!({
        "gamePlayerID": "A:_abc123",
        "teamPlayerID": "T:_def456",
        "bundleID": BUNDLE_ID,
        "publicKeyURL": KEY_URL,
        "signature": sign("T:_def456", BUNDLE_ID, NOW, &SALT),
        "salt": STANDARD.encode(SALT),
        "timestamp": NOW,
    });
    identity.as_object_mut().unwrap().extend(overrides.as_object().unwrap().clone());
    identity
}

fn verifier(bundle: &str) -> Verifier {
    Verifier::new(bundle.into(), 3600.0, Duration::from_secs(60), fetch())
}

async fn verify(identity: Value) -> Result<(), ApiError> {
    verifier(BUNDLE_ID).verify(Some(&identity), NOW as i64 + 60_000).await
}

fn refusal(result: Result<(), ApiError>) -> String {
    match result {
        Err(ApiError::Identity(reason)) => reason,
        other => panic!("not an identity refusal: {other:?}"),
    }
}

#[test]
fn the_public_key_pulled_out_of_the_certificate_is_the_certificates_key() {
    let spki = subject_public_key_info(&signer().certificate).unwrap();
    let dir = tempfile::tempdir().unwrap();
    let key = dir.path().join("key.p8");
    std::fs::write(&key, &signer().key_der).unwrap();
    let out = Command::new("openssl")
        .args(["pkey", "-inform", "DER", "-in", &key.to_string_lossy(), "-pubout", "-outform", "DER"])
        .output()
        .unwrap();
    assert!(out.status.success());
    assert_eq!(spki, out.stdout);
}

#[tokio::test]
async fn a_signature_over_the_team_player_id_verifies() {
    verify(identity(json!({}))).await.unwrap();
}

#[tokio::test]
async fn a_signature_over_the_game_player_id_verifies_too() {
    verify(identity(json!({ "signature": sign("A:_abc123", BUNDLE_ID, NOW, &SALT) }))).await.unwrap();
}

#[tokio::test]
async fn a_signature_for_another_player_is_refused() {
    let forged = identity(json!({ "signature": sign("T:_someone_else", BUNDLE_ID, NOW, &SALT) }));
    assert_eq!(refusal(verify(forged).await), "signature does not verify");
}

#[tokio::test]
async fn a_stale_signature_is_refused() {
    let old = NOW - 2.0 * 3600.0 * 1000.0;
    let stale = identity(json!({ "signature": sign("T:_def456", BUNDLE_ID, old, &SALT), "timestamp": old }));
    assert_eq!(refusal(verify(stale).await), "signature too old");
}

#[tokio::test]
async fn a_certificate_that_is_not_apples_is_refused_before_fetching() {
    let fetched = Arc::new(std::sync::atomic::AtomicBool::new(false));
    let seen = fetched.clone();
    let verifier = Verifier::new(
        BUNDLE_ID.into(),
        3600.0,
        Duration::from_secs(60),
        Arc::new(move |_| {
            seen.store(true, std::sync::atomic::Ordering::SeqCst);
            Box::pin(async { Ok(Vec::new()) })
        }),
    );
    let elsewhere = identity(json!({ "publicKeyURL": "https://evil.example.com/key.cer" }));
    let result = verifier.verify(Some(&elsewhere), NOW as i64).await;
    assert!(refusal(result).contains("apple.com"));
    assert!(!fetched.load(std::sync::atomic::Ordering::SeqCst));
}

#[tokio::test]
async fn the_wrong_bundle_id_is_refused() {
    let result = verifier("com.other.app").verify(Some(&identity(json!({}))), NOW as i64).await;
    assert!(refusal(result).contains("bundle"));
}
