//! Coupons: a code the house hands out, worth a reward to every player who enters it, once
//! each. A reward is any mix of denari, packs left waiting in the album, and things off the
//! shop's shelves by catalogue id; the server checks their shape, the app their meaning.

use axum::extract::State;
use chrono::{DateTime, Utc};
use scopa_wire::ladder::Reward;
use serde_json::{Map, Value, json};
use sqlx::SqlitePool;

use super::codes::{PACKS, denari_of, normalise_code};
use crate::body::{Body, display_name, js_length, player_of};
use crate::error::{ApiError, Reply, answer, bad};
use crate::state::Shared;
use crate::time::{iso, parse_instant};

/// More than this is a typo in the script rather than a gift.
pub const MAX_PACKS: usize = 10;
pub const MAX_ITEMS: usize = 10;
pub const MAX_DEVICE_LENGTH: usize = 64;
/// "felt.notte": a shelf the shop sells from, a dot, and a name.
const SHELVES: [&str; 13] = [
    "deck",
    "skin",
    "felt",
    "tapis",
    "mark",
    "cornice",
    "back",
    "companion",
    "livery",
    "flourish",
    "cheer",
    "reactions",
    "song",
];

/// A coupon as stored. `denari` is read as a number, whatever was written.
#[derive(Clone, Debug, sqlx::FromRow)]
pub struct Coupon {
    pub code: String,
    pub denari: f64,
    pub packs: Option<String>,
    pub items: Option<String>,
    pub max_uses: Option<i64>,
    pub expires_at: Option<String>,
    pub disabled_at: Option<String>,
}

/// Whoever is asking, and the phone they ask from as it names itself.
pub struct Redeemer {
    pub id: String,
    pub name: String,
    pub device: Option<String>,
}

fn is_item(item: &str) -> bool {
    let Some((shelf, name)) = item.split_once('.') else { return false };
    SHELVES.contains(&shelf) && !name.is_empty() && name.bytes().all(|byte| byte.is_ascii_alphanumeric())
}

fn list(value: Option<&str>) -> impl Iterator<Item = String> + '_ {
    value.unwrap_or("").split(',').map(str::trim).filter(|part| !part.is_empty()).map(String::from)
}

/// Only what the app knows how to hand over: known tiers, well-formed ids, whole denari.
pub fn reward_of(coupon: &Coupon) -> Reward {
    let packs = list(coupon.packs.as_deref()).filter(|pack| PACKS.contains(&pack.as_str())).take(MAX_PACKS).collect();
    let mut items: Vec<String> = Vec::new();
    for item in list(coupon.items.as_deref()).filter(|item| is_item(item)) {
        if !items.contains(&item) {
            items.push(item);
        }
    }
    items.truncate(MAX_ITEMS);
    Reward { code: coupon.code.clone(), denari: denari_of(coupon.denari), packs, items }
}

/// Past its last instant, or taken off by hand. Both are over, and say so the same way.
pub fn is_over(coupon: &Coupon, now: DateTime<Utc>) -> bool {
    if coupon.disabled_at.as_deref().is_some_and(|at| !at.is_empty()) {
        return true;
    }
    match coupon.expires_at.as_deref().filter(|at| !at.is_empty()) {
        None => false,
        Some(last) => parse_instant(last).is_none_or(|last| now > last),
    }
}

/// A device id as it arrives: a short string, or nothing.
pub fn device_of(value: Option<&Value>) -> Option<String> {
    let device = value?.as_str()?;
    (!device.is_empty() && js_length(device) <= MAX_DEVICE_LENGTH).then(|| device.to_string())
}

pub async fn redeem(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let code = normalise_code(body.get("code"));
    if code.is_empty() {
        return Err(bad("bad code"));
    }
    let id = player_of(&body).ok_or_else(|| bad("no identity"))?.to_string();
    app.verify(&body).await?;
    let player = Redeemer { id, name: display_name(&body["identity"]), device: device_of(body.get("device")) };
    let (status, reply) = redeem_coupon(&app.db, &code, &player, app.now()).await?;
    Ok(answer(status, &reply))
}

// One statement, so the last use of a capped coupon cannot go to two people at once.
const TAKE: &str = "
  INSERT INTO coupon_uses (code, player_id, player_name, device, used_at)
  SELECT c.code, ?2, ?3, ?4, ?5 FROM coupons c
   WHERE c.code = ?1
     AND (c.max_uses IS NULL OR (SELECT COUNT(*) FROM coupon_uses u WHERE u.code = c.code) < c.max_uses)
  ON CONFLICT (code, player_id) DO NOTHING";

/// Takes one use of a coupon for a player, as (status, body). Already taken is answered before
/// over or used up: what the player did themselves is the thing worth telling them.
pub async fn redeem_coupon(
    db: &SqlitePool,
    code: &str,
    player: &Redeemer,
    now: DateTime<Utc>,
) -> Result<(u16, Value), ApiError> {
    let coupon: Option<Coupon> = sqlx::query_as(
        "SELECT code, CAST(denari AS REAL) AS denari, packs, items, max_uses, expires_at, disabled_at FROM coupons WHERE code = ?1",
    )
    .bind(code)
    .fetch_optional(db)
    .await?;
    let Some(coupon) = coupon else { return Ok((404, json!({ "error": "unknown code" }))) };
    if let Some(device) = device_that_took(db, code, &player.id).await? {
        return Ok(already_taken(&coupon, device, player));
    }
    if is_over(&coupon, now) {
        return Ok((410, json!({ "error": "expired" })));
    }
    let taken = sqlx::query(TAKE)
        .bind(code)
        .bind(&player.id)
        .bind(&player.name)
        .bind(&player.device)
        .bind(iso(now))
        .execute(db)
        .await?;
    if taken.rows_affected() > 0 {
        return Ok((200, serde_json::to_value(reward_of(&coupon))?));
    }
    // Nothing written: the last use went a moment ago, or this player's other tap got there first.
    match device_that_took(db, code, &player.id).await? {
        Some(device) => Ok(already_taken(&coupon, device, player)),
        None => Ok((410, json!({ "error": "used up" }))),
    }
}

/// None when this player has not taken the coupon; the device they took it on if so.
async fn device_that_took(db: &SqlitePool, code: &str, player: &str) -> sqlx::Result<Option<Option<String>>> {
    let row: Option<(Option<String>,)> =
        sqlx::query_as("SELECT device FROM coupon_uses WHERE code = ?1 AND player_id = ?2")
            .bind(code)
            .bind(player)
            .fetch_optional(db)
            .await?;
    Ok(row.map(|(device,)| device))
}

/// The reward rides along only to the phone that took it, which may never have heard the
/// first answer; its purse is keyed on the coupon, so a second payment there is nothing.
fn already_taken(coupon: &Coupon, device: Option<String>, player: &Redeemer) -> (u16, Value) {
    let again = device.is_some() && device == player.device;
    let mut body = Map::from_iter([("error".to_string(), Value::from("already redeemed"))]);
    match again {
        true => {
            if let Ok(Value::Object(reward)) = serde_json::to_value(reward_of(coupon)) {
                body.extend(reward);
            }
        }
        false => {
            body.insert("code".into(), Value::from(coupon.code.clone()));
        }
    }
    (409, Value::Object(body))
}
