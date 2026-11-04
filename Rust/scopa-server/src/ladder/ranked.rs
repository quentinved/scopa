//! Ranked play as phones report it: games between people settled once two reports agree (or
//! one has stood alone ten minutes), games against the house taken on trust and rationed,
//! a run kept for an ad, seasons rolled over lazily, and the rank answer every route returns.

use std::collections::HashMap;

use axum::extract::{Path, State};
use axum::http::HeaderMap;
use chrono::Duration;
use scopa_wire::ladder::{Finish, House, KeepableRun, Rank};
use serde_json::{Map, Value};
use sqlx::{SqliteConnection, SqliteExecutor, SqlitePool};

use super::granmaestro::{finished_grand, live_grand};
use super::ranking::{self, HOUSE_GAMES_PER_DAY, KEEPABLE_RUN};
use super::{is_uuid_shaped, knows_grand, upsert_player};
use crate::body::{Body, display_name, player_of, shaped, text};
use crate::error::{ApiError, Reply, bad, ok};
use crate::state::{App, Shared};
use crate::time::{day, iso, parse_instant, season_end, season_of};

/// A lone report settles a game once it has stood this long.
const LONE_REPORT_AGE_MINUTES: i64 = 10;

/// A player's rating as it stands: (rating, floor, streak), all 0 for nobody.
pub async fn current_rating(db: &mut SqliteConnection, player: &str) -> sqlx::Result<(i64, i64, i64)> {
    let row: Option<(i64, i64, i64)> = sqlx::query_as("SELECT rating, floor, streak FROM ratings WHERE player_id = ?1")
        .bind(player)
        .fetch_optional(db)
        .await?;
    Ok(row.unwrap_or_default())
}

/// One game into a player's rating. `streak` is the run *after* this game.
///
/// A run of KEEPABLE_RUN or more that this game ends is left to keep under `game_id`, unless it
/// was kept once already; any other game closes what the last one left. Every SET reads the
/// row as it stood before, so `streak` there is the run this game ended.
pub struct Rated<'a> {
    pub player: &'a str,
    pub rating: i64,
    pub floor: i64,
    pub won: bool,
    pub now: &'a str,
    pub season: &'a str,
    pub streak: i64,
    pub game_id: &'a str,
}

pub async fn upsert_rating(db: &mut SqliteConnection, rated: Rated<'_>) -> sqlx::Result<()> {
    let sql = format!(
        "INSERT INTO ratings (player_id, rating, floor, games, wins, season, streak, updated_at) VALUES (?1, ?2, ?3, 1, ?4, ?6, ?7, ?5)
         ON CONFLICT(player_id) DO UPDATE SET rating = ?2, floor = ?3, games = games + 1, wins = wins + ?4, season = ?6, streak = ?7, updated_at = ?5,
           broken_run = CASE WHEN ?7 = 0 AND streak >= {KEEPABLE_RUN} AND run_kept = 0 THEN streak ELSE 0 END,
           broken_game = CASE WHEN ?7 = 0 AND streak >= {KEEPABLE_RUN} AND run_kept = 0 THEN ?8 ELSE NULL END,
           run_kept = CASE WHEN ?7 = 0 THEN 0 ELSE run_kept END"
    );
    sqlx::query(&sql)
        .bind(rated.player)
        .bind(rated.rating)
        .bind(rated.floor)
        .bind(i64::from(rated.won))
        .bind(rated.now)
        .bind(rated.season)
        .bind(rated.streak)
        .bind(rated.game_id)
        .execute(db)
        .await?;
    Ok(())
}

// MARK: Reports from people

/// The winning side as stored: sorted ids joined with "+", so two phones reporting the same
/// game write the same string. None when the winners are not a side of this table.
fn winner_key(body: &Value, players: &[String]) -> Option<String> {
    let listed = body.get("winnerIDs").and_then(Value::as_array).filter(|ids| !ids.is_empty());
    let named: Vec<Option<&str>> = match listed {
        Some(ids) => ids.iter().map(Value::as_str).collect(),
        None => vec![text(body.get("winnerID"))],
    };
    let mut winners: Vec<&str> = named.into_iter().collect::<Option<Vec<_>>>()?;
    winners.sort_unstable();
    winners.dedup();
    let at_table = winners.iter().all(|id| players.iter().any(|player| player == id));
    (!winners.is_empty() && winners.len() < players.len() && at_table).then(|| winners.join("+"))
}

