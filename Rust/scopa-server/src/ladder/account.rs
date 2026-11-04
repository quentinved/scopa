//! One player's account, kept so their phone and their iPad are the same account.
//!
//! Two things travel, kept apart because they merge by different rules. The profile is one
//! opaque JSON blob the server never reads inside: a write names the revision it was merged
//! from and is refused with 409 if that is no longer current, and the answer carries what the
//! app needs to merge again. The purse is a ledger of keyed entries, a union by key: a device
//! reads forward from the last `seq` it saw.

use axum::extract::State;
use scopa_wire::ladder::Account;
use serde_json::{Map, Value};
use sqlx::SqlitePool;

use super::upsert_player;
use crate::body::{Body, display_name, integer, js_length, json_length, player_of};
use crate::error::{ApiError, Reply, answer, bad, ok};
use crate::state::Shared;

/// Refused rather than stored. Generous: this is a card game's preferences, not a document.
pub const MAX_PROFILE_BYTES: usize = 64 * 1024;
/// Entries accepted in one write; a long spell offline comes back over several calls.
pub const MAX_LEDGER_BATCH: usize = 500;
/// Entries handed back in one read, for the same reason.
pub const MAX_LEDGER_PAGE: i64 = 500;
pub const MAX_ENTRY_BYTES: usize = 4 * 1024;

pub fn invalid_profile(profile: Option<&Value>) -> Option<&'static str> {
    match profile {
        None | Some(Value::Null) => None,
        Some(Value::Object(_)) if json_length(profile.unwrap_or(&Value::Null)) > MAX_PROFILE_BYTES => {
            Some("profile too large")
        }
        Some(Value::Object(_)) => None,
        Some(_) => Some("bad profile"),
    }
}

pub fn invalid_ledger(entries: Option<&Value>) -> Option<&'static str> {
    let entries = match entries {
        None | Some(Value::Null) => return None,
        Some(Value::Array(entries)) => entries,
        Some(_) => return Some("bad ledger"),
    };
    if entries.len() > MAX_LEDGER_BATCH {
        return Some("too many entries");
    }
    for row in entries {
        let key = row.get("key").and_then(Value::as_str);
        if !key.is_some_and(|key| !key.is_empty() && js_length(key) <= 200) {
            return Some("bad entry key");
        }
        match row.get("entry") {
            None => return Some("bad entry"),
            Some(entry) if json_length(entry) > MAX_ENTRY_BYTES => return Some("entry too large"),
            Some(_) => {}
        }
    }
    None
}

/// A cursor as it arrives: anything that is not a whole number starts from the beginning.
pub fn cursor(since: Option<&Value>) -> i64 {
    integer(since).filter(|since| *since >= 0).unwrap_or(0)
}

pub async fn read(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let player = player_of(&body).ok_or_else(|| bad("no identity"))?;
    app.verify(&body).await?;
    let mut conn = app.db.acquire().await?;
    upsert_player(&mut conn, player, &display_name(&body["identity"]), &app.stamp()).await?;
    drop(conn);
    ok(&account_of(&app.db, player, cursor(body.get("since"))).await?)
}

pub async fn write(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let player = player_of(&body).ok_or_else(|| bad("no identity"))?;
    let rev = integer(body.get("rev")).filter(|rev| *rev >= 0).ok_or_else(|| bad("bad rev"))?;
    if let Some(problem) = invalid_profile(body.get("profile")).or_else(|| invalid_ledger(body.get("ledger"))) {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let now = app.stamp();
    let mut conn = app.db.acquire().await?;
    upsert_player(&mut conn, player, &display_name(&body["identity"]), &now).await?;
    drop(conn);

    // The ledger goes first and on its own. It cannot conflict, so there is no reason for a
    // refused profile write to hold a player's denari back.
    if let Some(entries) = body.get("ledger").and_then(Value::as_array).filter(|entries| !entries.is_empty()) {
        append_ledger(&app.db, player, entries, &now).await?;
    }
    let since = cursor(body.get("since"));
    let profile = body.get("profile").filter(|profile| !profile.is_null());
    if let Some(profile) = profile
        && !store_profile(&app.db, player, rev, profile, &now).await?
    {
        // Another device wrote first. The answer carries everything needed to merge again.
        let mut stale = Map::from_iter([("error".to_string(), Value::from("stale"))]);
        if let Value::Object(account) = serde_json::to_value(account_of(&app.db, player, since).await?)? {
            stale.extend(account);
        }
        return Ok(answer(409, &stale));
    }
    ok(&account_of(&app.db, player, since).await?)
}

/// The account as a device needs it: the profile, its revision, and whatever the ledger has
/// gained since this device last read it.
async fn account_of(db: &SqlitePool, player: &str, since: i64) -> Result<Account, ApiError> {
    let row: Option<(i64, String)> = sqlx::query_as("SELECT rev, profile FROM profiles WHERE player_id = ?1")
        .bind(player)
        .fetch_optional(db)
        .await?;
    let rows: Vec<(i64, String)> =
        sqlx::query_as("SELECT seq, entry FROM ledger_entries WHERE player_id = ?1 AND seq > ?2 ORDER BY seq LIMIT ?3")
            .bind(player)
            .bind(since)
            .bind(MAX_LEDGER_PAGE)
            .fetch_all(db)
            .await?;
    let ledger = rows.iter().map(|(_, entry)| serde_json::from_str(entry)).collect::<Result<Vec<Value>, _>>()?;
    let (rev, profile) = match row {
        Some((rev, profile)) => (rev, serde_json::from_str(&profile)?),
        None => (0, Value::Null),
    };
    Ok(Account {
        rev,
        profile,
        ledger,
        since: rows.last().map(|(seq, _)| *seq).unwrap_or(since),
        more: rows.len() as i64 == MAX_LEDGER_PAGE,
    })
}

async fn append_ledger(db: &SqlitePool, player: &str, entries: &[Value], now: &str) -> Result<(), ApiError> {
    let mut tx = db.begin().await?;
    for row in entries {
        sqlx::query("INSERT OR IGNORE INTO ledger_entries (player_id, key, entry, added_at) VALUES (?1, ?2, ?3, ?4)")
            .bind(player)
            .bind(row["key"].as_str().unwrap_or_default())
            .bind(row["entry"].to_string())
            .bind(now)
            .execute(&mut *tx)
            .await?;
    }
    tx.commit().await?;
    Ok(())
}

/// Stores the profile if the revision it was built from is still current; false means
/// another device wrote in the meantime. Rev 0 only lands if there is nothing there yet.
async fn store_profile(db: &SqlitePool, player: &str, rev: i64, profile: &Value, now: &str) -> sqlx::Result<bool> {
    let blob = profile.to_string();
    let written = if rev == 0 {
        sqlx::query(
            "INSERT INTO profiles (player_id, rev, profile, updated_at) VALUES (?1, 1, ?2, ?3)
             ON CONFLICT(player_id) DO NOTHING",
        )
        .bind(player)
        .bind(blob)
        .bind(now)
        .execute(db)
        .await?
    } else {
        sqlx::query(
            "UPDATE profiles SET rev = rev + 1, profile = ?2, updated_at = ?3 WHERE player_id = ?1 AND rev = ?4",
        )
        .bind(player)
        .bind(blob)
        .bind(now)
        .bind(rev)
        .execute(db)
        .await?
    };
    Ok(written.rows_affected() > 0)
}
