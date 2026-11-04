//! The daily deal: everyone plays the same deck against the bot, and the board ranks the
//! margin. One result per player per day; a second post is ignored, not replaced.

use axum::extract::{Path, Query, State};
use scopa_wire::ladder::{DailyBoard, DailyPlace, DailyRow};
use serde::Deserialize;
use serde_json::Value;
use sqlx::SqlitePool;

use super::{LEADERBOARD_SIZE, percentile, upsert_player};
use crate::body::{Body, display_name, integer, player_of, shaped, text};
use crate::error::{Reply, bad, ok};
use crate::state::Shared;

pub fn is_day(day: &str) -> bool {
    shaped(day, "9999-99-99")
}

/// (id, name, margin, mine, theirs, scope, accuracy), as the board's query reads them.
type Row = (String, String, i64, i64, i64, i64, Option<i64>);

#[derive(Deserialize)]
pub struct PlayerQuery {
    pub player: Option<String>,
}

impl PlayerQuery {
    /// `searchParams.get("player")`, where an empty value counts as none.
    pub fn player(&self) -> Option<&str> {
        self.player.as_deref().filter(|player| !player.is_empty())
    }
}

fn invalid(body: &Value) -> Option<&'static str> {
    if !text(body.get("day")).is_some_and(is_day) {
        return Some("bad day");
    }
    for field in ["mine", "theirs", "scope"] {
        if !integer(body.get(field)).is_some_and(|score| (0..=40).contains(&score)) {
            return Some("bad score");
        }
    }
    let accuracy = body.get("accuracy").filter(|value| !value.is_null());
    if accuracy.is_some() && !integer(accuracy).is_some_and(|value| (0..=100).contains(&value)) {
        return Some("bad accuracy");
    }
    player_of(body).is_none().then_some("no identity")
}

pub async fn post(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.uncaught()?;
    if let Some(problem) = invalid(&body) {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let player = player_of(&body).unwrap_or_default();
    let day = text(body.get("day")).unwrap_or_default();
    let score = |field| integer(body.get(field)).unwrap_or(0);
    let now = app.stamp();
    let mut tx = app.db.begin().await?;
    upsert_player(&mut tx, player, &display_name(&body["identity"]), &now).await?;
    sqlx::query(
        "INSERT OR IGNORE INTO daily_results (day, player_id, margin, mine, theirs, scope, accuracy, played_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
    )
    .bind(day)
    .bind(player)
    .bind(score("mine") - score("theirs"))
    .bind(score("mine"))
    .bind(score("theirs"))
    .bind(score("scope"))
    .bind(integer(body.get("accuracy")))
    .bind(&now)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    ok(&standing(&app.db, day, player).await?)
}

pub async fn board(State(app): State<Shared>, Path(day): Path<String>, Query(query): Query<PlayerQuery>) -> Reply {
    if !is_day(&day) {
        return Err(bad("bad day"));
    }
    let top: Vec<Row> = sqlx::query_as(
        "SELECT r.player_id AS id, p.name, r.margin, r.mine, r.theirs, r.scope, r.accuracy
         FROM daily_results r JOIN players p ON p.id = r.player_id
         WHERE r.day = ?1
         ORDER BY r.margin DESC, r.accuracy DESC, r.played_at ASC
         LIMIT ?2",
    )
    .bind(&day)
    .bind(LEADERBOARD_SIZE)
    .fetch_all(&app.db)
    .await?;
    let top = top
        .into_iter()
        .map(|(id, name, margin, mine, theirs, scope, accuracy)| DailyRow {
            id,
            name,
            margin,
            mine,
            theirs,
            scope,
            accuracy,
        })
        .collect();
    let you = match query.player() {
        Some(player) => Some(standing(&app.db, &day, player).await?),
        None => None,
    };
    ok(&DailyBoard { day, top, you })
}

/// One player's rank on a day, among everyone who played it.
async fn standing(db: &SqlitePool, day: &str, player: &str) -> sqlx::Result<DailyPlace> {
    let mine: Option<(i64, Option<i64>, String)> =
        sqlx::query_as("SELECT margin, accuracy, played_at FROM daily_results WHERE day = ?1 AND player_id = ?2")
            .bind(day)
            .bind(player)
            .fetch_optional(db)
            .await?;
    let (total,): (i64,) =
        sqlx::query_as("SELECT COUNT(*) AS n FROM daily_results WHERE day = ?1").bind(day).fetch_one(db).await?;
    let Some((margin, accuracy, played_at)) = mine else {
        return Ok(DailyPlace { day: day.into(), played: total, rank: None, percentile: None });
    };
    let (ahead,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) AS n FROM daily_results
         WHERE day = ?1 AND (margin > ?2 OR (margin = ?2 AND COALESCE(accuracy, -1) > COALESCE(?3, -1))
            OR (margin = ?2 AND COALESCE(accuracy, -1) = COALESCE(?3, -1) AND played_at < ?4))",
    )
    .bind(day)
    .bind(margin)
    .bind(accuracy)
    .bind(&played_at)
    .fetch_one(db)
    .await?;
    let rank = ahead + 1;
    Ok(DailyPlace { day: day.into(), played: total, rank: Some(rank), percentile: Some(percentile(total, rank)) })
}
