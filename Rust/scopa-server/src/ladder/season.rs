//! The season's board: everyone who has played ranked this season, highest rating first; the
//! same among one player's friends; and `tier=grand`, Gran Maestro's own.

use axum::extract::{Query, State};
use axum::http::HeaderMap;
use scopa_wire::ladder::{BoardRow, SeasonBoard, SeasonPlace};
use serde::Deserialize;
use serde_json::Value;
use sqlx::SqlitePool;

use super::granmaestro::{ahead_of, grand_board, grand_places, grand_row};
use super::ranking::standing;
use super::{LEADERBOARD_SIZE, knows_grand, percentile};
use crate::body::Body;
use crate::error::{Reply, bad, ok};
use crate::presence::invalid_friends;
use crate::state::Shared;
use crate::time::{season_end, season_of};

#[derive(Deserialize)]
pub struct BoardQuery {
    player: Option<String>,
    tier: Option<String>,
}

type Row = (String, String, i64, i64, i64);

fn legacy_row((id, name, rating, games, wins): Row) -> BoardRow {
    BoardRow { id, name, rating, games, wins, standing: standing(rating, false), place: None, campione: None }
}

/// A row still carrying last season is left off rather than rolled over here: its owner has
/// not played since the reset, which leaves them on no games anyway.
pub async fn board(State(app): State<Shared>, headers: HeaderMap, Query(query): Query<BoardQuery>) -> Reply {
    let season = season_of(app.now());
    let player = query.player.as_deref().filter(|player| !player.is_empty());
    let season_ends_at = season_end(&season);
    if query.tier.as_deref() == Some("grand") {
        let (top, you) = grand_board(&app.db, &season, player).await?;
        return ok(&SeasonBoard { season, season_ends_at, top, you });
    }
    let top: Vec<Row> = sqlx::query_as(
        "SELECT r.player_id AS id, p.name, r.rating, r.games, r.wins
         FROM ratings r JOIN players p ON p.id = r.player_id
         WHERE r.season = ?1 AND r.games > 0
         ORDER BY r.rating DESC, r.wins DESC, r.updated_at ASC
         LIMIT ?2",
    )
    .bind(&season)
    .bind(LEADERBOARD_SIZE)
    .fetch_all(&app.db)
    .await?;
    // Gran Maestri head this board in their own order, so their place on it is theirs there too.
    let grand = knows_grand(&headers);
    let top = top
        .into_iter()
        .enumerate()
        .map(|(index, (id, name, rating, games, wins))| match grand {
            true => grand_row(id, name, rating, games, wins, Some(index as i64 + 1)),
            false => legacy_row((id, name, rating, games, wins)),
        })
        .collect();
    let you = match player {
        Some(player) => Some(season_standing(&app.db, &season, player).await?),
        None => None,
    };
    ok(&SeasonBoard { season, season_ends_at, top, you })
}

/// One player's place this season, by the same ordering the board uses.
async fn season_standing(db: &SqlitePool, season: &str, player: &str) -> sqlx::Result<SeasonPlace> {
    let (played,): (i64,) = sqlx::query_as("SELECT COUNT(*) AS n FROM ratings WHERE season = ?1 AND games > 0")
        .bind(season)
        .fetch_one(db)
        .await?;
    let mine: Option<(i64, i64, i64, String, String)> =
        sqlx::query_as("SELECT rating, wins, games, season, updated_at FROM ratings WHERE player_id = ?1")
            .bind(player)
            .fetch_optional(db)
            .await?;
    let place = |rank: Option<i64>| SeasonPlace {
        season: season.into(),
        played,
        rank,
        percentile: rank.map(|rank| percentile(played, rank)),
    };
    match mine {
        Some((rating, wins, games, last, updated_at)) if last == season && games != 0 => {
            Ok(place(Some(ahead_of(db, season, rating, wins, &updated_at).await? + 1)))
        }
        _ => Ok(place(None)),
    }
}

/// The season's board among one player's friends, with the player on it too. The phone sends
/// the ids Game Center gave it; the server keeps nobody's friend list to read them from.
pub async fn friends(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let player = body.get("player").filter(|player| !player.is_null());
    let problem = invalid_friends(body.get("friends")).or_else(|| {
        player.and_then(|player| invalid_friends(Some(&Value::from(vec![player.clone()])))).map(|_| "bad player")
    });
    if let Some(problem) = problem {
        return Err(bad(problem));
    }
    let player = player.and_then(Value::as_str).filter(|player| !player.is_empty());
    let mut ids: Vec<String> = Vec::new();
    for id in body["friends"].as_array().into_iter().flatten().filter_map(Value::as_str).chain(player) {
        if !ids.iter().any(|known| known == id) {
            ids.push(id.to_string());
        }
    }
    let season = season_of(app.now());
    let top: Vec<Row> = sqlx::query_as(
        "SELECT r.player_id AS id, p.name, r.rating, r.games, r.wins
         FROM ratings r JOIN players p ON p.id = r.player_id
         WHERE r.season = ?1 AND r.games > 0 AND r.player_id IN (SELECT value FROM json_each(?2))
         ORDER BY r.rating DESC, r.wins DESC, r.updated_at ASC",
    )
    .bind(&season)
    .bind(serde_json::to_string(&ids)?)
    .fetch_all(&app.db)
    .await?;
    // A friend's place in Gran Maestro is the whole season's, not their place among friends.
    let places = if knows_grand(&headers) { Some(grand_places(&app.db, &season, &ids).await?) } else { None };
    let top: Vec<BoardRow> = top
        .into_iter()
        .map(|(id, name, rating, games, wins)| match &places {
            Some(places) => {
                let place = places.get(&id).copied();
                grand_row(id, name, rating, games, wins, place)
            }
            None => legacy_row((id, name, rating, games, wins)),
        })
        .collect();
    let at = player.and_then(|player| top.iter().position(|row| row.id == player));
    let you = player.map(|_| SeasonPlace {
        season: season.clone(),
        played: top.len() as i64,
        rank: at.map(|at| at as i64 + 1),
        percentile: None,
    });
    ok(&SeasonBoard { season_ends_at: season_end(&season), season, top, you })
}