fn players_of(body: &Value) -> Option<Vec<String>> {
    let list = body.get("players")?.as_array().filter(|list| (2..=4).contains(&list.len()))?;
    list.iter().map(|id| id.as_str().map(String::from)).collect()
}

pub async fn post_ranked(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let game_id = text(body.get("gameID")).filter(|id| is_uuid_shaped(id)).ok_or_else(|| bad("bad game id"))?;
    let players = players_of(&body).ok_or_else(|| bad("bad players"))?;
    let winners = winner_key(&body, &players).ok_or_else(|| bad("winner not at the table"))?;
    let reporter = player_of(&body).filter(|id| players.iter().any(|player| player == id));
    let reporter = reporter.ok_or_else(|| bad("reporter not at the table"))?;
    app.verify(&body).await?;

    let now = app.stamp();
    let mut sorted = players.clone();
    sorted.sort_unstable();
    sorted.dedup();
    let mut tx = app.db.begin().await?;
    upsert_player(&mut tx, reporter, &display_name(&body["identity"]), &now).await?;
    sqlx::query(
        "INSERT OR IGNORE INTO ranked_reports (game_id, reporter_id, players, winner_id, reported_at) VALUES (?1, ?2, ?3, ?4, ?5)",
    )
    .bind(game_id)
    .bind(reporter)
    .bind(serde_json::to_string(&sorted)?)
    .bind(&winners)
    .bind(&now)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    settle_game(&app, game_id).await?;
    ok(&rank_of(&app, reporter, knows_grand(&headers)).await?)
}

struct Story {
    count: usize,
    players: Vec<String>,
    winner: String,
    first: String,
}

async fn game_applied(db: impl SqliteExecutor<'_>, game_id: &str) -> sqlx::Result<bool> {
    let done: Option<(i64,)> =
        sqlx::query_as("SELECT 1 FROM ranked_games WHERE game_id = ?1").bind(game_id).fetch_optional(db).await?;
    Ok(done.is_some())
}

/// Applies a game once its reports agree, or once a lone report has stood long enough.
async fn settle_game(app: &App, game_id: &str) -> Result<(), ApiError> {
    if game_applied(&app.db, game_id).await? {
        return Ok(());
    }
    let reports: Vec<(String, String, String, String)> =
        sqlx::query_as("SELECT reporter_id, players, winner_id, reported_at FROM ranked_reports WHERE game_id = ?1")
            .bind(game_id)
            .fetch_all(&app.db)
            .await?;
    if let Some(story) = settled_story(app, reports)? {
        apply_story(app, game_id, story).await?;
    }
    Ok(())
}

/// The agreed result: two matching reports settle it at once, one settles it after
/// LONE_REPORT_AGE_MINUTES, and a tie settles nothing.
fn settled_story(app: &App, reports: Vec<(String, String, String, String)>) -> Result<Option<Story>, ApiError> {
    let mut stories: Vec<(String, Story)> = Vec::new();
    for (_, players, winner, reported_at) in reports {
        let key = format!("{players}|{winner}");
        match stories.iter_mut().find(|(known, _)| *known == key) {
            Some((_, story)) => {
                story.count += 1;
                if reported_at < story.first {
                    story.first = reported_at;
                }
            }
            None => {
                let players = serde_json::from_str(&players)?;
                stories.push((key, Story { count: 1, players, winner, first: reported_at }));
            }
        }
    }
    // The first story with the most reports, as a stable sort leaves it.
    let Some(best) = (0..stories.len()).max_by(|a, b| stories[*a].1.count.cmp(&stories[*b].1.count).then(b.cmp(a)))
    else {
        return Ok(None);
    };
    let count = stories[best].1.count;
    let first = parse_instant(&stories[best].1.first);
    let stood_alone = first.is_some_and(|at| app.now() - at > Duration::minutes(LONE_REPORT_AGE_MINUTES));
    let contested = stories.iter().enumerate().any(|(index, (_, story))| index != best && story.count >= count);
    if (count < 2 && !stood_alone) || contested {
        return Ok(None);
    }
    Ok(Some(stories.swap_remove(best).1))
}

