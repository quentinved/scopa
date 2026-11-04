//! Tables two friends meet at: the v1 relay rooms of `room.ts`, speaking its wire exactly so
//! 1.4 and 1.5 keep working. A room lives from when its host opens it until everybody has
//! gone, and its four-letter code can be read out loud. Nothing is signed: tables work for
//! players who never signed in to Game Center.
//!
//! Each room is an actor (`room.rs`). Its record is also kept in `relay_rooms`, so a restart
//! puts every open table back and phones reconnect to the seat they had.

pub mod code;
pub mod room;

use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use axum::extract::ws::{CloseFrame, Message, WebSocket, WebSocketUpgrade, rejection::WebSocketUpgradeRejection};
use axum::extract::{Path, Query, State};
use axum::http::{HeaderMap, HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use futures_util::{SinkExt, StreamExt};
use scopa_wire::room::{Opened, RoomStatus, Seat};
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::SqlitePool;
use tokio::sync::{mpsc, oneshot};

use self::code::{is_code, make_code, normalise_code};
use self::room::{Command, Out, Refused, Room, RoomRecord};
use crate::body::{Body, js_slice};
use crate::config;
use crate::error::{Reply, answer, bad, refuse};
use crate::http::{client_too_old, link_origin};
use crate::metrics::Metrics;
use crate::state::Shared;
use crate::time::{Clock, millis};

pub const MAX_SEATS: u32 = 4;
/// Retries on a clash. Codes are four letters of a 32-letter alphabet, so it is rare.
const CODE_ATTEMPTS: usize = 5;
/// The most one frame may weigh before the socket itself gives up; the room drops anything
/// over `max_message_bytes` long before that, as the Worker did.
const MAX_FRAME_BYTES: usize = 1024 * 1024;

#[derive(Clone)]
struct Handle {
    record: Arc<RoomRecord>,
    inbox: mpsc::UnboundedSender<Command>,
}

pub struct Rooms {
    open: Arc<Mutex<HashMap<String, Handle>>>,
    limits: config::Rooms,
    db: SqlitePool,
    clock: Clock,
    metrics: Arc<Metrics>,
}

impl Rooms {
    pub fn new(limits: config::Rooms, db: SqlitePool, clock: Clock, metrics: Arc<Metrics>) -> Rooms {
        Rooms { open: Arc::default(), limits, db, clock, metrics }
    }

    fn lifetime_ms(&self) -> i64 {
        self.limits.lifetime_hours as i64 * 3_600_000
    }

    /// Opens a room under a fresh code, or None when none could be opened.
    pub fn open(&self, host: &str, host_name: &str, capacity: Option<&Value>) -> Option<String> {
        let capacity = match capacity.and_then(Value::as_f64) {
            Some(wanted) => (wanted.round().clamp(2.0, MAX_SEATS as f64)) as u32,
            None => MAX_SEATS,
        };
        let now = millis((self.clock)());
        let mut open = self.open.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        if open.len() >= self.limits.max_rooms {
            return None;
        }
        for _ in 0..CODE_ATTEMPTS {
            let code = make_code();
            if open.get(&code).is_some_and(|room| now - room.record.opened_at <= self.lifetime_ms()) {
                continue;
            }
            let record = RoomRecord {
                code: code.clone(),
                host: host.into(),
                host_name: js_slice(host_name, 40),
                capacity,
                opened_at: now,
            };
            let handle = self.spawn(Arc::new(record));
            self.persist(&handle.record);
            open.insert(code.clone(), handle);
            return Some(code);
        }
        None
    }

    /// The room under a code, unless it has outlived its day.
    fn find(&self, code: &str) -> Option<Handle> {
        let now = millis((self.clock)());
        let open = self.open.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        open.get(code).filter(|room| now - room.record.opened_at <= self.lifetime_ms()).cloned()
    }

    pub fn len(&self) -> usize {
        self.open.lock().map(|open| open.len()).unwrap_or(0)
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    fn spawn(&self, record: Arc<RoomRecord>) -> Handle {
        let (inbox, commands) = mpsc::unbounded_channel();
        let left_ms = (record.opened_at + self.lifetime_ms() - millis((self.clock)())).max(0) as u64;
        let ends_at = tokio::time::Instant::now() + Duration::from_millis(left_ms);
        let room = Room::new(record.clone(), self.limits.clone(), ends_at);
        let (open, db, metrics) = (self.open.clone(), self.db.clone(), self.metrics.clone());
        metrics.room_opened();
        tokio::spawn(room.run(commands, move |ended| {
            let mut open = open.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
            if open.get(&ended.code).is_some_and(|room| room.record.opened_at == ended.opened_at) {
                open.remove(&ended.code);
            }
            metrics.room_closed();
            let (code, opened_at) = (ended.code.clone(), ended.opened_at);
            tokio::spawn(async move {
                let forget = sqlx::query("DELETE FROM relay_rooms WHERE code = ?1 AND opened_at = ?2");
                let _ = forget.bind(code).bind(opened_at).execute(&db).await;
            });
        }));
        Handle { record, inbox }
    }

    /// Written in the background: a room is usable before its row lands.
    fn persist(&self, record: &RoomRecord) {
        let db = self.db.clone();
        let record = record.clone();
        tokio::spawn(async move {
            let write = sqlx::query(
                "INSERT OR REPLACE INTO relay_rooms (code, host, host_name, capacity, opened_at) VALUES (?1, ?2, ?3, ?4, ?5)",
            );
            let written = write
                .bind(&record.code)
                .bind(&record.host)
                .bind(&record.host_name)
                .bind(record.capacity as i64)
                .bind(record.opened_at)
                .execute(&db)
                .await;
            if let Err(error) = written {
                tracing::warn!(code = %record.code, %error, "could not keep the room");
            }
        });
    }

    /// Puts back every room still within its day, empty, as after a restart.
    pub async fn restore(&self) -> sqlx::Result<usize> {
        let since = millis((self.clock)()) - self.lifetime_ms();
        sqlx::query("DELETE FROM relay_rooms WHERE opened_at < ?1").bind(since).execute(&self.db).await?;
        let rows: Vec<(String, String, String, i64, i64)> =
            sqlx::query_as("SELECT code, host, host_name, capacity, opened_at FROM relay_rooms")
                .fetch_all(&self.db)
                .await?;
        let count = rows.len();
        let mut open = self.open.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        for (code, host, host_name, capacity, opened_at) in rows {
            let record = RoomRecord { code: code.clone(), host, host_name, capacity: capacity as u32, opened_at };
            open.insert(code, self.spawn(Arc::new(record)));
        }
        Ok(count)
    }
}

/// The room's own answers were `application/json; charset=utf-8`; the Worker's refusals in
/// front of it, `answer`'s plain `application/json`.
fn room_json(status: u16, body: &Value) -> Response {
    let mut response = (StatusCode::from_u16(status).unwrap_or(StatusCode::OK), body.to_string()).into_response();
    response.headers_mut().insert(header::CONTENT_TYPE, HeaderValue::from_static("application/json; charset=utf-8"));
    response
}

// MARK: Routes

/// `POST /v1/rooms`: `{host, name, capacity}` to `{code, link}`.
pub async fn open_room(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let field = |key: &str| body.get(key).and_then(Value::as_str).unwrap_or("").trim().to_string();
    let (host, name) = (field("host"), field("name"));
    if host.is_empty() || crate::body::js_length(&host) > 100 {
        return Err(bad("bad host"));
    }
    if name.is_empty() {
        return Err(bad("no name"));
    }
    let code =
        app.rooms.open(&host, &name, body.get("capacity")).ok_or_else(|| refuse(503, "could not open a table"))?;
    let link = format!("{}/j/{code}", link_origin(&app.config, &headers));
    crate::error::ok(&Opened { code, link })
}

/// `/v1/rooms/CODE`: what the join screen shows before it commits.
pub async fn room_status(State(app): State<Shared>, method: axum::http::Method, Path(code): Path<String>) -> Response {
    let code = normalise_code(&code);
    if !is_code(&code) {
        return answer(404, &json!({ "error": "no such table" }));
    }
    if method != axum::http::Method::GET {
        return answer(404, &json!({ "error": "not found" }));
    }
    let Some(room) = app.rooms.find(&code) else { return room_json(404, &json!({ "open": false })) };
    let (reply, seats) = oneshot::channel();
    if room.inbox.send(Command::Status(reply)).is_err() {
        return room_json(404, &json!({ "open": false }));
    }
    let seats = seats.await.unwrap_or_default();
    let status = RoomStatus {
        open: true,
        host: room.record.host_name.clone(),
        seated: seats.len() as u32,
        capacity: room.record.capacity,
        players: seats.into_iter().map(|seat| seat.name).collect(),
    };
    room_json(200, &serde_json::to_value(status).unwrap_or_default())
}

#[derive(Deserialize)]
pub struct SocketQuery {
    player: Option<String>,
    name: Option<String>,
}

/// `/v1/rooms/CODE/LEAF[/…]`: only `GET …/socket` is anything.
pub async fn room_leaf(
    State(app): State<Shared>,
    method: axum::http::Method,
    headers: HeaderMap,
    Path((code, rest)): Path<(String, String)>,
    Query(query): Query<SocketQuery>,
    upgrade: Result<WebSocketUpgrade, WebSocketUpgradeRejection>,
) -> Response {
    let code = normalise_code(&code);
    if !is_code(&code) {
        return answer(404, &json!({ "error": "no such table" }));
    }
    if method != axum::http::Method::GET || rest.split('/').next() != Some("socket") {
        return answer(404, &json!({ "error": "not found" }));
    }
    socket(app, &code, headers, query, upgrade).await
}

/// The web socket the game runs over. Frames up are `{to, data}`; down, the room's own.
async fn socket(
    app: Shared,
    code: &str,
    headers: HeaderMap,
    query: SocketQuery,
    upgrade: Result<WebSocketUpgrade, WebSocketUpgradeRejection>,
) -> Response {
    let Ok(upgrade) = upgrade else { return room_json(426, &json!({ "error": "expected a websocket" })) };
    let Some(room) = app.rooms.find(code) else { return room_json(404, &json!({ "error": "no such table" })) };
    let player = js_slice(query.player.as_deref().unwrap_or(""), 100);
    let name = Some(js_slice(query.name.as_deref().unwrap_or(""), 40)).filter(|name| !name.is_empty());
    if player.is_empty() {
        return room_json(400, &json!({ "error": "no player" }));
    }
    let upgrade = upgrade.max_message_size(MAX_FRAME_BYTES).max_frame_size(MAX_FRAME_BYTES);
    if client_too_old(&app.config, &headers) {
        return upgrade.on_upgrade(|mut socket| async move {
            let close = CloseFrame { code: 4026, reason: "update".into() };
            let _ = socket.send(Message::Close(Some(close))).await;
        });
    }
    let seat = Seat { id: player, name: name.unwrap_or_else(|| "Someone".into()) };
    let (out, outgoing) = mpsc::unbounded_channel();
    let (reply, joined) = oneshot::channel();
    if room.inbox.send(Command::Join { seat, out, reply }).is_err() {
        return room_json(404, &json!({ "error": "no such table" }));
    }
    let conn = match joined.await {
        Ok(Ok(conn)) => conn,
        Ok(Err(Refused::Full)) => return room_json(409, &json!({ "error": "table is full" })),
        _ => return room_json(404, &json!({ "error": "no such table" })),
    };
    let seated = Seated { inbox: room.inbox, conn };
    let idle = Duration::from_secs(app.config.rooms.idle_timeout_seconds.max(1));
    let metrics = app.metrics.clone();
    upgrade.on_upgrade(move |socket| serve(socket, seated, outgoing, idle, metrics))
}

/// A seat held by one socket. However the socket ends, or if it never opens, the room hears.
struct Seated {
    inbox: mpsc::UnboundedSender<Command>,
    conn: u64,
}

impl Drop for Seated {
    fn drop(&mut self) {
        let _ = self.inbox.send(Command::Gone { conn: self.conn });
    }
}

/// Pumps one socket: frames up into the room, the room's frames down. A socket that sends
/// nothing, not even the app's ping, for `idle` is a phone that walked out of signal.
async fn serve(
    socket: WebSocket,
    seated: Seated,
    mut outgoing: mpsc::UnboundedReceiver<Out>,
    idle: Duration,
    metrics: Arc<Metrics>,
) {
    metrics.socket_opened();
    let (mut sink, mut stream) = socket.split();
    let mut writer = tokio::spawn(async move {
        while let Some(out) = outgoing.recv().await {
            let message = match out {
                Out::Text(text) => Message::Text(text.into()),
                Out::Close(code, reason) => {
                    let _ = sink.send(Message::Close(Some(CloseFrame { code, reason: reason.into() }))).await;
                    break;
                }
            };
            if sink.send(message).await.is_err() {
                break;
            }
        }
        let _ = sink.close().await;
    });
    loop {
        tokio::select! {
            _ = &mut writer => break,
            next = tokio::time::timeout(idle, stream.next()) => match next {
                Ok(Some(Ok(Message::Text(text)))) => {
                    let _ = seated.inbox.send(Command::Frame { conn: seated.conn, text: text.to_string() });
                }
                Ok(Some(Ok(Message::Close(_)) | Err(_)) | None) | Err(_) => break,
                Ok(Some(Ok(_))) => {}
            },
        }
    }
    drop(seated);
    metrics.socket_closed();
}
