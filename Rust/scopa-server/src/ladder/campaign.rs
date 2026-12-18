//! The campaign's board: how far each player's road has reached and the stars won on it, and
//! who is sitting at each table of the map right now.
//!
//! Taken on trust like the weekly challenge: the post is signed, so it is only ever about its
//! sender, but the stars are what the app says. Both numbers only climb. A face is the seat
//! mark, livery and cornice the player wears, checked for shape and never for meaning.
//!
//! The road grew six times: 012 put Piemonte's six tables after Liguria's six, 015 added a
//! second road at the end, 016 a third after it, 017 La Superba after that, 018 a fourth road
//! after La Superba and 019 Le Feste after that. Rows are stored on the 144-table road; a build
//! that counts in thirty, thirty-six, sixty, 114, 120 or 138 reads and writes its own
//! numbering, translated here.

use axum::extract::{Query, State};
use chrono::{DateTime, Utc};
use scopa_wire::ladder::{CampaignBoard, CampaignRow, Face, Place, StageFaces, Stages};
use serde::Deserialize;
use serde_json::Value;
use sqlx::SqlitePool;

use super::{percentile, upsert_player};
use crate::body::{Body, display_name, integer, player_of};
use crate::error::{Reply, bad, ok};
use crate::presence::invalid_friends;
use crate::state::Shared;
use crate::time::iso;

/// A hundred and forty-four tables, three stars each: Piemonte in, the second road after
/// Roma, the third after Lombardia, La Superba after it, the fourth road after that and Le
/// Feste at the end. Mirrors Campaign.swift.
pub const STAGES: i64 = 144;
pub const MAX_STARS: i64 = STAGES * 3;
/// Faces sent per table; the map shows these and a count of the rest.
pub const FACES_PER_STAGE: usize = 3;
pub const BOARD_SIZE: i64 = 50;
/// Tables on the road before 012. Apps that do not send `road` still count this way.
pub const OLD_STAGES: i64 = 30;
/// Tables on the road from 012 to 015.
pub const PIEMONTE_STAGES: i64 = 36;
/// Tables on the road from 015 to 016: the second road in, the third not yet.
pub const SECOND_ROAD_STAGES: i64 = 60;
/// Tables on the road from 016 to 017: the third road in, La Superba not yet.
pub const THIRD_ROAD_STAGES: i64 = 114;
/// Tables on the road from 017 to 018: La Superba in, the fourth road not yet.
pub const SUPERBA_STAGES: i64 = 120;
/// Tables on the road from 018 to 019: the fourth road in, Le Feste not yet.
pub const FOURTH_ROAD_STAGES: i64 = 138;
/// Liguria's tables, numbered alike on every road; Piemonte's six follow them.
const LIGURIA: i64 = 6;
const PIEMONTE: i64 = 6;

/// Which road a request counts in: a hundred and forty-four, 138, 120, 114, sixty or
/// thirty-six when the app says so, else thirty.
pub fn road_of(value: Option<f64>) -> i64 {
    let roads = [STAGES, FOURTH_ROAD_STAGES, SUPERBA_STAGES, THIRD_ROAD_STAGES, SECOND_ROAD_STAGES, PIEMONTE_STAGES];
    value.and_then(|road| roads.into_iter().find(|&known| road == known as f64)).unwrap_or(OLD_STAGES)
}

/// A table on a reader's road, as the board numbers it. Only the old thirty leave Piemonte out.
pub fn from_road(stage: i64, road: i64) -> i64 {
    if road != OLD_STAGES || stage <= LIGURIA { stage } else { stage + PIEMONTE }
}

/// A table on the board, as a shorter road numbers it: Piemonte reads as Napoli's first on the
/// old thirty, and a table past the end of a road as its last, so Le Feste is the 138th table
/// to a reader on 138, the fourth road the 120th to one on 120, La Superba the 114th to one on
/// 114, and the third road the sixtieth to one on sixty.
pub fn to_road(stage: i64, road: i64) -> i64 {
    let counted = if road != OLD_STAGES || stage <= LIGURIA { stage } else { (stage - PIEMONTE).max(LIGURIA + 1) };
    counted.min(road)
}

/// "medalGold", "iride", "onde": a raw value of one of the app's cosmetic enums.
fn is_cosmetic(value: Option<&Value>) -> bool {
    match value {
        None | Some(Value::Null) => true,
        Some(Value::String(text)) => {
            (1..=32).contains(&text.len()) && text.bytes().all(|byte| byte.is_ascii_alphanumeric())
        }
        Some(_) => false,
    }
}

