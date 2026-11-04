//! Which of a player's friends have Scopa open right now, kept in memory.
//!
//! A heartbeat, not a session: the app checks in about once a minute while it is in front, and
//! a player counts as here until a little over two beats have gone by. Being seen is mutual:
//! a player is shown to somebody only if their own last beat named that somebody, so an id
//! picked up elsewhere is answered with nothing, and `leave` takes a player off every list.
//!
//! The Worker kept this in two tables and rewrote them on every beat. Here a restart forgets
//! who is about, which a beat a minute puts right, and the player row is only touched when
//! its name changed or it has not been touched for five minutes, so `/v1/online` still counts.

use std::collections::HashMap;
use std::sync::Mutex;

use axum::extract::State;
use chrono::{DateTime, Duration, Utc};
use scopa_wire::ladder::{Done, Friend, Online, Presence as Answer};
use serde_json::Value;

use crate::body::{Body, display_name, js_length, player_of};
use crate::error::{Reply, bad, ok};
use crate::state::Shared;
use crate::time::iso;

/// How long a heartbeat keeps a player counted. The app beats every `BEAT_SECONDS`.
pub const WINDOW_SECONDS: i64 = 150;
pub const BEAT_SECONDS: u32 = 60;
/// Game Center friend lists are small. Anything past this is not a friend list.
pub const MAX_FRIENDS: usize = 200;
const MAX_ID_LENGTH: usize = 100;
/// The lobby adds a house figure of its own, so only real players are counted.
const ONLINE_WINDOW_MINUTES: i64 = 10;
/// A beat refreshes the player row at most this often.
const TOUCH_MINUTES: i64 = 5;

pub fn invalid_friends(friends: Option<&Value>) -> Option<&'static str> {
    let Some(friends) = friends.and_then(Value::as_array) else { return Some("bad friends") };
    if friends.len() > MAX_FRIENDS {
        return Some("too many friends");
    }
    let fine = |id: &Value| id.as_str().is_some_and(|id| !id.is_empty() && js_length(id) <= MAX_ID_LENGTH);
    (!friends.iter().all(fine)).then_some("bad friend id")
}

/// The list as a set: no repeats, in a fixed order, and never the player themselves.
pub fn friend_set(friends: &[&str], me: &str) -> Vec<String> {
    let mut set: Vec<String> = friends.iter().filter(|id| **id != me).map(|id| id.to_string()).collect();
    set.sort_unstable();
    set.dedup();
    set
}

struct Beat {
    name: String,
    seen: DateTime<Utc>,
    friends: Vec<String>,
}

#[derive(Default)]
pub struct Presence {
    beats: Mutex<HashMap<String, Beat>>,
}

impl Presence {
    /// Records a beat and answers with the friends here who named this player in return.
    pub fn beat(&self, me: &str, name: &str, friends: Vec<String>, now: DateTime<Utc>) -> Vec<Friend> {
        let mut beats = self.beats.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        let since = now - Duration::seconds(WINDOW_SECONDS);
        beats.retain(|_, beat| beat.seen >= since);
        let mut online: Vec<Friend> = friends
            .iter()
            .filter_map(|friend| beats.get(friend).map(|beat| (friend, beat)))
            .filter(|(_, beat)| beat.friends.binary_search_by(|id| id.as_str().cmp(me)).is_ok())
            .map(|(id, beat)| Friend { id: id.clone(), name: beat.name.clone() })
            .collect();
        online.sort_by(|a, b| a.id.cmp(&b.id));
        beats.insert(me.to_string(), Beat { name: name.to_string(), seen: now, friends });
        online
    }

    /// Off every list at once: the setting was turned off, or the player signed out.
    pub fn leave(&self, me: &str) {
        self.beats.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).remove(me);
    }

    pub fn len(&self) -> usize {
        self.beats.lock().map(|beats| beats.len()).unwrap_or(0)
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

pub async fn post(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let me = player_of(&body).ok_or_else(|| bad("no identity"))?;
    if let Some(problem) = invalid_friends(body.get("friends")) {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let name = display_name(&body["identity"]);
    let listed: Vec<&str> = body["friends"].as_array().into_iter().flatten().filter_map(Value::as_str).collect();
    let now = app.now();
    touch_player(&app, me, &name, now).await?;
    let online = app.presence.beat(me, &name, friend_set(&listed, me), now);
    ok(&Answer { online, every: BEAT_SECONDS })
}

/// The player row, refreshed only when it says something new.
async fn touch_player(app: &Shared, me: &str, name: &str, now: DateTime<Utc>) -> sqlx::Result<()> {
    sqlx::query(
        "INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, ?3, ?3)
         ON CONFLICT(id) DO UPDATE SET name = excluded.name, last_seen = excluded.last_seen
         WHERE players.name != excluded.name OR players.last_seen < ?4",
    )
    .bind(me)
    .bind(name)
    .bind(iso(now))
    .bind(iso(now - Duration::minutes(TOUCH_MINUTES)))
    .execute(&app.db)
    .await?;
    Ok(())
}

pub async fn leave(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let me = player_of(&body).ok_or_else(|| bad("no identity"))?;
    app.verify(&body).await?;
    app.presence.leave(me);
    ok(&Done { ok: true })
}

/// Players seen in the last ten minutes, by any signed call or beat.
pub async fn online(State(app): State<Shared>) -> Reply {
    let since = iso(app.now() - Duration::minutes(ONLINE_WINDOW_MINUTES));
    let (online,): (i64,) = sqlx::query_as("SELECT COUNT(*) AS n FROM players WHERE last_seen >= ?1")
        .bind(since)
        .fetch_one(&app.db)
        .await?;
    ok(&Online { online })
}
