//! Gran Maestro's board: where each Gran Maestro is placed this season, and its Campioni.
//!
//! Past Maestro I the ladder counts points with no top, so its last tier is a place rather
//! than a rung. Gran Maestri are ordered as the season's board orders everyone (rating, then
//! wins, then whoever got there first) and always head it, so a Gran Maestro's place there is
//! the same number as their place among Gran Maestri.

use std::collections::HashMap;

use scopa_wire::ladder::{BoardRow, Grand, SeasonPlace};
use sqlx::SqlitePool;

use super::ranking::{GRAND_FLOOR, is_campione, standing};

/// Gran Maestro's own board is longer than the season's: it is the whole point of the tier.
pub const GRAND_BOARD_SIZE: i64 = 100;

/// A Gran Maestro's points and place, or `None` below Gran Maestro.
pub fn grand_of(rating: i64, place: Option<i64>) -> Option<Grand> {
    if rating < GRAND_FLOOR {
        return None;
    }
    let points = rating - GRAND_FLOOR;
    Some(Grand { points, place, campione: is_campione(place, points) })
}

/// A board row as a build that knows Gran Maestro reads it: the standing past Maestro I, and
/// for a Gran Maestro its place and whether that place is a Campione's.
pub fn grand_row(id: String, name: String, rating: i64, games: i64, wins: i64, place: Option<i64>) -> BoardRow {
    let grand = grand_of(rating, place);
    BoardRow {
        id,
        name,
        rating,
        games,
        wins,
        standing: standing(rating, true),
        place: grand.as_ref().map(|grand| grand.place),
        campione: grand.map(|grand| grand.campione),
    }
}

/// (rating, wins, games, season, updated_at) of one player's row.
type Mine = (i64, i64, i64, String, String);

async fn mine(db: &SqlitePool, player: &str) -> sqlx::Result<Option<Mine>> {
    sqlx::query_as("SELECT rating, wins, games, season, updated_at FROM ratings WHERE player_id = ?1")
        .bind(player)
        .fetch_optional(db)
        .await
}

/// Where a row falls on this season's board: everyone ahead on rating, wins, then time.
pub async fn ahead_of(db: &SqlitePool, season: &str, rating: i64, wins: i64, updated_at: &str) -> sqlx::Result<i64> {
    let (ahead,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) AS n FROM ratings
         WHERE season = ?1 AND games > 0 AND (rating > ?2 OR (rating = ?2 AND wins > ?3)
            OR (rating = ?2 AND wins = ?3 AND updated_at < ?4))",
    )
    .bind(season)
    .bind(rating)
    .bind(wins)
    .bind(updated_at)
    .fetch_one(db)
    .await?;
    Ok(ahead)
}

/// One player's place among this season's Gran Maestri. None below Gran Maestro, and for a
/// Gran Maestro who has not played this season yet.
async fn place_of(db: &SqlitePool, season: &str, row: Option<Mine>) -> sqlx::Result<Option<i64>> {
    let Some((rating, wins, games, last, updated_at)) = row else { return Ok(None) };
    if last != season || games == 0 || rating < GRAND_FLOOR {
        return Ok(None);
    }
    Ok(Some(ahead_of(db, season, rating, wins, &updated_at).await? + 1))
}

/// Where a player stands in Gran Maestro now, for the rank answer.
pub async fn live_grand(db: &SqlitePool, season: &str, player: &str, rating: i64) -> sqlx::Result<Option<Grand>> {
    if rating < GRAND_FLOOR {
        return Ok(None);
    }
    Ok(grand_of(rating, place_of(db, season, mine(db, player).await?).await?))
}

/// Where a finished season left a Gran Maestro. Rollover is lazy, so that season's board is
/// the finishes stored so far and the rows nobody has rolled over yet. A finish does not keep
/// when its last game was, so a dead heat on rating and wins shares the place.
pub async fn finished_grand(
    db: &SqlitePool,
    player: &str,
    season: &str,
    rating: i64,
    games: i64,
    wins: i64,
) -> sqlx::Result<Option<Grand>> {
    if rating < GRAND_FLOOR {
        return Ok(None);
    }
    if games == 0 {
        return Ok(grand_of(rating, None));
    }
    let (ahead,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) AS n FROM (
           SELECT player_id, rating, wins FROM season_finishes WHERE season = ?1 AND games > 0
           UNION ALL
           SELECT player_id, rating, wins FROM ratings WHERE season = ?1 AND games > 0
         ) WHERE player_id != ?2 AND (rating > ?3 OR (rating = ?3 AND wins > ?4))",
    )
    .bind(season)
    .bind(player)
    .bind(rating)
    .bind(wins)
    .fetch_one(db)
    .await?;
    Ok(grand_of(rating, Some(ahead + 1)))
}

/// This season's Gran Maestri, best first, each with its place, and the reader's place.
pub async fn grand_board(
    db: &SqlitePool,
    season: &str,
    player: Option<&str>,
) -> sqlx::Result<(Vec<BoardRow>, Option<SeasonPlace>)> {
    let top: Vec<(String, String, i64, i64, i64)> = sqlx::query_as(
        "SELECT r.player_id AS id, p.name, r.rating, r.games, r.wins
         FROM ratings r JOIN players p ON p.id = r.player_id
         WHERE r.season = ?1 AND r.games > 0 AND r.rating >= ?2
         ORDER BY r.rating DESC, r.wins DESC, r.updated_at ASC
         LIMIT ?3",
    )
    .bind(season)
    .bind(GRAND_FLOOR)
    .bind(GRAND_BOARD_SIZE)
    .fetch_all(db)
    .await?;
    let rows = top
        .into_iter()
        .enumerate()
        .map(|(index, (id, name, rating, games, wins))| {
            grand_row(id, name, rating, games, wins, Some(index as i64 + 1))
        })
        .collect();
    let Some(player) = player else { return Ok((rows, None)) };
    let (played,): (i64,) =
        sqlx::query_as("SELECT COUNT(*) AS n FROM ratings WHERE season = ?1 AND games > 0 AND rating >= ?2")
            .bind(season)
            .bind(GRAND_FLOOR)
            .fetch_one(db)
            .await?;
    let rank = place_of(db, season, mine(db, player).await?).await?;
    Ok((rows, Some(SeasonPlace { season: season.into(), played, rank, percentile: None })))
}

/// The places of the Gran Maestri among these ids, for a board not ordered like theirs.
pub async fn grand_places(db: &SqlitePool, season: &str, ids: &[String]) -> sqlx::Result<HashMap<String, i64>> {
    let placed: Vec<(String, i64)> = sqlx::query_as(
        "SELECT id, place FROM (
           SELECT player_id AS id, ROW_NUMBER() OVER (ORDER BY rating DESC, wins DESC, updated_at ASC) AS place
           FROM ratings WHERE season = ?1 AND games > 0 AND rating >= ?2
         ) WHERE id IN (SELECT value FROM json_each(?3))",
    )
    .bind(season)
    .bind(GRAND_FLOOR)
    .bind(serde_json::to_string(ids).unwrap_or_else(|_| "[]".into()))
    .fetch_all(db)
    .await?;
    Ok(placed.into_iter().collect())
}