/// Why a progress post is refused, or None when its shape is sound.
pub fn invalid_progress(body: &Value) -> Option<&'static str> {
    if !(body.is_object() || body.is_array()) {
        return Some("bad body");
    }
    let tables = road_of(body.get("road").and_then(Value::as_f64));
    let Some(stage) = integer(body.get("stage")).filter(|stage| (1..=tables).contains(stage)) else {
        return Some("bad stage");
    };
    let Some(stars) = integer(body.get("stars")).filter(|stars| (0..=tables * 3).contains(stars)) else {
        return Some("bad stars");
    };
    // Stars are won at tables already reached, three at most each.
    if stars > stage * 3 {
        return Some("more stars than tables");
    }
    let looks = ["mark", "livery", "cornice"].iter().all(|key| is_cosmetic(body.get(*key)));
    (!looks).then_some("bad look")
}

/// The fields kept from a post that passed `invalid_progress`, its table on the whole road.
pub struct Progress {
    pub stage: i64,
    pub stars: i64,
    pub mark: Option<String>,
    pub livery: Option<String>,
    pub cornice: Option<String>,
}

pub fn progress_of(body: &Value) -> Progress {
    let text = |key: &str| body.get(key).and_then(Value::as_str).map(String::from);
    let road = road_of(body.get("road").and_then(Value::as_f64));
    Progress {
        stage: from_road(integer(body.get("stage")).unwrap_or(1), road),
        stars: integer(body.get("stars")).unwrap_or(0),
        mark: text("mark"),
        livery: text("livery"),
        cornice: text("cornice"),
    }
}

/// Why a board or faces request is refused: a friend list, and a player id if any.
pub fn invalid_lookup(body: &Value, friends_required: bool) -> Option<&'static str> {
    if !(body.is_object() || body.is_array()) {
        return Some("bad body");
    }
    let friends = body.get("friends");
    if (friends.is_some() || friends_required)
        && let Some(problem) = invalid_friends(friends)
    {
        return Some(problem);
    }
    let player = body.get("player").filter(|player| !player.is_null());
    player.and_then(|player| invalid_friends(Some(&Value::from(vec![player.clone()])))).map(|_| "bad player")
}

/// The lookup's player and friends, once `invalid_lookup` has passed them.
pub fn lookup_of(body: &Value) -> (Option<String>, Vec<String>) {
    let player = body.get("player").and_then(Value::as_str).map(String::from);
    let friends = body.get("friends").and_then(Value::as_array).into_iter().flatten().filter_map(Value::as_str);
    (player, friends.map(String::from).collect())
}

fn unique(ids: impl IntoIterator<Item = String>) -> Vec<String> {
    let mut out: Vec<String> = Vec::new();
    for id in ids {
        if !out.contains(&id) {
            out.push(id);
        }
    }
    out
}

// MARK: Routes

pub async fn post(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    let problem = invalid_progress(&body).or_else(|| player_of(&body).is_none().then_some("no identity"));
    if let Some(problem) = problem {
        return Err(bad(problem));
    }
    app.verify(&body).await?;
    let player = player_of(&body).unwrap_or_default();
    let mut conn = app.db.acquire().await?;
    upsert_player(&mut conn, player, &display_name(&body["identity"]), &app.stamp()).await?;
    drop(conn);
    ok(&record_progress(&app.db, player, &progress_of(&body), app.now()).await?)
}

#[derive(Deserialize)]
pub struct BoardQuery {
    player: Option<String>,
    road: Option<String>,
}

pub async fn board(State(app): State<Shared>, Query(query): Query<BoardQuery>) -> Reply {
    if let Some(player) = &query.player
        && invalid_friends(Some(&Value::from(vec![player.clone()]))).is_some()
    {
        return Err(bad("bad player"));
    }
    let road = road_of(query.road.as_deref().map(|road| road.trim().parse::<f64>().unwrap_or(f64::NAN)));
    let board = campaign_board(&app.db, query.player.as_deref()).await?;
    ok(&CampaignBoard { top: rows_for_road(board.top, road), you: board.you })
}

/// The ids come from the phone, as on the season's friends board.
pub async fn friends(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    if let Some(problem) = invalid_lookup(&body, true) {
        return Err(bad(problem));
    }
    let (player, friends) = lookup_of(&body);
    let board = friends_campaign_board(&app.db, player.as_deref(), friends).await?;
    let road = road_of(body.get("road").and_then(Value::as_f64));
    ok(&CampaignBoard { top: rows_for_road(board.top, road), you: board.you })
}

