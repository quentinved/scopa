//! Checks that a request comes from the Game Center player it claims to, as `gamecenter.ts`
//! did: Apple's certificate is fetched from `publicKeyURL` (https, `*.apple.com` only), its
//! public key taken out, and an RSA PKCS#1 v1.5 SHA-256 signature checked over player id,
//! bundle id, the timestamp as a big-endian 64-bit integer, and the salt. Apple signs either
//! the team player id or the game player id, so both are tried.
//!
//! Refusals say what the Worker said (a 401 with the reason); what the Worker would have
//! thrown on, a missing identity or a signature that is not base64, is a 500 as it was.

use std::collections::HashMap;
use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use base64::Engine;
use base64::alphabet;
use base64::engine::{DecodePaddingMode, GeneralPurpose, GeneralPurposeConfig};
use ring::signature::{RSA_PKCS1_2048_8192_SHA256, UnparsedPublicKey};
use serde_json::Value;

use crate::error::ApiError;

/// Where certificates come from: Apple over HTTPS, or a test's own.
pub type Fetch = Arc<dyn Fn(String) -> Pin<Box<dyn Future<Output = Result<Vec<u8>, String>> + Send>> + Send + Sync>;

/// Certificates kept at once. Only `*.apple.com` URLs get this far, and Apple uses a handful.
const CACHE_SIZE: usize = 32;
/// More than any certificate weighs.
const MAX_CERTIFICATE_BYTES: usize = 64 * 1024;

/// A certificate and when it was fetched.
type Kept = (Instant, Arc<Vec<u8>>);

pub struct Verifier {
    bundle_id: String,
    max_age_seconds: f64,
    keep: Duration,
    fetch: Fetch,
    cache: Mutex<HashMap<String, Kept>>,
}

impl Verifier {
    pub fn new(bundle_id: String, max_age_seconds: f64, keep: Duration, fetch: Fetch) -> Verifier {
        Verifier { bundle_id, max_age_seconds, keep, fetch, cache: Mutex::new(HashMap::new()) }
    }

    /// Apple's certificates over the network, with a short timeout.
    pub fn apple() -> Fetch {
        let client = reqwest::Client::builder().timeout(Duration::from_secs(10)).build().unwrap_or_default();
        Arc::new(move |url| {
            let client = client.clone();
            Box::pin(async move { download(&client, &url).await })
        })
    }

    /// The signed player id, or why not. `now_ms` is the server's clock.
    pub async fn verify(&self, identity: Option<&Value>, now_ms: i64) -> Result<(), ApiError> {
        let identity = identity.filter(|value| value.is_object()).ok_or_else(|| thrown("no identity object"))?;
        let field = |key: &str| identity.get(key).and_then(Value::as_str);
        if field("bundleID") != Some(self.bundle_id.as_str()) {
            return Err(ApiError::Identity("wrong bundle id".into()));
        }
        let url = field("publicKeyURL").ok_or_else(|| thrown("no publicKeyURL"))?;
        check_apple(url)?;
        let timestamp = identity.get("timestamp").and_then(Value::as_f64).ok_or_else(|| thrown("no timestamp"))?;
        self.check_age(timestamp, now_ms)?;

        let certificate = self.certificate(url).await?;
        let key = rsa_public_key(&subject_public_key_info(&certificate)?)?;
        let signature = decode64(field("signature"))?;
        let salt = decode64(field("salt"))?;
        let candidates = [field("teamPlayerID"), field("gamePlayerID")];
        for player in candidates.into_iter().flatten().filter(|id| !id.is_empty()) {
            let payload = signed_payload(player, &self.bundle_id, timestamp, &salt);
            if UnparsedPublicKey::new(&RSA_PKCS1_2048_8192_SHA256, &key).verify(&payload, &signature).is_ok() {
                return Ok(());
            }
        }
        Err(ApiError::Identity("signature does not verify".into()))
    }

    /// Game Center gives milliseconds; seconds are accepted too.
    fn check_age(&self, timestamp: f64, now_ms: i64) -> Result<(), ApiError> {
        let seconds = if timestamp > 1e11 { timestamp / 1000.0 } else { timestamp };
        if (now_ms as f64 / 1000.0 - seconds).abs() > self.max_age_seconds {
            return Err(ApiError::Identity("signature too old".into()));
        }
        Ok(())
    }

    async fn certificate(&self, url: &str) -> Result<Arc<Vec<u8>>, ApiError> {
        if let Some(kept) = self.kept(url) {
            return Ok(kept);
        }
        let bytes = Arc::new((self.fetch)(url.to_string()).await.map_err(|cause| {
            tracing::warn!(%url, %cause, "certificate fetch failed");
            ApiError::Identity("could not fetch certificate".into())
        })?);
        let mut cache = self.cache.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        if cache.len() >= CACHE_SIZE {
            cache.clear();
        }
        cache.insert(url.to_string(), (Instant::now(), bytes.clone()));
        Ok(bytes)
    }

    fn kept(&self, url: &str) -> Option<Arc<Vec<u8>>> {
        let cache = self.cache.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        cache.get(url).filter(|(at, _)| at.elapsed() < self.keep).map(|(_, bytes)| bytes.clone())
    }
}

