//! Request bodies read the way the Worker read them: as untyped JSON, checked field by field,
//! so every refusal says what the Worker's said, in the same order.
//!
//! Some routes caught a body that was not JSON and refused it with a reason; the rest threw,
//! which the Worker answered with a 500. `Body` keeps both possible.

use axum::body::Bytes;
use axum::extract::{FromRequest, Request};
use serde_json::Value;

use crate::error::ApiError;

/// The most a body may weigh: a profile is 64 KB, and a ledger page 500 entries of 4 KB.
pub const MAX_BODY_BYTES: usize = 4 * 1024 * 1024;

/// A request body: `None` when it was not JSON at all.
pub struct Body(pub Option<Value>);

impl<S: Send + Sync> FromRequest<S> for Body {
    type Rejection = ApiError;

    async fn from_request(request: Request, state: &S) -> Result<Self, Self::Rejection> {
        let bytes = Bytes::from_request(request, state).await.map_err(|error| ApiError::Internal(error.to_string()))?;
        if bytes.len() > MAX_BODY_BYTES {
            return Err(crate::error::refuse(413, "too large"));
        }
        Ok(Body(serde_json::from_slice(&bytes).ok()))
    }
}

impl Body {
    /// For a route that read `await request.json()` straight: not JSON, or `null`, threw.
    pub fn uncaught(self) -> Result<Value, ApiError> {
        match self.0 {
            None => Err(ApiError::Internal("body is not JSON".into())),
            Some(Value::Null) => Err(ApiError::Internal("body is null".into())),
            Some(value) => Ok(value),
        }
    }

    /// For a route that caught it: anything that is not JSON reads as `null`.
    pub fn caught(self) -> Value {
        self.0.unwrap_or(Value::Null)
    }
}

/// `Number.isInteger`: a number with nothing after the point, however it was written.
pub fn integer(value: Option<&Value>) -> Option<i64> {
    let number = value?.as_number()?;
    if let Some(whole) = number.as_i64() {
        return Some(whole);
    }
    let float = number.as_f64()?;
    (float.is_finite() && float.fract() == 0.0 && float.abs() < 9.0e15).then_some(float as i64)
}

pub fn text(value: Option<&Value>) -> Option<&str> {
    value?.as_str()
}

/// `body.identity?.gamePlayerID`, when it is there to check at all.
pub fn player_of(body: &Value) -> Option<&str> {
    body.get("identity")?.get("gamePlayerID")?.as_str().filter(|id| !id.is_empty())
}

/// A display name as the Worker kept it: the first forty UTF-16 units, or "Player".
pub fn display_name(identity: &Value) -> String {
    let name = identity.get("displayName").and_then(Value::as_str).unwrap_or("");
    let cut = js_slice(name, 40);
    if cut.is_empty() { "Player".to_string() } else { cut }
}

/// `text.slice(0, units)`: JavaScript counts UTF-16 units, so an emoji is two. A surrogate
/// pair cut in half leaves its first half, which Rust cannot hold; that one is dropped.
pub fn js_slice(text: &str, units: usize) -> String {
    let mut out = String::new();
    let mut used = 0;
    for character in text.chars() {
        used += character.len_utf16();
        if used > units {
            break;
        }
        out.push(character);
    }
    out
}

/// `text.length` in UTF-16 units.
pub fn js_length(text: &str) -> usize {
    text.encode_utf16().count()
}

/// `JSON.stringify(value).length`, for the Worker's size limits.
pub fn json_length(value: &Value) -> usize {
    serde_json::to_string(value).map(|text| js_length(&text)).unwrap_or(usize::MAX)
}

/// `/^\d{4}-\d{2}-\d{2}$/` and friends: digits and fixed punctuation, by a pattern of `9`s.
pub fn shaped(text: &str, pattern: &str) -> bool {
    text.len() == pattern.len()
        && text.bytes().zip(pattern.bytes()).all(|(c, p)| if p == b'9' { c.is_ascii_digit() } else { c == p })
}