/// Who sits at each table of the map, friends first. `friends` may be left out.
pub async fn stages(State(app): State<Shared>, body: Body) -> Reply {
    let body = body.caught();
    if let Some(problem) = invalid_lookup(&body, false) {
        return Err(bad(problem));
    }
    let (player, friends) = lookup_of(&body);
    let stages = stage_faces(&app.db, player.as_deref(), friends).await?;
    ok(&Stages { stages: stages_for_road(stages, road_of(body.get("road").and_then(Value::as_f64))) })
}

// MARK: Writing

/// Stores a player's progress, climbing only, and answers with their place.
pub async fn record_progress(
    db: &SqlitePool,
    player: &str,
    progress: &Progress,
    now: DateTime<Utc>,
) -> sqlx::Result<Place> {
    sqlx::query(
        "INSERT INTO campaign_progress (player_id, stage, stars, mark, livery, cornice, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)
         ON CONFLICT(player_id) DO UPDATE SET
           stage = MAX(campaign_progress.stage, excluded.stage),
           stars = MAX(campaign_progress.stars, excluded.stars),
           mark = excluded.mark, livery = excluded.livery, cornice = excluded.cornice,
           updated_at = CASE WHEN excluded.stage > campaign_progress.stage OR excluded.stars > campaign_progress.stars
                             THEN excluded.updated_at ELSE campaign_progress.updated_at END",
    )
    .bind(player)
    .bind(progress.stage)
    .bind(progress.stars)
    .bind(&progress.mark)
    .bind(&progress.livery)
    .bind(&progress.cornice)
    .bind(iso(now))
    .execute(db)
    .await?;
    place_of(db, player).await
}

// MARK: The board

const ROW: &str = "c.player_id AS id, p.name, c.stage, c.stars, c.mark, c.livery, c.cornice";
const ORDER: &str = "c.stars DESC, c.stage DESC, c.updated_at ASC";

type RowTuple = (String, String, i64, i64, Option<String>, Option<String>, Option<String>);

fn row_of((id, name, stage, stars, mark, livery, cornice): RowTuple) -> CampaignRow {
    CampaignRow { id, name, stage, stars, mark, livery, cornice }
}

/// Board rows with their tables numbered for the reader's road.
pub fn rows_for_road(rows: Vec<CampaignRow>, road: i64) -> Vec<CampaignRow> {
    if road == STAGES {
        return rows;
    }
    rows.into_iter().map(|row| CampaignRow { stage: to_road(row.stage, road), ..row }).collect()
}

/// The top of the board, most stars first and the furthest road breaking a tie.
pub async fn campaign_board(db: &SqlitePool, player: Option<&str>) -> sqlx::Result<CampaignBoard> {
    let sql = format!(
        "SELECT {ROW} FROM campaign_progress c JOIN players p ON p.id = c.player_id ORDER BY {ORDER} LIMIT {BOARD_SIZE}"
    );
    let top: Vec<RowTuple> = sqlx::query_as(&sql).fetch_all(db).await?;
    let you = match player.filter(|player| !player.is_empty()) {
        Some(player) => Some(place_of(db, player).await?),
        None => None,
    };
    Ok(CampaignBoard { top: top.into_iter().map(row_of).collect(), you })
}

/// The board among one player's friends, with the player on it too.
pub async fn friends_campaign_board(
    db: &SqlitePool,
    player: Option<&str>,
    friends: Vec<String>,
) -> sqlx::Result<CampaignBoard> {
    let player = player.filter(|player| !player.is_empty());
    let ids = unique(friends.into_iter().chain(player.map(String::from)));
    let sql = format!(
        "SELECT {ROW} FROM campaign_progress c JOIN players p ON p.id = c.player_id
         WHERE c.player_id IN (SELECT value FROM json_each(?1)) ORDER BY {ORDER}"
    );
    let top: Vec<CampaignRow> = sqlx::query_as(&sql)
        .bind(serde_json::to_string(&ids).unwrap_or_default())
        .fetch_all(db)
        .await?
        .into_iter()
        .map(row_of)
        .collect();
    let you = player.map(|player| {
        let at = top.iter().position(|row| row.id == player);
        Place { played: top.len() as i64, rank: at.map(|at| at as i64 + 1), percentile: None }
    });
    Ok(CampaignBoard { top, you })
}

