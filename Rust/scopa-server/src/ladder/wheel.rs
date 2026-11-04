//! The day's wheel as everyone else turned it: who won what in the last day, friends first,
//! and how often the gran premio came up this week.
//!
//! Nothing is posted for this. A turn is paid into the purse under "wheel/<day>", and the
//! purse already travels to `ledger_entries`, so the prize is read back off the ledger: 2,500
//! denari is the jackpot, nothing at all a pack, a "wheel/<day>/item" beside it something off
//! the shelves, and any other amount that many denari.

use axum::extract::State;
use chrono::{DateTime, Duration, Utc};
use scopa_wire::ladder::{Prize, Strip, Turn};
use sqlx::SqlitePool;

use super::campaign::{invalid_lookup, lookup_of};
use crate::body::Body;
use crate::error::{Reply, bad, ok};
use crate::state::Shared;
use crate::time::iso_seconds;

/// Turns handed back. The sheet shows them all.
pub const STRIP_SIZE: usize = 10;
/// Mirrors DailyWheel.jackpotDenari.
pub const JACKPOT_DENARI: i64 = 2_500;
/// A turn's own day key, never a debug build's "wheel/<day>/debug/<uuid>".
const TURN_KEY: &str = "wheel/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]";

/// What a turn paid, from its grant and the item entry beside it, if any.
pub fn prize_of(amount: Option<f64>, item: Option<String>) -> Prize {
    if let Some(item) = item.filter(|item| !item.is_empty()) {
        return Prize::Item { item };
    }
    match amount {
        Some(amount) if amount == JACKPOT_DENARI as f64 => Prize::Jackpot,
        None => Prize::Pack,
        Some(amount) if amount == 0.0 || amount.is_nan() => Prize::Pack,
        Some(amount) => Prize::Denari { denari: amount as i64 },
    }
}

/// The turns since `since`, newest first. `added_at` bounds the scan to recent rows, with a
/// day's slack for a turn taken offline; the turn's own date keeps out old turns a device only
/// just synced.
fn turns_since(since: DateTime<Utc>) -> String {
    format!(
        "FROM ledger_entries g JOIN players p ON p.id = g.player_id
         LEFT JOIN ledger_entries i ON i.player_id = g.player_id AND i.key = g.key || '/item'
         WHERE g.added_at > '{}'
           AND g.key GLOB '{TURN_KEY}'
           AND json_extract(g.entry, '$.date') > '{}'",
        iso_seconds(since - Duration::days(1)),
        iso_seconds(since)
    )
}

const TURN: &str = "g.player_id AS id, p.name, CAST(json_extract(g.entry, '$.amount') AS REAL) AS amount,
  CAST(json_extract(i.entry, '$.reason.bought._0') AS TEXT) AS item, CAST(json_extract(g.entry, '$.date') AS TEXT) AS at";

type TurnRow = (String, String, Option<f64>, Option<String>, String);

pub async fn today(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    if let Some(problem) = invalid_lookup(&body, false) {
        return Err(bad(problem));
    }
    let (player, friends) = lookup_of(&body);
    ok(&wheel_strip(&app.db, player.as_deref(), friends, app.now()).await?)
}

/// The last day's turns, the reader left out: friends' first, then everyone's, newest first
/// within each.
pub async fn wheel_strip(
    db: &SqlitePool,
    player: Option<&str>,
    friends: Vec<String>,
    now: DateTime<Utc>,
) -> sqlx::Result<Strip> {
    let player = player.filter(|player| !player.is_empty());
    let mut known: Vec<String> = Vec::new();
    for id in friends.into_iter().filter(|id| Some(id.as_str()) != player) {
        if !known.contains(&id) {
            known.push(id);
        }
    }
    let since = turns_since(now - Duration::days(1));
    let ours_sql = format!(
        "SELECT {TURN} {since} AND g.player_id IN (SELECT value FROM json_each(?1)) ORDER BY at DESC LIMIT {STRIP_SIZE}"
    );
    let ours: Vec<TurnRow> =
        sqlx::query_as(&ours_sql).bind(serde_json::to_string(&known).unwrap_or_default()).fetch_all(db).await?;
    let others_sql = format!(
        "SELECT {TURN} {since} AND g.player_id NOT IN (SELECT value FROM json_each(?1)) ORDER BY at DESC LIMIT {STRIP_SIZE}"
    );
    let excluded: Vec<String> = known.iter().cloned().chain(player.map(String::from)).collect();
    let others: Vec<TurnRow> =
        sqlx::query_as(&others_sql).bind(serde_json::to_string(&excluded).unwrap_or_default()).fetch_all(db).await?;
    let week = turns_since(now - Duration::days(7));
    let jackpots_sql = format!("SELECT COUNT(*) AS n {week} AND json_extract(g.entry, '$.amount') = ?1");
    let (jackpots_this_week,): (i64,) = sqlx::query_as(&jackpots_sql).bind(JACKPOT_DENARI).fetch_one(db).await?;
    let turns = turns(ours, true).chain(turns(others, false)).take(STRIP_SIZE).collect();
    Ok(Strip { turns, jackpots_this_week })
}

fn turns(rows: Vec<TurnRow>, friend: bool) -> impl Iterator<Item = Turn> {
    rows.into_iter().map(move |(id, name, amount, item, at)| Turn {
        id,
        name,
        prize: prize_of(amount, item),
        at,
        friend,
    })
}
