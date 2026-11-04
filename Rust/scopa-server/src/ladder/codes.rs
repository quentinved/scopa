//! Friend codes: one per friend of the house, worth a gift to whoever enters it. A player uses
//! one code in their life, so the count behind a code is how many people that friend brought.
//!
//! A code is a name typed rather than read down the phone, so it is forgiven the way a name
//! is: case, spaces, dashes and accents do not matter, and "Loïc" is LOIC.

use axum::extract::State;
use scopa_wire::ladder::FriendGift;
use serde_json::{Value, json};
use unicode_normalization::UnicodeNormalization;
use unicode_normalization::char::is_combining_mark;

use crate::body::{Body, display_name, player_of};
use crate::error::{ApiError, Reply, answer, bad, ok, refuse};
use crate::state::Shared;

pub const MAX_CODE_LENGTH: usize = 24;
/// The pack tiers the app knows. Anything else is dropped rather than sent.
pub const PACKS: [&str; 6] = ["mazzetto", "bottega", "velluto", "reliquia", "scrigno", "forziere"];

/// Upper case, accents folded, letters and digits only. Empty when it could not be a code.
pub fn normalise_code(value: Option<&Value>) -> String {
    let Some(text) = value.and_then(Value::as_str) else { return String::new() };
    let folded: String = text.nfd().filter(|character| !is_combining_mark(*character)).collect();
    let code: String = folded.to_uppercase().chars().filter(|c| c.is_ascii_uppercase() || c.is_ascii_digit()).collect();
    if code.len() <= MAX_CODE_LENGTH { code } else { String::new() }
}

/// A whole, positive number of denari, or none.
pub fn denari_of(stored: f64) -> i64 {
    if stored.fract() == 0.0 && stored > 0.0 && stored < 9.0e15 { stored as i64 } else { 0 }
}

/// What the app is told to hand over: a known tier or none, and whole denari.
pub fn gift_of(owner: String, pack: Option<String>, denari: f64, fresh: bool) -> FriendGift {
    let pack = pack.filter(|pack| PACKS.contains(&pack.as_str()));
    FriendGift { owner, pack, denari: denari_of(denari), fresh }
}

/// A player's one friend code. `fresh` is true only the first time, which is the only time the
/// app pays; the same code again answers `fresh: false`, and somebody else's is a 409 naming
/// whose they used. A lost reply is therefore a gift lost rather than paid twice.
pub async fn redeem(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    let code = normalise_code(body.get("code"));
    if code.is_empty() {
        return Err(bad("bad code"));
    }
    app.verify(&body).await?;
    let player = player_of(&body).ok_or_else(|| ApiError::Internal("no gamePlayerID".into()))?;
    let row: Option<(String, Option<String>, f64)> =
        sqlx::query_as("SELECT owner, pack, CAST(denari AS REAL) FROM friend_codes WHERE code = ?1")
            .bind(&code)
            .fetch_optional(&app.db)
            .await?;
    let (owner, pack, denari) = row.ok_or_else(|| refuse(404, "unknown code"))?;
    let used = sqlx::query(
        "INSERT INTO friend_code_uses (player_id, code, player_name, used_at) VALUES (?1, ?2, ?3, ?4)
         ON CONFLICT(player_id) DO NOTHING",
    )
    .bind(player)
    .bind(&code)
    .bind(display_name(&body["identity"]))
    .bind(app.stamp())
    .execute(&app.db)
    .await?;
    if used.rows_affected() > 0 {
        return ok(&gift_of(owner, pack, denari, true));
    }
    let earlier: Option<(String, String)> = sqlx::query_as(
        "SELECT c.code, c.owner FROM friend_code_uses u JOIN friend_codes c ON c.code = u.code WHERE u.player_id = ?1",
    )
    .bind(player)
    .fetch_optional(&app.db)
    .await?;
    match earlier {
        Some((earlier, _)) if earlier == code => ok(&gift_of(owner, pack, denari, false)),
        other => Ok(answer(
            409,
            &json!({ "error": "already used", "owner": other.map(|(_, owner)| owner).unwrap_or_default() }),
        )),
    }
}
