//! The weekly challenge. Posted as the player plays, so unfinished weeks still show; the count
//! only climbs, so a second phone, an offline spell or a reinstall cannot walk it back.

use axum::extract::{Path, Query, State};
use scopa_wire::ladder::{WeeklyBoard, WeeklyPlace, WeeklyRow};
use serde_json::Value;
use sqlx::SqlitePool;

use super::daily::PlayerQuery;
use super::{LEADERBOARD_SIZE, upsert_player};
use crate::body::{Body, display_name, integer, player_of, shaped, text};
use crate::error::{Reply, bad, ok};
use crate::state::Shared;

/// "2026-W37", built by the app from the player's own calendar.
pub fn is_week(week: &str) -> bool {
    shaped(week, "9999-W99")
}

fn invalid(body: &Value) -> Option<&'static str> {
    if !text(body.get("week")).is_some_and(is_week) {
        return Some("bad week");
    }
    for field in ["count", "goal"] {
        if !integer(body.get(field)).is_some_and(|count| (0..=10_000).contains(&count)) {
            return Some("bad count");
        }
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
    let week = text(body.get("week")).unwrap_or_default();
    let (count, goal) = (integer(body.get("count")).unwrap_or(0), integer(body.get("goal")).unwrap_or(0));
    let finished = i64::from(goal > 0 && count >= goal);
    let now = app.stamp();
    let mut tx = app.db.begin().await?;
    upsert_player(&mut tx, player, &display_name(&body["identity"]), &now).await?;
    sqlx::query(
        "INSERT INTO weekly_results (week, player_id, count, goal, finished, first_at, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?6)
         ON CONFLICT(week, player_id) DO UPDATE SET
           count = MAX(weekly_results.count, excluded.count),
           goal = excluded.goal,
           finished = MAX(weekly_results.finished, excluded.finished),
           updated_at = CASE WHEN excluded.count > weekly_results.count
                             THEN excluded.updated_at ELSE weekly_results.updated_at END",
    )
    .bind(week)
    .bind(player)
    .bind(count)
    .bind(goal)
    .bind(finished)
    .bind(&now)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    ok(&standing(&app.db, week, player).await?)
}

pub async fn board(State(app): State<Shared>, Path(week): Path<String>, Query(query): Query<PlayerQuery>) -> Reply {
    if !is_week(&week) {
        return Err(bad("bad week"));
    }
    let top: Vec<(String, String, i64, i64, i64)> = sqlx::query_as(
        "SELECT r.player_id AS id, p.name, r.count, r.goal, r.finished
         FROM weekly_results r JOIN players p ON p.id = r.player_id
         WHERE r.week = ?1
         ORDER BY r.count DESC, r.finished DESC, r.updated_at ASC
         LIMIT ?2",
    )
    .bind(&week)
    .bind(LEADERBOARD_SIZE)
    .fetch_all(&app.db)
    .await?;
    // SQLite has no booleans: `finished` is sent as the flag the app reads, never as 0 or 1.
    let top = top
        .into_iter()
        .map(|(id, name, count, goal, finished)| WeeklyRow { id, name, count, goal, finished: finished == 1 })
        .collect();
    let you = match query.player() {
        Some(player) => Some(standing(&app.db, &week, player).await?),
        None => None,
    };
    ok(&WeeklyBoard { week, top, you })
}

/// One player's rank on a week, by the same ordering the board uses.
async fn standing(db: &SqlitePool, week: &str, player: &str) -> sqlx::Result<WeeklyPlace> {
    let mine: Option<(i64, i64, i64, String)> = sqlx::query_as(
        "SELECT count, goal, finished, updated_at FROM weekly_results WHERE week = ?1 AND player_id = ?2",
    )
    .bind(week)
    .bind(player)
    .fetch_optional(db)
    .await?;
    let (played,): (i64,) =
        sqlx::query_as("SELECT COUNT(*) AS n FROM weekly_results WHERE week = ?1").bind(week).fetch_one(db).await?;
    let Some((count, goal, finished, updated_at)) = mine else {
        return Ok(WeeklyPlace { week: week.into(), played, rank: None, count: 0, goal: 0, finished: false });
    };
    let (ahead,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) AS n FROM weekly_results
         WHERE week = ?1 AND (count > ?2 OR (count = ?2 AND updated_at < ?3))",
    )
    .bind(week)
    .bind(count)
    .bind(&updated_at)
    .fetch_one(db)
    .await?;
    Ok(WeeklyPlace { week: week.into(), played, rank: Some(ahead + 1), count, goal, finished: finished == 1 })
}