async fn apply_story(app: &App, game_id: &str, story: Story) -> Result<(), ApiError> {
    let now = app.stamp();
    let season = season_of(app.now());
    // Everyone moves into this season first, so the game lands on this season's rating.
    for player in &story.players {
        rollover(app, player).await?;
    }
    // Read and written under one write lock, so two reports arriving together apply it once.
    let mut tx = app.db.begin_with("BEGIN IMMEDIATE").await?;
    if game_applied(&mut *tx, game_id).await? {
        return Ok(());
    }
    let mut ratings = Vec::new();
    for player in &story.players {
        ratings.push((player.clone(), current_rating(&mut tx, player).await?));
    }
    let winners: Vec<&str> = story.winner.split('+').collect();
    let won = |player: &str| winners.contains(&player);
    let winning: Vec<i64> = ratings.iter().filter(|(id, _)| won(id)).map(|(_, (rating, _, _))| *rating).collect();
    let winner_rating = if winning.is_empty() {
        0
    } else {
        (winning.iter().sum::<i64>() as f64 / winning.len() as f64 + 0.5).floor() as i64
    };

    let mut changes = Map::new();
    for (player, (rating, floor, streak)) in &ratings {
        let mine = won(player);
        let others: Vec<i64> = ratings
            .iter()
            .filter(|(id, _)| id != player && won(id) != mine)
            .map(|(_, (rating, _, _))| *rating)
            .collect();
        let delta = ranking::change(*rating, &others, mine, Some(winner_rating), *streak);
        let (next, next_floor) = ranking::apply(delta, *rating, *floor);
        changes.insert(player.clone(), Value::from(next - rating));
        let streak = ranking::streak_after(mine, *streak);
        let rated =
            Rated { player, rating: next, floor: next_floor, won: mine, now: &now, season: &season, streak, game_id };
        upsert_rating(&mut tx, rated).await?;
    }
    sqlx::query("INSERT OR IGNORE INTO ranked_games (game_id, applied_at, changes) VALUES (?1, ?2, ?3)")
        .bind(game_id)
        .bind(&now)
        .bind(Value::Object(changes).to_string())
        .execute(&mut *tx)
        .await?;
    tx.commit().await?;
    Ok(())
}

// MARK: The house

/// A ranked game against the house, reported by one phone and taken on trust, priced by
/// `house_stakes`, and only the first HOUSE_GAMES_PER_DAY of a day count.
pub async fn post_house(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let game_id = text(body.get("gameID")).filter(|id| is_uuid_shaped(id)).ok_or_else(|| bad("bad game id"))?;
    let won = body.get("won").and_then(Value::as_bool).ok_or_else(|| bad("bad result"))?;
    app.verify(&body).await?;
    let player = player_of(&body).ok_or_else(|| ApiError::Internal("no gamePlayerID".into()))?;
    let mut conn = app.db.acquire().await?;
    upsert_player(&mut conn, player, &display_name(&body["identity"]), &app.stamp()).await?;
    drop(conn);
    apply_house_game(&app, game_id, player, won).await?;
    ok(&rank_of(&app, player, knows_grand(&headers)).await?)
}

/// Checked per player, not per game: both friends in a duo report one game id and each is
/// paid once.
async fn house_game_applied(db: impl SqliteExecutor<'_>, game_id: &str, player: &str) -> Result<bool, ApiError> {
    let applied: Option<(String,)> =
        sqlx::query_as("SELECT changes FROM ranked_games WHERE game_id = ?1").bind(game_id).fetch_optional(db).await?;
    let Some((changes,)) = applied else { return Ok(false) };
    let changes: Value = serde_json::from_str(&changes)?;
    Ok(changes.get(player).is_some())
}

async fn apply_house_game(app: &App, game_id: &str, player: &str, won: bool) -> Result<(), ApiError> {
    let now = app.now();
    let (stamp, today) = (iso(now), day(now));
    rollover(app, player).await?;
    // The check and the write under one write lock, so a retried report is paid once.
    let mut tx = app.db.begin_with("BEGIN IMMEDIATE").await?;
    if house_game_applied(&mut *tx, game_id, player).await? {
        return Ok(());
    }
    let counted = house_games_on(&mut *tx, &today, player).await?;
    let (rating, floor, streak) = current_rating(&mut tx, player).await?;
    // Past the day's allowance the game still counts as played but moves nothing, the run included.
    let spent = counted >= HOUSE_GAMES_PER_DAY;
    let delta = if spent { 0 } else { ranking::house_change(won, streak, rating) };
    let (next, next_floor) = ranking::apply(delta, rating, floor);
    let streak = if spent { streak } else { ranking::streak_after(won, streak) };
    let season = season_of(now);
    let rated = Rated { player, rating: next, floor: next_floor, won, now: &stamp, season: &season, streak, game_id };
    upsert_rating(&mut tx, rated).await?;
    sqlx::query(
        "INSERT INTO house_games (player_id, day, count) VALUES (?1, ?2, 1)
         ON CONFLICT(player_id, day) DO UPDATE SET count = count + 1",
    )
    .bind(player)
    .bind(&today)
    .execute(&mut *tx)
    .await?;
    // json_patch rather than IGNORE, so both halves of a duo land in the one row.
    let change = Value::Object(Map::from_iter([(player.to_string(), Value::from(next - rating))]));
    sqlx::query(
        "INSERT INTO ranked_games (game_id, applied_at, changes) VALUES (?1, ?2, ?3)
         ON CONFLICT(game_id) DO UPDATE SET changes = json_patch(changes, ?3)",
    )
    .bind(game_id)
    .bind(&stamp)
    .bind(change.to_string())
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    Ok(())
}

