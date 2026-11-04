//! The Worker and this server, answer for answer. `scopa-wire/tests/golden/worker-v1.json` is what the
//! Worker's own code answered to a scripted session of every non-room `/v1` route (recorded
//! by `tests/parity/record-worker.ts`); the same session is replayed here against the real
//! router and a fresh database, and every status, content type, cache header and body must
//! match. Instants are compared as "<time>", and today and this season by name.

mod common;

use std::path::PathBuf;

use chrono::{Duration, Utc};
use common::{Ladder, identity};
use scopa_server::time::{day, iso_seconds, season_of};
use serde_json::{Map, Value};

fn today() -> String {
    day(Utc::now())
}

fn season() -> String {
    season_of(Utc::now())
}

/// A request template made real: identities signed now, today and this season filled in.
fn resolve(template: &Value) -> Value {
    match template {
        Value::String(text) => match text.strip_prefix("$ago:") {
            Some(hours) => {
                let hours: f64 = hours.parse().unwrap();
                Value::String(iso_seconds(Utc::now() - Duration::milliseconds((hours * 3_600_000.0) as i64)))
            }
            None => Value::String(text.replace("$today", &today()).replace("$season", &season())),
        },
        Value::Array(items) => Value::Array(items.iter().map(resolve).collect()),
        Value::Object(fields) => {
            let mut out = match fields.get("$identity").and_then(Value::as_str) {
                Some(player) => identity(player).as_object().unwrap().clone(),
                None => Map::new(),
            };
            for (key, value) in fields.iter().filter(|(key, _)| *key != "$identity") {
                out.insert(key.clone(), resolve(value));
            }
            Value::Object(out)
        }
        other => other.clone(),
    }
}

fn is_instant(text: &str) -> bool {
    let bytes = text.as_bytes();
    text.len() >= 20
        && text.ends_with('Z')
        && bytes[4] == b'-'
        && bytes[7] == b'-'
        && bytes[10] == b'T'
        && text[11..text.len() - 1].bytes().all(|byte| byte.is_ascii_digit() || byte == b':' || byte == b'.')
}

/// Today and this season by name, and every other instant as "<time>".
fn generalise(value: &Value) -> Value {
    match value {
        Value::String(text) if is_instant(text) => Value::String("<time>".into()),
        Value::String(text) => Value::String(text.replace(&today(), "$today").replace(&season(), "$season")),
        Value::Array(items) => Value::Array(items.iter().map(generalise).collect()),
        Value::Object(fields) => {
            Value::Object(fields.iter().map(|(key, value)| (key.clone(), generalise(value))).collect())
        }
        other => other.clone(),
    }
}

#[tokio::test]
async fn every_route_answers_as_the_worker_did() {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../scopa-wire/tests/golden/worker-v1.json");
    let recorded: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let ladder = Ladder::new().await;
    let mut compared = 0;
    let mut differences = Vec::new();
    for step in recorded["steps"].as_array().unwrap() {
        let name = step["name"].as_str().unwrap();
        if let Some(sql) = step["sql"].as_str() {
            ladder.sql(&sql.replace("$season", &season())).await;
            continue;
        }
        let method = step["method"].as_str().unwrap();
        let body = match (step.get("rawBody"), step.get("body")) {
            (Some(raw), _) => Some(raw.as_str().unwrap().to_string()),
            (None, Some(template)) => Some(resolve(template).to_string()),
            (None, None) => None,
        };
        let headers: Vec<(String, String)> = step["headers"]
            .as_object()
            .map(|headers| {
                headers.iter().map(|(name, value)| (name.clone(), value.as_str().unwrap().to_string())).collect()
            })
            .unwrap_or_default();
        let headers: Vec<(&str, &str)> = headers.iter().map(|(name, value)| (name.as_str(), value.as_str())).collect();
        let response = ladder.response(method, step["path"].as_str().unwrap(), body, &headers).await;
        let status = response.status().as_u16();
        let header = |name: &str| response.headers().get(name).and_then(|value| value.to_str().ok()).map(String::from);
        let (content_type, cache) = (header("content-type"), header("cache-control"));
        let bytes = axum::body::to_bytes(response.into_body(), usize::MAX).await.unwrap();
        let text = String::from_utf8_lossy(&bytes).to_string();
        compared += 1;

        let mut problems = Vec::new();
        if status != step["status"].as_u64().unwrap() as u16 {
            problems.push(format!("status {status}, Worker {}", step["status"]));
        }
        if content_type.as_deref() != step["contentType"].as_str() {
            problems.push(format!("content-type {content_type:?}, Worker {}", step["contentType"]));
        }
        if cache.as_deref() != step["cacheControl"].as_str() {
            problems.push(format!("cache-control {cache:?}, Worker {}", step["cacheControl"]));
        }
        match step.get("json") {
            Some(expected) => {
                let ours = serde_json::from_str::<Value>(&text).map(|value| generalise(&value));
                if ours.as_ref().ok() != Some(expected) {
                    problems.push(format!(
                        "body\n      ours:   {}\n      Worker: {expected}",
                        ours.map(|v| v.to_string()).unwrap_or(text.clone())
                    ));
                }
            }
            None if text != step["text"].as_str().unwrap() => problems.push("page text differs".into()),
            None => {}
        }
        if !problems.is_empty() {
            differences.push(format!("{name}: {}", problems.join("; ")));
        }
    }
    assert!(compared > 140, "only {compared} steps compared");
    assert!(
        differences.is_empty(),
        "{} of {compared} answers differ from the Worker's:\n  {}",
        differences.len(),
        differences.join("\n  ")
    );
}