async fn download(client: &reqwest::Client, url: &str) -> Result<Vec<u8>, String> {
    let response = client.get(url).send().await.map_err(|error| error.to_string())?;
    if !response.status().is_success() {
        return Err(format!("status {}", response.status()));
    }
    let bytes = response.bytes().await.map_err(|error| error.to_string())?;
    if bytes.len() > MAX_CERTIFICATE_BYTES {
        return Err("certificate too large".into());
    }
    Ok(bytes.to_vec())
}

fn thrown(cause: &str) -> ApiError {
    ApiError::Internal(format!("identity: {cause}"))
}

/// https, and a host under apple.com, read the way a browser reads the URL.
fn check_apple(url: &str) -> Result<(), ApiError> {
    let parsed = reqwest::Url::parse(url).map_err(|_| thrown("publicKeyURL is not a URL"))?;
    let host = parsed.host_str().unwrap_or("");
    if parsed.scheme() != "https" || !host.ends_with(".apple.com") {
        return Err(ApiError::Identity("certificate must come from apple.com".into()));
    }
    Ok(())
}

/// `atob`: padding optional, stray low bits forgiven.
const ATOB: GeneralPurpose = GeneralPurpose::new(
    &alphabet::STANDARD,
    GeneralPurposeConfig::new()
        .with_decode_padding_mode(DecodePaddingMode::Indifferent)
        .with_decode_allow_trailing_bits(true),
);

/// Base64 as the Worker read it, the URL-safe alphabet mapped back first.
fn decode64(text: Option<&str>) -> Result<Vec<u8>, ApiError> {
    let text = text.ok_or_else(|| thrown("missing base64"))?.replace('-', "+").replace('_', "/");
    ATOB.decode(text).map_err(|_| thrown("not base64"))
}

/// Player id, bundle id, the timestamp as a big-endian 64-bit integer, then the salt.
pub fn signed_payload(player: &str, bundle: &str, timestamp: f64, salt: &[u8]) -> Vec<u8> {
    let stamp = (timestamp.trunc() as i64) as u64;
    let mut out = Vec::with_capacity(player.len() + bundle.len() + 8 + salt.len());
    out.extend_from_slice(player.as_bytes());
    out.extend_from_slice(bundle.as_bytes());
    out.extend_from_slice(&stamp.to_be_bytes());
    out.extend_from_slice(salt);
    out
}

// MARK: Just enough ASN.1 to find the public key in an X.509 certificate
//
//   Certificate ::= SEQUENCE { tbsCertificate SEQUENCE { [0] version OPTIONAL, serialNumber,
//     signature, issuer, validity, subject, subjectPublicKeyInfo, … }, … }

struct Element {
    tag: u8,
    start: usize,
    content: usize,
    end: usize,
}

fn read_element(bytes: &[u8], at: usize) -> Result<Element, ApiError> {
    let truncated = || ApiError::Identity("truncated certificate".into());
    let tag = *bytes.get(at).ok_or_else(truncated)?;
    let mut cursor = at + 1;
    let mut length = *bytes.get(cursor).ok_or_else(truncated)? as usize;
    cursor += 1;
    if length & 0x80 != 0 {
        let count = length & 0x7f;
        if count == 0 || count > 4 {
            return Err(ApiError::Identity("unsupported length".into()));
        }
        length = 0;
        for _ in 0..count {
            length = (length << 8) | *bytes.get(cursor).ok_or_else(truncated)? as usize;
            cursor += 1;
        }
    }
    let end = cursor.checked_add(length).filter(|end| *end <= bytes.len()).ok_or_else(truncated)?;
    Ok(Element { tag, start: at, content: cursor, end })
}

fn children(bytes: &[u8], parent: &Element) -> Result<Vec<Element>, ApiError> {
    let mut list = Vec::new();
    let mut cursor = parent.content;
    while cursor < parent.end {
        let child = read_element(bytes, cursor)?;
        cursor = child.end;
        list.push(child);
    }
    Ok(list)
}

/// The SubjectPublicKeyInfo element, header included.
pub fn subject_public_key_info(der: &[u8]) -> Result<Vec<u8>, ApiError> {
    let not_certificate = || ApiError::Identity("not a certificate".into());
    let certificate = read_element(der, 0)?;
    if certificate.tag != 0x30 {
        return Err(not_certificate());
    }
    let tbs =
        children(der, &certificate)?.into_iter().next().filter(|tbs| tbs.tag == 0x30).ok_or_else(not_certificate)?;
    let fields = children(der, &tbs)?;
    // An explicit version is tagged [0]. Without it the serial number comes first.
    let offset = if fields.first().map(|field| field.tag) == Some(0xa0) { 1 } else { 0 };
    let spki = fields
        .get(offset + 5)
        .filter(|spki| spki.tag == 0x30)
        .ok_or_else(|| ApiError::Identity("no public key in certificate".into()))?;
    Ok(der[spki.start..spki.end].to_vec())
}

/// The PKCS#1 RSAPublicKey inside a SubjectPublicKeyInfo's bit string, which is what `ring`
/// takes.
fn rsa_public_key(spki: &[u8]) -> Result<Vec<u8>, ApiError> {
    let outer = read_element(spki, 0)?;
    let parts = children(spki, &outer)?;
    let bits = parts.get(1).filter(|bits| bits.tag == 0x03).ok_or_else(|| thrown("public key is not a bit string"))?;
    let key = spki.get(bits.content + 1..bits.end).ok_or_else(|| thrown("empty public key"))?;
    Ok(key.to_vec())
}