async fn house_games_on(db: impl SqliteExecutor<'_>, day: &str, player: &str) -> sqlx::Result<i64> {
    let row: Option<(i64,)> = sqlx::query_as("SELECT count FROM house_games WHERE player_id = ?1 AND day = ?2")
        .bind(player)
        .bind(day)
        .fetch_optional(db)
        .await?;
    Ok(row.map(|(count,)| count).unwrap_or(0))
}

// MARK: Keeping a run

/// An ad watched straight after a loss puts back the run it ended, on trust like a house
/// game. The loss stands. Only the game that broke the run can, and only until the next one.
pub async fn post_keep_run(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let game_id = text(body.get("gameID")).filter(|id| is_uuid_shaped(id)).ok_or_else(|| bad("bad game id"))?;
    app.verify(&body).await?;
    let player = player_of(&body).ok_or_else(|| ApiError::Internal("no gamePlayerID".into()))?;
    sqlx::query(
        "UPDATE ratings SET streak = broken_run, run_kept = 1, broken_run = 0, broken_game = NULL
         WHERE player_id = ?1 AND broken_game = ?2 AND broken_run > 0 AND streak = 0",
    )
    .bind(player)
    .bind(game_id)
    .execute(&app.db)
    .await?;
    ok(&rank_of(&app, player, knows_grand(&headers)).await?)
}

// MARK: Seasons

/// Marks a finished season as paid, so a second phone cannot pay for it again.
pub async fn post_claim(State(app): State<Shared>, headers: HeaderMap, body: Body) -> Reply {
    let body = body.uncaught()?;
    let season =
        text(body.get("season")).filter(|season| shaped(season, "9999-99")).ok_or_else(|| bad("bad season"))?;
    app.verify(&body).await?;
    let player = player_of(&body).ok_or_else(|| ApiError::Internal("no gamePlayerID".into()))?;
    sqlx::query("UPDATE season_finishes SET claimed = 1 WHERE player_id = ?1 AND season = ?2")
        .bind(player)
        .bind(season)
        .execute(&app.db)
        .await?;
    ok(&rank_of(&app, player, knows_grand(&headers)).await?)
}

/// Moves a player into the current season: the finish is stored and the rating drops to the
/// floor of the league reached. A row with no season adopts the current one.
pub async fn rollover(app: &App, player: &str) -> Result<(), ApiError> {
    let row: Option<(i64, i64, i64, String)> =
        sqlx::query_as("SELECT rating, games, wins, season FROM ratings WHERE player_id = ?1")
            .bind(player)
            .fetch_optional(&app.db)
            .await?;
    let Some((rating, games, wins, last)) = row else { return Ok(()) };
    let season = season_of(app.now());
    if last == season {
        return Ok(());
    }
    if last.is_empty() {
        sqlx::query("UPDATE ratings SET season = ?2 WHERE player_id = ?1")
            .bind(player)
            .bind(&season)
            .execute(&app.db)
            .await?;
        return Ok(());
    }
    let (next, floor) = ranking::reset_for_season(rating);
    let mut tx = app.db.begin().await?;
    sqlx::query(
        "INSERT OR IGNORE INTO season_finishes (season, player_id, rating, games, wins, claimed, finished_at)
         VALUES (?1, ?2, ?3, ?4, ?5, 0, ?6)",
    )
    .bind(&last)
    .bind(player)
    .bind(rating)
    .bind(games)
    .bind(wins)
    .bind(app.stamp())
    .execute(&mut *tx)
    .await?;
    sqlx::query(
        "UPDATE ratings SET rating = ?2, floor = ?3, games = 0, wins = 0, streak = 0, broken_run = 0, broken_game = NULL, run_kept = 0, season = ?4
         WHERE player_id = ?1",
    )
    .bind(player)
    .bind(next)
    .bind(floor)
    .bind(&season)
    .execute(&mut *tx)
    .await?;
    tx.commit().await?;
    Ok(())
}

