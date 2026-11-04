//! The server's own routes over the real schema, for tests that go end to end: a fresh
//! database in a temporary directory, a call through the real router, and a Game Center
//! signature made here with a certificate made here and fetched in place of Apple's.
#![allow(dead_code)]

use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex, OnceLock};

use axum::body::Body;
use axum::http::{Request, StatusCode};
use base64::Engine;
use base64::engine::general_purpose::STANDARD;
use chrono::{DateTime, Duration, Utc};
use ring::rand::SystemRandom;
use ring::signature::{RSA_PKCS1_SHA256, RsaKeyPair};
use scopa_server::config::Config;
use scopa_server::gamecenter::{Fetch, signed_payload};
use scopa_server::state::{App, Shared};
use scopa_server::{db, http};
use serde_json::{Value, json};
use sqlx::SqlitePool;
use tempfile::TempDir;
use tower::ServiceExt;

pub const BUNDLE_ID: &str = "com.quentinvedrenne.scopa";
pub const KEY_URL: &str = "https://static.gc.apple.com/public-key/gc-prod-4.cer";

/// A key and its self-signed certificate, made once per test binary with openssl.
pub struct Signer {
    pub certificate: Vec<u8>,
    pub key: RsaKeyPair,
    /// The key as openssl wrote it, for tests that compare public keys.
    pub key_der: Vec<u8>,
}

pub fn signer() -> &'static Signer {
    static SIGNER: OnceLock<Signer> = OnceLock::new();
    SIGNER.get_or_init(|| {
        let dir = tempfile::tempdir().unwrap();
        let path = |name: &str| dir.path().join(name).to_string_lossy().to_string();
        openssl(&[
            "req",
            "-x509",
            "-newkey",
            "rsa:2048",
            "-nodes",
            "-keyout",
            &path("key.pem"),
            "-out",
            &path("cert.der"),
            "-outform",
            "DER",
            "-days",
            "2",
            "-subj",
            "/CN=test",
            "-sha256",
        ]);
        openssl(&["pkcs8", "-topk8", "-nocrypt", "-in", &path("key.pem"), "-outform", "DER", "-out", &path("key.p8")]);
        let key_der = std::fs::read(path("key.p8")).unwrap();
        Signer {
            certificate: std::fs::read(path("cert.der")).unwrap(),
            key: RsaKeyPair::from_pkcs8(&key_der).unwrap(),
            key_der,
        }
    })
}

fn openssl(args: &[&str]) {
    let status = Command::new("openssl").args(args).stdout(Stdio::null()).stderr(Stdio::null()).status().unwrap();
    assert!(status.success(), "openssl {args:?}");
}

/// Signs as Game Center signs: player id, bundle id, timestamp, salt.
pub fn sign(player: &str, bundle: &str, timestamp: f64, salt: &[u8]) -> String {
    let key = &signer().key;
    let mut signature = vec![0; key.public().modulus_len()];
    key.sign(&RSA_PKCS1_SHA256, &SystemRandom::new(), &signed_payload(player, bundle, timestamp, salt), &mut signature)
        .unwrap();
    STANDARD.encode(signature)
}

/// A fresh identity for a player, signed now. Its display name is the id without "G:".
pub fn identity(player: &str) -> Value {
    identity_at(player, Utc::now())
}

pub fn identity_at(player: &str, at: DateTime<Utc>) -> Value {
    let timestamp = at.timestamp_millis() as f64;
    let mut salt = [0u8; 8];
    getrandom::fill(&mut salt).unwrap();
    json!({
        "gamePlayerID": player,
        "bundleID": BUNDLE_ID,
        "publicKeyURL": KEY_URL,
        "signature": sign(player, BUNDLE_ID, timestamp, &salt),
        "salt": STANDARD.encode(salt),
        "timestamp": timestamp,
        "displayName": player.chars().skip(2).collect::<String>(),
    })
}

/// Hands out the test certificate whatever URL is asked for.
pub fn fetch() -> Fetch {
    Arc::new(|_url| Box::pin(async { Ok(signer().certificate.clone()) }))
}

/// A clock a test can move.
#[derive(Clone)]
pub struct TestClock(Arc<Mutex<Option<DateTime<Utc>>>>);

impl TestClock {
    /// Real time until set.
    pub fn now(&self) -> DateTime<Utc> {
        self.0.lock().unwrap().unwrap_or_else(Utc::now)
    }

    pub fn set(&self, at: DateTime<Utc>) {
        *self.0.lock().unwrap() = Some(at);
    }

    pub fn advance(&self, by: Duration) {
        let now = self.now();
        self.set(now + by);
    }
}

/// A fresh ladder: an empty database at the latest schema, and the app over it.
pub struct Ladder {
    pub app: Shared,
    pub clock: TestClock,
    pub dir: TempDir,
}

impl Ladder {
    pub async fn new() -> Ladder {
        Ladder::with_config(Config::default()).await
    }

    pub async fn with_config(mut config: Config) -> Ladder {
        let dir = tempfile::tempdir().unwrap();
        config.database = dir.path().join("scopa.db");
        let pool = db::open(&config.database).await.unwrap();
        db::migrate(&pool).await.unwrap();
        let clock = TestClock(Arc::default());
        let ticking = clock.clone();
        let app = App::new(config, pool, fetch(), Arc::new(move || ticking.now()));
        Ladder { app, clock, dir }
    }

    pub fn db(&self) -> &SqlitePool {
        &self.app.db
    }

    pub fn path(&self) -> PathBuf {
        self.app.config.database.clone()
    }

    /// Runs one or more statements straight into the database.
    pub async fn sql(&self, statements: &str) {
        sqlx::raw_sql(statements).execute(self.db()).await.unwrap();
    }

    /// A GET, or a POST with a body, optionally carrying request headers.
    pub async fn call(&self, path: &str, body: Option<&Value>, headers: &[(&str, &str)]) -> (StatusCode, Value) {
        let (status, text) =
            self.raw(if body.is_some() { "POST" } else { "GET" }, path, body.map(Value::to_string), headers).await;
        (status, serde_json::from_str(&text).unwrap_or(Value::String(text)))
    }

    pub async fn get(&self, path: &str) -> Value {
        self.call(path, None, &[]).await.1
    }

    pub async fn post(&self, path: &str, body: Value) -> (StatusCode, Value) {
        self.call(path, Some(&body), &[]).await
    }

    pub async fn raw(
        &self,
        method: &str,
        path: &str,
        body: Option<String>,
        headers: &[(&str, &str)],
    ) -> (StatusCode, String) {
        let response = self.response(method, path, body, headers).await;
        let status = response.status();
        let bytes = axum::body::to_bytes(response.into_body(), usize::MAX).await.unwrap();
        (status, String::from_utf8_lossy(&bytes).to_string())
    }

    pub async fn response(
        &self,
        method: &str,
        path: &str,
        body: Option<String>,
        headers: &[(&str, &str)],
    ) -> axum::response::Response {
        let mut request = Request::builder().method(method).uri(path);
        for (name, value) in headers {
            request = request.header(*name, *value);
        }
        let request = request.body(body.map(Body::from).unwrap_or_else(Body::empty)).unwrap();
        http::app(self.app.clone()).oneshot(request).await.unwrap()
    }
}
