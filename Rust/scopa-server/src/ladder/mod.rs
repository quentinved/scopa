//! Every non-room `/v1` route: the daily and weekly boards, ranked play and its boards, the
//! account, codes, gifts, the campaign and the wheel. Ported from `Server/src/index.ts` and
//! its modules route by route, SQL as it was, answers as they were.

pub mod account;
pub mod campaign;
pub mod codes;
pub mod coupons;
pub mod daily;
pub mod gifts;
pub mod granmaestro;
pub mod ranked;
pub mod ranking;
pub mod season;
pub mod weekly;
pub mod wheel;

use axum::http::HeaderMap;
use sqlx::SqliteConnection;

/// Rows on a board.
pub const LEADERBOARD_SIZE: i64 = 50;
/// Sent by every build that knows Gran Maestro. 1.4 and earlier send nothing.
pub const LADDER_HEADER: &str = "x-scopa-ladder";

/// Whether the caller is a build that knows Gran Maestro: `X-Scopa-Ladder: 2` or more.
pub fn knows_grand(headers: &HeaderMap) -> bool {
    let value = headers.get(LADDER_HEADER).and_then(|value| value.to_str().ok()).unwrap_or("0");
    value.trim().parse::<f64>().map(|level| level >= 2.0).unwrap_or(false)
}

/// `/^[0-9A-Fa-f-]{36}$/`: a game or gift id as the phone makes one.
pub fn is_uuid_shaped(text: &str) -> bool {
    text.len() == 36 && text.bytes().all(|byte| byte.is_ascii_hexdigit() || byte == b'-')
}

/// Where a rank falls among everyone who played, 100 for the top.
pub fn percentile(played: i64, rank: i64) -> i64 {
    let share = (played - rank) as f64 / (played - 1).max(1) as f64;
    (share * 100.0 + 0.5).floor() as i64
}

/// Creates the player row or refreshes its name and last_seen.
pub async fn upsert_player(conn: &mut SqliteConnection, id: &str, name: &str, now: &str) -> sqlx::Result<()> {
    sqlx::query(
        "INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, ?3, ?3)
         ON CONFLICT(id) DO UPDATE SET name = excluded.name, last_seen = excluded.last_seen",
    )
    .bind(id)
    .bind(name)
    .bind(now)
    .execute(conn)
    .await?;
    Ok(())
}
