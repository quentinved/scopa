//! How a route says no. Every refusal is JSON `{"error": …}` with the Worker's status, so the
//! app reads it exactly as it read the Worker's.

use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use serde::Serialize;
use serde_json::{Value, json};

#[derive(Debug)]
pub enum ApiError {
    /// A status and the whole body to send with it.
    Answer(StatusCode, Value),
    /// A Game Center signature that does not hold: 401 with the reason.
    Identity(String),
    /// Anything the Worker would have thrown: 500, the cause kept for the log.
    Internal(String),
}

pub type Reply = Result<Response, ApiError>;

/// `{"error": error}` with a status.
pub fn refuse(status: u16, error: &str) -> ApiError {
    ApiError::Answer(StatusCode::from_u16(status).unwrap_or(StatusCode::BAD_REQUEST), json!({ "error": error }))
}

/// The common refusal: a body that is not what the route takes.
pub fn bad(error: &str) -> ApiError {
    refuse(400, error)
}

/// A body sent as JSON with a status, `application/json` like the Worker's.
pub fn answer<T: Serialize>(status: u16, body: &T) -> Response {
    let text = serde_json::to_vec(body).unwrap_or_else(|_| b"{}".to_vec());
    let status = StatusCode::from_u16(status).unwrap_or(StatusCode::OK);
    let mut response = (status, text).into_response();
    response.headers_mut().insert(header::CONTENT_TYPE, HeaderValue::from_static("application/json"));
    response
}

pub fn ok<T: Serialize>(body: &T) -> Reply {
    Ok(answer(200, body))
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        match self {
            ApiError::Answer(status, body) => answer(status.as_u16(), &body),
            ApiError::Identity(reason) => answer(401, &json!({ "error": reason })),
            ApiError::Internal(cause) => {
                tracing::error!(%cause, "request failed");
                answer(500, &json!({ "error": "something went wrong" }))
            }
        }
    }
}

impl From<sqlx::Error> for ApiError {
    fn from(error: sqlx::Error) -> Self {
        ApiError::Internal(format!("database: {error}"))
    }
}

impl From<serde_json::Error> for ApiError {
    fn from(error: serde_json::Error) -> Self {
        ApiError::Internal(format!("json: {error}"))
    }
}
