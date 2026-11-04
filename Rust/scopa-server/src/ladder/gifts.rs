//! Cards given between friends: one spare out of one album and into another, a card a day.
//!
//! The phone names a gift with its own id before sending it, so a lost reply is answered the
//! same way the second time and the card leaves the sender's album once. The friend's phone
//! collects it, and it is marked collected only once that phone says it has it.

use axum::extract::State;
use chrono::{DateTime, Duration, Utc};
use scopa_wire::ladder::{Collected, GiftSent, GiftsOpen, WaitingGift};
use serde_json::{Value, json};
use sqlx::SqlitePool;

use super::daily::is_day;
use super::{is_uuid_shaped, upsert_player};
use crate::body::{Body, display_name, js_length, player_of};
use crate::error::{Reply, answer, bad, ok};
use crate::state::Shared;
use crate::time::{iso, parse_instant};

/// Cards one player may give in a day, by their own calendar.
pub const PER_DAY: i64 = 1;
/// Ids handed back as collected in one call.
pub const MAX_TAKEN: usize = 50;
/// Gifts handed over in one answer. The rest wait for the next.
pub const MAX_WAITING: i64 = 20;
/// The seven of coins is found, never given.
pub const SETTEBELLO: &str = "7d";

/// One gift as the phone sends it, its id in lower case.
pub struct Gift {
    pub id: String,
    pub to: String,
    pub card: String,
    pub day: String,
}

/// "7c": a rank from 1 to 10 and a suit's Italian initial, as the app writes a card.
fn is_card(card: &str) -> bool {
    let Some(suit) = card.chars().last() else { return false };
    let rank = &card[..card.len() - suit.len_utf8()];
    "dcsb".contains(suit)
        && (rank == "10" || (rank.len() == 1 && ('1'..='9').contains(&rank.chars().next().unwrap_or('0'))))
}

/// `/^.{1,100}$/`: no line breaks, a hundred UTF-16 units at most.
fn is_player_id(id: &str) -> bool {
    (1..=100).contains(&js_length(id)) && !id.contains(['\n', '\r', '\u{2028}', '\u{2029}'])
}

/// What is wrong with a gift as it arrives, or None.
pub fn invalid_gift(body: &Value) -> Option<&'static str> {
    if !(body.is_object() || body.is_array()) {
        return Some("bad gift");
    }
    let field = |key: &str| body.get(key).and_then(Value::as_str);
    if !field("id").is_some_and(is_uuid_shaped) {
        return Some("bad id");
    }
    if !field("to").is_some_and(is_player_id) {
        return Some("bad friend");
    }
    match field("card") {
        Some(card) if !is_card(card) => return Some("bad card"),
        None => return Some("bad card"),
        Some(SETTEBELLO) => return Some("not the settebello"),
        Some(_) => {}
    }
    (!field("day").is_some_and(is_day)).then_some("bad day")
}

pub fn gift_of(body: &Value) -> Gift {
    let field = |key: &str| body.get(key).and_then(Value::as_str).unwrap_or_default().to_string();
    Gift { id: field("id").to_lowercase(), to: field("to"), card: field("card"), day: field("day") }
}

/// Within a day and a half of the server's own date, as far apart as two time zones get.
pub fn is_near_today(day: &str, now: DateTime<Utc>) -> bool {
    parse_instant(&format!("{day}T12:00:00Z")).is_some_and(|asked| (asked - now).abs() <= Duration::hours(36))
}

/// What a list of collected ids is wrong with, or None. Missing is an empty list.
pub fn invalid_taken(taken: Option<&Value>) -> Option<&'static str> {
    match taken {
        None | Some(Value::Null) => None,
        Some(Value::Array(ids)) if ids.len() <= MAX_TAKEN => {
            (!ids.iter().all(|id| id.as_str().is_some_and(is_uuid_shaped))).then_some("bad taken")
        }
        Some(_) => Some("bad taken"),
    }
}

pub async fn open() -> Reply {
    ok(&GiftsOpen { open: true, per_day: PER_DAY })
}

