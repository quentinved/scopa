//! The one ranked queue: every search polls it, and a pairing opens a relay room both phones
//! join. The Worker kept it in a single Durable Object; here it is one `Line` behind a lock,
//! since opening a room in process is immediate and nothing in a poll waits on I/O.
//!
//! Unsigned like rooms: the queue only seats players, and the result is signed later.

pub mod line;

use std::sync::Mutex;

use axum::extract::State;
use scopa_wire::ladder::Done;
use scopa_wire::queue::{Format, SeekAnswer};
use serde_json::Value;

use self::line::{Line, Teammate};
use crate::body::{Body, js_length, js_slice};
use crate::config;
use crate::error::{Reply, bad, ok};
use crate::rooms::Rooms;
use crate::state::Shared;
use crate::time::millis;

const MAX_NAME_LENGTH: usize = 40;
const MAX_ID_LENGTH: usize = 100;

pub struct Queue {
    line: Mutex<Line>,
}

impl Queue {
    pub fn new(limits: config::Queue) -> Queue {
        Queue { line: Mutex::new(Line::new(limits.stale_ms, limits.paired_ms)) }
    }

    pub fn len(&self) -> usize {
        self.line.lock().map(|line| line.size()).unwrap_or(0)
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// One poll. A search that can be paired is paired here, and its room opened at once.
    pub fn seek(&self, rooms: &Rooms, search: Search, now: i64) -> SeekAnswer {
        let mut line = self.line.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        let Search { player, name, format, id, teammate } = search;
        let answer = line.seek(&player, &name, format, now, &id, teammate.clone());
        if answer.pairing.is_some() {
            return answer;
        }
        let Some(found) = line.find_match(&player) else { return answer };
        // Two humans sit at a solo room, the house chairs the host's to fill; four at a duo's.
        let humans = if found.format == Format::Duo { 4 } else { 2 };
        let Some(code) = rooms.open(&found.host_player, &found.host_name, Some(&Value::from(humans))) else {
            line.unmatch(&found);
            return SeekAnswer { searching: answer.searching, pairing: None };
        };
        if !line.settle(&found, &code, now) {
            return SeekAnswer { searching: answer.searching, pairing: None };
        }
        line.seek(&player, &name, format, now, &id, teammate)
    }
}

/// One validated poll.
pub struct Search {
    pub player: String,
    pub name: String,
    pub format: Format,
    pub id: String,
    pub teammate: Option<Teammate>,
}

fn is_id(value: Option<&Value>) -> bool {
    value.and_then(Value::as_str).is_some_and(|id| !id.trim().is_empty() && js_length(id) <= MAX_ID_LENGTH)
}

fn is_named(value: Option<&Value>) -> bool {
    value.and_then(Value::as_str).is_some_and(|name| !name.trim().is_empty())
}

pub fn invalid_seek(body: &Value) -> Option<&'static str> {
    if !is_id(body.get("player")) {
        return Some("bad player");
    }
    if !is_named(body.get("name")) {
        return Some("no name");
    }
    let Some(format) = body.get("format").and_then(Value::as_str).and_then(Format::parse) else {
        return Some("bad format");
    };
    let search = body.get("search");
    if search.is_some() && !search.and_then(Value::as_str).is_some_and(|search| js_length(search) <= MAX_ID_LENGTH) {
        return Some("bad search");
    }
    if format == Format::Duo {
        if !is_id(body.get("teammate")) || body.get("teammate") == body.get("player") {
            return Some("bad teammate");
        }
        if !is_named(body.get("teammateName")) {
            return Some("no teammate name");
        }
    }
    None
}

pub fn invalid_follow(body: &Value) -> Option<&'static str> {
    if !is_id(body.get("player")) {
        return Some("bad player");
    }
    (!is_id(body.get("leader")) || body.get("leader") == body.get("player")).then_some("bad leader")
}

fn search_of(body: &Value) -> Search {
    let text = |key: &str| body.get(key).and_then(Value::as_str).unwrap_or_default();
    let format = Format::parse(text("format")).unwrap_or(Format::OneOnOne);
    let teammate = (format == Format::Duo).then(|| Teammate {
        player: text("teammate").into(),
        name: js_slice(text("teammateName").trim(), MAX_NAME_LENGTH),
    });
    Search {
        player: text("player").into(),
        name: js_slice(text("name").trim(), MAX_NAME_LENGTH),
        format,
        id: text("search").into(),
        teammate,
    }
}

/// `POST /v1/ranked/queue`. A body that is not JSON reads as `{}`.
pub async fn seek(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.0.unwrap_or_else(|| Value::Object(Default::default()));
    if let Some(problem) = invalid_seek(&body) {
        return Err(bad(problem));
    }
    let answer = app.queue.seek(&app.rooms, search_of(&body), millis(app.now()));
    app.metrics.set_queue(app.queue.len());
    ok(&answer)
}

/// `POST /v1/ranked/queue/follow`: a duo's second phone.
pub async fn follow(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.0.unwrap_or_else(|| Value::Object(Default::default()));
    if let Some(problem) = invalid_follow(&body) {
        return Err(bad(problem));
    }
    let player = body["player"].as_str().unwrap_or_default();
    let leader = body["leader"].as_str().unwrap_or_default();
    let mut line = app.queue.line.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    let answer = line.follow(player, leader, millis(app.now()));
    drop(line);
    ok(&answer)
}

/// `POST /v1/ranked/queue/leave`. Best effort: a phone that stops asking drops out anyway.
pub async fn leave(State(app): State<Shared>, body: Body) -> Reply {
    if let Some(player) = body.0.as_ref().and_then(|body| body.get("player")).and_then(Value::as_str) {
        app.queue.line.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).leave(player);
    }
    ok(&Done { ok: true })
}