// MARK: Where a player stands

pub async fn get_rank(State(app): State<Shared>, headers: HeaderMap, Path(player): Path<String>) -> Reply {
    ok(&rank_of(&app, &player, knows_grand(&headers)).await?)
}

/// `grand` is a build that knows Gran Maestro; every other build is told the ladder capped
/// at Maestro I.
pub async fn rank_of(app: &App, player: &str, grand: bool) -> Result<Rank, ApiError> {
    rollover(app, player).await?;
    settle_pending(app, player).await?;
    let row: Option<(i64, i64, i64, i64, i64, Option<String>)> =
        sqlx::query_as("SELECT rating, games, wins, streak, broken_run, broken_game FROM ratings WHERE player_id = ?1")
            .bind(player)
            .fetch_optional(&app.db)
            .await?;
    let (rating, games, wins, streak, broken_run, broken_game) = row.unwrap_or_default();
    let (last_change, last_game_id) = last_change(&app.db, player).await?;
    let now = app.now();
    let season = season_of(now);
    let (win, loss) = ranking::house_stakes(rating);
    Ok(Rank {
        player_id: player.to_string(),
        rating,
        games,
        wins,
        standing: ranking::standing(rating, grand),
        grand: if grand { Some(live_grand(&app.db, &season, player, rating).await?) } else { None },
        streak,
        streak_bonus: ranking::streak_bonus(streak),
        keepable_run: (broken_run != 0).then_some(KeepableRun { game_id: broken_game, run: broken_run }),
        last_change,
        last_game_id,
        house: House {
            played_today: house_games_on(&app.db, &day(now), player).await?,
            per_day: HOUSE_GAMES_PER_DAY,
            win,
            loss,
        },
        season_ends_at: season_end(&season),
        season,
        finish: owed_finish(&app.db, player, grand).await?,
    })
}

/// A lone report may have come of age since anyone last looked.
async fn settle_pending(app: &App, player: &str) -> Result<(), ApiError> {
    let pending: Vec<(String,)> = sqlx::query_as(
        "SELECT DISTINCT r.game_id FROM ranked_reports r LEFT JOIN ranked_games g ON g.game_id = r.game_id
         WHERE g.game_id IS NULL AND r.players LIKE ?1",
    )
    .bind(format!("%{player}%"))
    .fetch_all(&app.db)
    .await?;
    for (game_id,) in pending {
        settle_game(app, &game_id).await?;
    }
    Ok(())
}

async fn last_change(db: &SqlitePool, player: &str) -> Result<(Option<i64>, Option<String>), ApiError> {
    let last: Option<(String, String)> = sqlx::query_as(
        "SELECT game_id, changes FROM ranked_games WHERE changes LIKE ?1 ORDER BY applied_at DESC LIMIT 1",
    )
    .bind(format!("%\"{player}\"%"))
    .fetch_optional(db)
    .await?;
    let Some((game_id, changes)) = last else { return Ok((None, None)) };
    let changes: HashMap<String, Value> = serde_json::from_str(&changes)?;
    Ok((changes.get(player).and_then(Value::as_i64), Some(game_id)))
}

/// The most recent unpaid season finish, one at a time however many were missed.
async fn owed_finish(db: &SqlitePool, player: &str, grand: bool) -> Result<Option<Finish>, ApiError> {
    let owed: Option<(String, i64, i64, i64)> = sqlx::query_as(
        "SELECT season, rating, games, wins FROM season_finishes WHERE player_id = ?1 AND claimed = 0 ORDER BY season DESC LIMIT 1",
    )
    .bind(player)
    .fetch_optional(db)
    .await?;
    let Some((season, rating, games, wins)) = owed else { return Ok(None) };
    let place = if grand { Some(finished_grand(db, player, &season, rating, games, wins).await?) } else { None };
    Ok(Some(Finish { season, rating, games, wins, standing: ranking::standing(rating, grand), grand: place }))
}