pub async fn send(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    let problem = invalid_gift(&body).or_else(|| player_of(&body).is_none().then_some("no identity"));
    if let Some(problem) = problem {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let sender = player_of(&body).unwrap_or_default();
    let name = display_name(&body["identity"]);
    let mut conn = app.db.acquire().await?;
    upsert_player(&mut conn, sender, &name, &app.stamp()).await?;
    drop(conn);
    let (status, reply) = send_gift(&app.db, sender, &name, &gift_of(&body), app.now()).await?;
    Ok(answer(status, &reply))
}

// One statement, so two taps on two phones cannot both be today's gift.
const SEND: &str = "
  INSERT INTO card_gifts (id, sender_id, sender_name, recipient_id, card, day, sent_at)
  SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7
   WHERE NOT EXISTS (SELECT 1 FROM card_gifts WHERE sender_id = ?2 AND day = ?6)
  ON CONFLICT (id) DO NOTHING";

/// Sends one card, as (status, body). `fresh` is false for a gift already had, which the phone
/// takes as sent all the same: it is the answer the first try would have had.
pub async fn send_gift(
    db: &SqlitePool,
    sender: &str,
    name: &str,
    gift: &Gift,
    now: DateTime<Utc>,
) -> sqlx::Result<(u16, Value)> {
    if let Some(earlier) = sender_of(db, &gift.id).await? {
        return Ok(if earlier == sender { sent(gift, false) } else { (409, json!({ "error": "taken id" })) });
    }
    if gift.to == sender {
        return Ok((400, json!({ "error": "not to yourself" })));
    }
    if !is_near_today(&gift.day, now) {
        return Ok((400, json!({ "error": "bad day" })));
    }
    let friend: Option<(String,)> =
        sqlx::query_as("SELECT id FROM players WHERE id = ?1").bind(&gift.to).fetch_optional(db).await?;
    if friend.is_none() {
        return Ok((404, json!({ "error": "unknown player" })));
    }
    let written = sqlx::query(SEND)
        .bind(&gift.id)
        .bind(sender)
        .bind(name)
        .bind(&gift.to)
        .bind(&gift.card)
        .bind(&gift.day)
        .bind(iso(now))
        .execute(db)
        .await
        .map(|done| done.rows_affected())
        .unwrap_or(0);
    if written > 0 {
        return Ok(sent(gift, true));
    }
    // Nothing written: this same gift landed a moment ago, or today's went to somebody else.
    Ok(match sender_of(db, &gift.id).await?.as_deref() == Some(sender) {
        true => sent(gift, false),
        false => (429, json!({ "error": "one a day" })),
    })
}

pub async fn collect(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    let problem = invalid_taken(body.get("taken")).or_else(|| player_of(&body).is_none().then_some("no identity"));
    if let Some(problem) = problem {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let taken: Vec<&str> =
        body.get("taken").and_then(Value::as_array).into_iter().flatten().filter_map(Value::as_str).collect();
    ok(&collect_gifts(&app.db, player_of(&body).unwrap_or_default(), &taken, app.now()).await?)
}

/// Puts away what the phone says it has, then hands over what is still waiting, oldest first.
pub async fn collect_gifts(
    db: &SqlitePool,
    player: &str,
    taken: &[&str],
    now: DateTime<Utc>,
) -> sqlx::Result<Collected> {
    if !taken.is_empty() {
        sqlx::query(
            "UPDATE card_gifts SET collected_at = ?3
              WHERE recipient_id = ?1 AND collected_at IS NULL
                AND id IN (SELECT lower(value) FROM json_each(?2))",
        )
        .bind(player)
        .bind(serde_json::to_string(taken).unwrap_or_else(|_| "[]".into()))
        .bind(iso(now))
        .execute(db)
        .await?;
    }
    let waiting: Vec<(String, String, String, String)> = sqlx::query_as(
        "SELECT id, sender_name, card, sent_at FROM card_gifts
          WHERE recipient_id = ?1 AND collected_at IS NULL
          ORDER BY sent_at, id LIMIT ?2",
    )
    .bind(player)
    .bind(MAX_WAITING)
    .fetch_all(db)
    .await?;
    let gifts = waiting.into_iter().map(|(id, from, card, sent_at)| WaitingGift { id, from, card, sent_at }).collect();
    Ok(Collected { gifts })
}

async fn sender_of(db: &SqlitePool, id: &str) -> sqlx::Result<Option<String>> {
    let row: Option<(String,)> =
        sqlx::query_as("SELECT sender_id FROM card_gifts WHERE id = ?1").bind(id).fetch_optional(db).await?;
    Ok(row.map(|(sender,)| sender))
}

fn sent(gift: &Gift, fresh: bool) -> (u16, Value) {
    (200, serde_json::to_value(GiftSent { id: gift.id.clone(), card: gift.card.clone(), fresh }).unwrap_or_default())
}