/// One player's place on the whole board, by the board's own ordering.
pub async fn place_of(db: &SqlitePool, player: &str) -> sqlx::Result<Place> {
    let (played,): (i64,) = sqlx::query_as("SELECT COUNT(*) AS n FROM campaign_progress").fetch_one(db).await?;
    let mine: Option<(i64, i64, String)> =
        sqlx::query_as("SELECT stage, stars, updated_at FROM campaign_progress WHERE player_id = ?1")
            .bind(player)
            .fetch_optional(db)
            .await?;
    let Some((stage, stars, updated_at)) = mine else { return Ok(Place { played, rank: None, percentile: None }) };
    let (ahead,): (i64,) = sqlx::query_as(
        "SELECT COUNT(*) AS n FROM campaign_progress
         WHERE stars > ?1 OR (stars = ?1 AND stage > ?2) OR (stars = ?1 AND stage = ?2 AND updated_at < ?3)",
    )
    .bind(stars)
    .bind(stage)
    .bind(&updated_at)
    .fetch_one(db)
    .await?;
    let rank = ahead + 1;
    Ok(Place { played, rank: Some(rank), percentile: Some(percentile(played, rank)) })
}

// MARK: Faces on the map

const FACE: &str = "c.stage, c.player_id AS id, p.name, c.mark, c.livery, c.cornice";

type FaceRow = (i64, String, String, Option<String>, Option<String>, Option<String>);

/// Who sits at each table, the reader left out: friends first, then the latest to arrive.
/// Only tables with somebody at them are listed.
pub async fn stage_faces(db: &SqlitePool, player: Option<&str>, friends: Vec<String>) -> sqlx::Result<Vec<StageFaces>> {
    let player = player.filter(|player| !player.is_empty());
    let known: Vec<String> = unique(friends).into_iter().filter(|id| Some(id.as_str()) != player).collect();
    let counts: Vec<(i64, i64)> = sqlx::query_as(
        "SELECT stage, COUNT(*) AS n FROM campaign_progress WHERE player_id != ?1 GROUP BY stage ORDER BY stage",
    )
    .bind(player.unwrap_or(""))
    .fetch_all(db)
    .await?;
    let ours_sql = format!(
        "SELECT {FACE} FROM campaign_progress c JOIN players p ON p.id = c.player_id
         WHERE c.player_id IN (SELECT value FROM json_each(?1)) ORDER BY c.updated_at DESC"
    );
    let ours: Vec<FaceRow> =
        sqlx::query_as(&ours_sql).bind(serde_json::to_string(&known).unwrap_or_default()).fetch_all(db).await?;
    let others_sql = format!(
        "SELECT stage, id, name, mark, livery, cornice FROM (
           SELECT {FACE}, ROW_NUMBER() OVER (PARTITION BY c.stage ORDER BY c.updated_at DESC) AS place
           FROM campaign_progress c JOIN players p ON p.id = c.player_id
           WHERE c.player_id NOT IN (SELECT value FROM json_each(?1))
         ) WHERE place <= ?2"
    );
    let excluded: Vec<String> = known.iter().cloned().chain(player.map(String::from)).collect();
    let others: Vec<FaceRow> = sqlx::query_as(&others_sql)
        .bind(serde_json::to_string(&excluded).unwrap_or_default())
        .bind(FACES_PER_STAGE as i64)
        .fetch_all(db)
        .await?;
    Ok(counts
        .into_iter()
        .map(|(stage, count)| {
            let faces = faces(&ours, stage, true).chain(faces(&others, stage, false)).take(FACES_PER_STAGE).collect();
            StageFaces { stage, count, faces }
        })
        .collect())
}

fn faces(rows: &[FaceRow], stage: i64, friend: bool) -> impl Iterator<Item = Face> + '_ {
    rows.iter().filter(move |row| row.0 == stage).map(move |(_, id, name, mark, livery, cornice)| Face {
        id: id.clone(),
        name: name.clone(),
        mark: mark.clone(),
        livery: livery.clone(),
        cornice: cornice.clone(),
        friend,
    })
}

/// Tables numbered for the reader's road: Piemonte's six fold into one on the old thirty, and
/// every table past a shorter road's end into its last.
pub fn stages_for_road(stages: Vec<StageFaces>, road: i64) -> Vec<StageFaces> {
    if road == STAGES {
        return stages;
    }
    let mut folded: Vec<StageFaces> = Vec::new();
    for table in stages {
        let stage = to_road(table.stage, road);
        match folded.iter_mut().find(|seen| seen.stage == stage) {
            Some(seen) => {
                seen.count += table.count;
                seen.faces.extend(table.faces);
                seen.faces.truncate(FACES_PER_STAGE);
            }
            None => folded.push(StageFaces { stage, ..table }),
        }
    }
    folded
}
