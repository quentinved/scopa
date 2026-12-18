//! campaign.test.ts: progress posts, the board, faces on the map, and the two renumberings,
//! which the import now applies to an export from an older D1.

use chrono::{DateTime, Duration, TimeZone, Utc};
use scopa_server::import::{LEGACY_010, LEGACY_012, LEGACY_015, run_legacy};
use scopa_server::ladder::campaign::*;
use scopa_wire::ladder::{CampaignRow, Face, Place, StageFaces};
use serde_json::{Value, json};
use sqlx::SqlitePool;

use crate::common::Ladder;

/// The Worker's 016, which this server runs as its migration 0003.
const THIRD_ROAD: &str = include_str!("../../migrations/0003_campaign_third_road.sql");
/// The Worker's 017, which this server runs as its migration 0004.
const SUPERBA: &str = include_str!("../../migrations/0004_campaign_superba.sql");
/// The Worker's 018, which this server runs as its migration 0005.
const FOURTH_ROAD: &str = include_str!("../../migrations/0005_campaign_fourth_road.sql");
/// The Worker's 019, which this server runs as its migration 0006.
const FESTE: &str = include_str!("../../migrations/0006_campaign_feste.sql");

fn day() -> DateTime<Utc> {
    Utc.with_ymd_and_hms(2026, 10, 3, 12, 0, 0).unwrap()
}

fn later(minutes: i64) -> DateTime<Utc> {
    day() + Duration::minutes(minutes)
}

/// The real schema, then 010 on top of it, which must be safe to run again.
async fn database(names: &[&str]) -> Ladder {
    let ladder = Ladder::new().await;
    run(ladder.db(), LEGACY_010).await;
    for name in names {
        sqlx::query(
            "INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, '2026-10-01', '2026-10-01')",
        )
        .bind(format!("G:{name}"))
        .bind(name)
        .execute(ladder.db())
        .await
        .unwrap();
    }
    ladder
}

async fn run(db: &SqlitePool, file: &str) {
    let mut conn = db.acquire().await.unwrap();
    run_legacy(&mut conn, file).await.unwrap();
}

async fn stages_of(db: &SqlitePool) -> Vec<(String, i64)> {
    sqlx::query_as("SELECT player_id, stage FROM campaign_progress ORDER BY player_id").fetch_all(db).await.unwrap()
}

fn progress(stage: i64, stars: i64, mark: Option<&str>) -> Progress {
    Progress { stage, stars, mark: mark.map(String::from), livery: None, cornice: None }
}

async fn record(
    db: &SqlitePool,
    player: &str,
    stage: i64,
    stars: i64,
    mark: Option<&str>,
    at: DateTime<Utc>,
) -> sqlx::Result<Place> {
    record_progress(db, player, &progress(stage, stars, mark), at).await
}

fn invalid(body: Value) -> Option<&'static str> {
    invalid_progress(&body)
}

#[test]
fn a_progress_post_is_a_table_reached_and_the_stars_won_before_it() {
    assert_eq!(
        invalid(json!({ "stage": 9, "stars": 20, "mark": "medalGold", "livery": "iride", "cornice": null })),
        None
    );
    assert_eq!(invalid(json!({ "stage": 1, "stars": 0 })), None);
    assert_eq!(invalid(Value::Null), Some("bad body"));
    assert_eq!(invalid(json!({ "stage": 0, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 36, "stage": 36, "stars": 108 })), None);
    assert_eq!(invalid(json!({ "road": 36, "stage": 37, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "stage": 30, "stars": 90 })), None);
    assert_eq!(invalid(json!({ "stage": 31, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "stage": 30, "stars": 91 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "stage": "9", "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "stage": 4, "stars": -1 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "stage": 4, "stars": 2.5 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "stage": 2, "stars": 7 })), Some("more stars than tables"));
    assert_eq!(invalid(json!({ "stage": 2, "stars": 3, "mark": "<script>" })), Some("bad look"));
    assert_eq!(invalid(json!({ "stage": 2, "stars": 3, "livery": 7 })), Some("bad look"));
    assert_eq!(invalid(json!({ "stage": 2, "stars": 3, "cornice": "x".repeat(33) })), Some("bad look"));
}

#[test]
fn only_the_known_fields_are_kept() {
    let kept = progress_of(&json!({ "stage": 3, "stars": 5, "mark": "sail", "extra": "drop me" }));
    assert_eq!(
        (kept.stage, kept.stars, kept.mark.as_deref(), kept.livery, kept.cornice),
        (3, 5, Some("sail"), None, None)
    );
}

#[test]
fn a_lookup_takes_a_friend_list_and_a_player_id_each_checked() {
    assert_eq!(invalid_lookup(&json!({ "player": "G:a", "friends": ["G:b"] }), true), None);
    assert_eq!(invalid_lookup(&json!({ "player": "G:a" }), false), None);
    assert_eq!(invalid_lookup(&json!({ "player": "G:a" }), true), Some("bad friends"));
    assert_eq!(invalid_lookup(&json!({ "player": 5, "friends": [] }), true), Some("bad player"));
    assert_eq!(invalid_lookup(&json!({ "friends": [""] }), false), Some("bad friend id"));
    assert_eq!(invalid_lookup(&json!("nope"), false), Some("bad body"));
}

#[test]
fn an_app_without_a_road_counts_thirty_tables_and_its_posts_move_past_piemonte() {
    assert_eq!(progress_of(&json!({ "stage": 6, "stars": 18 })).stage, 6);
    assert_eq!(progress_of(&json!({ "stage": 7, "stars": 18 })).stage, 13);
    assert_eq!(progress_of(&json!({ "stage": 30, "stars": 90 })).stage, 36);
    assert_eq!(progress_of(&json!({ "road": 36, "stage": 9, "stars": 20 })).stage, 9);
}

fn row(stage: i64) -> CampaignRow {
    CampaignRow { id: format!("G:{stage}"), name: "x".into(), stage, stars: 0, mark: None, livery: None, cornice: None }
}

fn face(id: &str) -> Face {
    Face { id: id.into(), name: id.into(), mark: None, livery: None, cornice: None, friend: false }
}

fn table(stage: i64, count: i64, faces: &[&str]) -> StageFaces {
    StageFaces { stage, count, faces: faces.iter().map(|id| face(id)).collect() }
}

fn stages(rows: Vec<CampaignRow>) -> Vec<i64> {
    rows.into_iter().map(|row| row.stage).collect()
}

fn shapes(tables: Vec<StageFaces>) -> Vec<(i64, i64, usize)> {
    tables.into_iter().map(|table| (table.stage, table.count, table.faces.len())).collect()
}

#[test]
fn an_app_without_a_road_reads_the_board_in_thirty_piemonte_as_napolis_first() {
    assert_eq!(stages(rows_for_road(vec![row(4), row(9), row(13), row(36)], 30)), [4, 7, 7, 30]);
    assert_eq!(stages(rows_for_road(vec![row(9)], 36)), [9]);
    let folded = stages_for_road(vec![table(8, 2, &["a", "b"]), table(13, 2, &["c", "d"]), table(20, 1, &["e"])], 30);
    assert_eq!(shapes(folded), [(7, 4, FACES_PER_STAGE), (14, 1, 1)]);
}

#[tokio::test]
async fn progress_only_climbs_and_the_look_follows_the_latest_post() {
    let ladder = database(&["anna"]).await;
    record(ladder.db(), "G:anna", 9, 20, Some("sail"), day()).await.unwrap();
    record(ladder.db(), "G:anna", 4, 8, Some("crown"), later(5)).await.unwrap();
    let top = campaign_board(ladder.db(), None).await.unwrap().top;
    assert_eq!((top[0].stage, top[0].stars, top[0].mark.as_deref()), (9, 20, Some("crown")));
}

#[tokio::test]
async fn the_board_ranks_by_stars_then_the_furthest_road_then_who_got_there_first() {
    let ladder = database(&["anna", "bruno", "carla", "dario"]).await;
    let db = ladder.db();
    record(db, "G:anna", 10, 25, None, day()).await.unwrap();
    record(db, "G:bruno", 12, 25, None, later(1)).await.unwrap();
    record(db, "G:carla", 10, 25, None, later(2)).await.unwrap();
    let place = record(db, "G:dario", 20, 40, None, later(3)).await.unwrap();
    let board = campaign_board(db, Some("G:carla")).await.unwrap();
    assert_eq!(board.top.iter().map(|row| row.name.as_str()).collect::<Vec<_>>(), ["dario", "bruno", "anna", "carla"]);
    assert_eq!(board.you, Some(Place { played: 4, rank: Some(4), percentile: Some(0) }));
    assert_eq!(place, Place { played: 4, rank: Some(1), percentile: Some(100) });
    assert_eq!(
        campaign_board(db, Some("G:nobody")).await.unwrap().you,
        Some(Place { played: 4, rank: None, percentile: None })
    );
}

#[tokio::test]
async fn the_friends_board_holds_the_friends_and_the_reader_nobody_else() {
    let ladder = database(&["anna", "bruno", "carla"]).await;
    let db = ladder.db();
    record(db, "G:anna", 5, 10, None, day()).await.unwrap();
    record(db, "G:bruno", 8, 20, None, day()).await.unwrap();
    record(db, "G:carla", 30, 90, None, day()).await.unwrap();
    let board = friends_campaign_board(db, Some("G:anna"), vec!["G:bruno".into(), "G:stranger".into()]).await.unwrap();
    assert_eq!(board.top.iter().map(|row| row.name.as_str()).collect::<Vec<_>>(), ["bruno", "anna"]);
    assert_eq!(board.you, Some(Place { played: 2, rank: Some(2), percentile: None }));
}

#[tokio::test]
async fn each_table_shows_friends_first_then_the_latest_to_arrive_and_counts_the_rest() {
    let ladder = database(&["me", "f1", "o1", "o2", "o3", "o4", "o5"]).await;
    let db = ladder.db();
    record(db, "G:me", 6, 12, None, day()).await.unwrap();
    record(db, "G:f1", 6, 10, None, day()).await.unwrap();
    for (index, name) in ["o1", "o2", "o3", "o4"].iter().enumerate() {
        record(db, &format!("G:{name}"), 6, 10, None, later(index as i64 + 1)).await.unwrap();
    }
    record(db, "G:o5", 2, 3, None, day()).await.unwrap();
    let tables = stage_faces(db, Some("G:me"), vec!["G:f1".into(), "G:me".into()]).await.unwrap();
    assert_eq!(tables.iter().map(|table| table.stage).collect::<Vec<_>>(), [2, 6]);
    let six = &tables[1];
    // The reader is not a face at their own table, nor counted.
    assert_eq!(six.count, 5);
    assert_eq!(six.faces.len(), FACES_PER_STAGE);
    let faces: Vec<(&str, bool)> = six.faces.iter().map(|face| (face.name.as_str(), face.friend)).collect();
    assert_eq!(faces, [("f1", true), ("o4", false), ("o3", false)]);
    assert_eq!(tables[0].faces.iter().map(|face| face.name.as_str()).collect::<Vec<_>>(), ["o5"]);
}

#[tokio::test]
async fn without_a_reader_or_friends_every_table_still_has_its_faces() {
    let ladder = database(&["anna", "bruno"]).await;
    record(ladder.db(), "G:anna", 1, 0, None, day()).await.unwrap();
    record(ladder.db(), "G:bruno", 1, 0, None, later(1)).await.unwrap();
    let tables = stage_faces(ladder.db(), None, Vec::new()).await.unwrap();
    assert_eq!(tables[0].count, 2);
    assert_eq!(tables[0].faces.iter().map(|face| face.name.as_str()).collect::<Vec<_>>(), ["bruno", "anna"]);
}

fn ids(pairs: &[(&str, i64)]) -> Vec<(String, i64)> {
    pairs.iter().map(|(id, stage)| (id.to_string(), *stage)).collect()
}

#[tokio::test]
async fn migration_012_moves_a_board_from_before_piemonte_six_tables_on_past_liguria_once() {
    let ladder = database(&["anna", "bruno", "carla", "dario"]).await;
    let db = ladder.db();
    // A board counted in thirty, checks and all, as it stood before Piemonte.
    ladder.sql("DROP TABLE campaign_road; DROP TABLE campaign_progress;").await;
    run(db, LEGACY_010).await;
    assert!(record(db, "G:anna", 31, 0, None, day()).await.is_err());
    record(db, "G:anna", 4, 9, None, day()).await.unwrap();
    record(db, "G:bruno", 6, 18, None, day()).await.unwrap();
    record(db, "G:carla", 7, 18, None, day()).await.unwrap();
    record(db, "G:dario", 30, 90, Some("crown"), day()).await.unwrap();
    run(db, LEGACY_012).await;
    run(db, LEGACY_012).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 4), ("G:bruno", 6), ("G:carla", 13), ("G:dario", 36)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:dario", 36, 108, None, later(1)).await.unwrap();
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].stars, 108);
}

#[tokio::test]
async fn migration_012_leaves_a_board_already_counted_in_thirty_six_alone() {
    let ladder = database(&["anna"]).await;
    record(ladder.db(), "G:anna", 13, 30, None, day()).await.unwrap();
    run(ladder.db(), LEGACY_012).await;
    assert_eq!(stages_of(ladder.db()).await, ids(&[("G:anna", 13)]));
}

#[test]
fn an_app_on_the_second_road_posts_and_reads_in_sixty_every_table_as_it_is() {
    assert_eq!(invalid(json!({ "road": 60, "stage": 60, "stars": 180 })), None);
    assert_eq!(invalid(json!({ "road": 60, "stage": 61, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 60, "stage": 60, "stars": 181 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "road": 60, "stage": 40, "stars": 121 })), Some("more stars than tables"));
    assert_eq!(progress_of(&json!({ "road": 60, "stage": 45, "stars": 120 })).stage, 45);
    assert_eq!(stages(rows_for_road(vec![row(9), row(45), row(60)], 60)), [9, 45, 60]);
    assert_eq!(stages_for_road(vec![table(40, 2, &["a", "b"])], 60), vec![table(40, 2, &["a", "b"])]);
}

#[test]
fn an_app_counting_thirty_six_is_unchanged_and_reads_the_second_road_as_trevi() {
    assert_eq!(invalid(json!({ "road": 36, "stage": 36, "stars": 108 })), None);
    assert_eq!(invalid(json!({ "road": 36, "stage": 37, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 36, "stage": 36, "stars": 109 })), Some("bad stars"));
    assert_eq!(progress_of(&json!({ "road": 36, "stage": 36, "stars": 108 })).stage, 36);
    assert_eq!(
        stages(rows_for_road(vec![row(9), row(36), row(45), row(60), row(114), row(120), row(138)], 36)),
        [9, 36, 36, 36, 36, 36, 36]
    );
    let folded = stages_for_road(
        vec![table(35, 1, &["a"]), table(40, 2, &["b", "c"]), table(52, 4, &["d", "e", "f"]), table(100, 1, &["g"])],
        36,
    );
    assert_eq!(shapes(folded), [(35, 1, 1), (36, 7, FACES_PER_STAGE)]);
}

#[test]
fn an_app_without_a_road_reads_the_second_road_as_its_own_last_table() {
    assert_eq!(
        stages(rows_for_road(vec![row(36), row(45), row(60), row(114), row(120), row(138)], 30)),
        [30, 30, 30, 30, 30, 30]
    );
    assert_eq!(invalid(json!({ "stage": 31, "stars": 0 })), Some("bad stage"));
}

#[tokio::test]
async fn a_fresh_board_takes_the_whole_road_and_no_further() {
    let ladder = database(&["anna"]).await;
    record(ladder.db(), "G:anna", 144, 432, None, day()).await.unwrap();
    let top = &campaign_board(ladder.db(), None).await.unwrap().top[0];
    assert_eq!((top.stage, top.stars), (144, 432));
    assert!(record(ladder.db(), "G:anna", 145, 432, None, later(1)).await.is_err());
    assert!(record(ladder.db(), "G:anna", 144, 433, None, later(1)).await.is_err());
}

#[tokio::test]
async fn migration_015_widens_a_board_counted_in_thirty_six_to_sixty_every_table_where_it_was() {
    let ladder = database(&["anna", "bruno"]).await;
    let db = ladder.db();
    // The board as 012 left it, checks of thirty-six and all.
    run(db, LEGACY_012).await;
    record(db, "G:anna", 13, 30, None, day()).await.unwrap();
    record(db, "G:bruno", 36, 108, Some("crown"), day()).await.unwrap();
    assert!(record(db, "G:bruno", 37, 109, None, later(1)).await.is_err());
    run(db, LEGACY_015).await;
    run(db, LEGACY_015).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 13), ("G:bruno", 36)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:bruno", 52, 150, None, later(2)).await.unwrap();
    let top = &campaign_board(db, None).await.unwrap().top[0];
    assert_eq!((top.name.as_str(), top.stage, top.stars), ("bruno", 52, 150));
}

#[test]
fn an_app_on_the_third_road_posts_and_reads_in_a_hundred_and_fourteen_every_table_as_it_is() {
    assert_eq!(invalid(json!({ "road": 114, "stage": 114, "stars": 342 })), None);
    assert_eq!(invalid(json!({ "road": 114, "stage": 115, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 114, "stage": 114, "stars": 343 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "road": 114, "stage": 70, "stars": 211 })), Some("more stars than tables"));
    assert_eq!(progress_of(&json!({ "road": 114, "stage": 90, "stars": 250 })).stage, 90);
    assert_eq!(stages(rows_for_road(vec![row(9), row(60), row(61), row(114)], 114)), [9, 60, 61, 114]);
    assert_eq!(stages_for_road(vec![table(90, 2, &["a", "b"])], 114), vec![table(90, 2, &["a", "b"])]);
}

#[test]
fn an_app_on_the_second_road_still_counts_sixty_and_reads_the_third_road_as_its_sixtieth() {
    assert_eq!(invalid(json!({ "road": 60, "stage": 61, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 60, "stage": 60, "stars": 181 })), Some("bad stars"));
    assert_eq!(progress_of(&json!({ "road": 60, "stage": 60, "stars": 180 })).stage, 60);
    assert_eq!(
        stages(rows_for_road(vec![row(9), row(60), row(61), row(90), row(114), row(120), row(138)], 60)),
        [9, 60, 60, 60, 60, 60, 60]
    );
    let folded = stages_for_road(
        vec![table(59, 1, &["a"]), table(60, 1, &["b"]), table(61, 2, &["c", "d"]), table(114, 5, &["e", "f", "g"])],
        60,
    );
    let seated: Vec<(i64, i64, Vec<String>)> = folded
        .into_iter()
        .map(|table| (table.stage, table.count, table.faces.into_iter().map(|face| face.id).collect()))
        .collect();
    assert_eq!(seated, [(59, 1, vec!["a".to_string()]), (60, 8, vec!["b".into(), "c".into(), "d".into()])]);
}

#[tokio::test]
async fn migration_016_widens_a_board_counted_in_sixty_to_a_hundred_and_fourteen_every_table_where_it_was() {
    let ladder = database(&["anna", "bruno"]).await;
    let db = ladder.db();
    // The board as 015 left it, checks of sixty and all.
    run(db, LEGACY_015).await;
    ladder.sql("DELETE FROM campaign_road WHERE tables IN (114, 120, 138, 144)").await;
    record(db, "G:anna", 13, 30, None, day()).await.unwrap();
    record(db, "G:bruno", 60, 180, Some("crown"), day()).await.unwrap();
    assert!(record(db, "G:bruno", 61, 181, None, later(1)).await.is_err());
    run(db, THIRD_ROAD).await;
    run(db, THIRD_ROAD).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 13), ("G:bruno", 60)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:bruno", 100, 290, None, later(2)).await.unwrap();
    let top = &campaign_board(db, None).await.unwrap().top[0];
    assert_eq!((top.name.as_str(), top.stage, top.stars), ("bruno", 100, 290));
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(db).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,)]);
}

#[test]
fn an_app_on_la_superba_posts_and_reads_in_a_hundred_and_twenty_every_table_as_it_is() {
    assert_eq!(invalid(json!({ "road": 120, "stage": 120, "stars": 360 })), None);
    assert_eq!(invalid(json!({ "road": 120, "stage": 121, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 120, "stage": 120, "stars": 361 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "road": 120, "stage": 116, "stars": 349 })), Some("more stars than tables"));
    assert_eq!(progress_of(&json!({ "road": 120, "stage": 118, "stars": 350 })).stage, 118);
    assert_eq!(stages(rows_for_road(vec![row(9), row(114), row(115), row(120)], 120)), [9, 114, 115, 120]);
    assert_eq!(stages_for_road(vec![table(118, 2, &["a", "b"])], 120), vec![table(118, 2, &["a", "b"])]);
}

#[test]
fn an_app_on_the_third_road_still_counts_114_and_reads_la_superba_as_its_114th() {
    assert_eq!(invalid(json!({ "road": 114, "stage": 115, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 114, "stage": 114, "stars": 343 })), Some("bad stars"));
    assert_eq!(progress_of(&json!({ "road": 114, "stage": 114, "stars": 342 })).stage, 114);
    assert_eq!(
        stages(rows_for_road(vec![row(9), row(113), row(114), row(115), row(120), row(138)], 114)),
        [9, 113, 114, 114, 114, 114]
    );
    let folded = stages_for_road(
        vec![table(113, 1, &["a"]), table(114, 1, &["b"]), table(115, 2, &["c", "d"]), table(120, 5, &["e", "f", "g"])],
        114,
    );
    let seated: Vec<(i64, i64, Vec<String>)> = folded
        .into_iter()
        .map(|table| (table.stage, table.count, table.faces.into_iter().map(|face| face.id).collect()))
        .collect();
    assert_eq!(seated, [(113, 1, vec!["a".to_string()]), (114, 8, vec!["b".into(), "c".into(), "d".into()])]);
}

#[tokio::test]
async fn migration_017_widens_a_board_counted_in_114_to_a_hundred_and_twenty_every_table_where_it_was() {
    let ladder = database(&["anna", "bruno"]).await;
    let db = ladder.db();
    // The board as 016 left it, checks of 114 and all.
    run(db, THIRD_ROAD).await;
    ladder.sql("DELETE FROM campaign_road WHERE tables IN (120, 138, 144)").await;
    record(db, "G:anna", 13, 30, None, day()).await.unwrap();
    record(db, "G:bruno", 114, 342, Some("crown"), day()).await.unwrap();
    assert!(record(db, "G:bruno", 115, 343, None, later(1)).await.is_err());
    run(db, SUPERBA).await;
    run(db, SUPERBA).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 13), ("G:bruno", 114)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:bruno", 118, 350, None, later(2)).await.unwrap();
    let top = &campaign_board(db, None).await.unwrap().top[0];
    assert_eq!((top.name.as_str(), top.stage, top.stars), ("bruno", 118, 350));
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(db).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,)]);
}

#[test]
fn an_app_on_the_fourth_road_posts_and_reads_in_a_hundred_and_thirty_eight_every_table_as_it_is() {
    assert_eq!(invalid(json!({ "road": 138, "stage": 138, "stars": 414 })), None);
    assert_eq!(invalid(json!({ "road": 138, "stage": 139, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 138, "stage": 138, "stars": 415 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "road": 138, "stage": 125, "stars": 376 })), Some("more stars than tables"));
    assert_eq!(progress_of(&json!({ "road": 138, "stage": 130, "stars": 380 })).stage, 130);
    assert_eq!(stages(rows_for_road(vec![row(9), row(120), row(121), row(138)], 138)), [9, 120, 121, 138]);
    assert_eq!(stages_for_road(vec![table(130, 2, &["a", "b"])], 138), vec![table(130, 2, &["a", "b"])]);
}

#[test]
fn an_app_on_la_superba_still_counts_a_hundred_and_twenty_and_reads_the_fourth_road_as_its_120th() {
    assert_eq!(invalid(json!({ "road": 120, "stage": 120, "stars": 360 })), None);
    assert_eq!(invalid(json!({ "road": 120, "stage": 121, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 120, "stage": 120, "stars": 361 })), Some("bad stars"));
    assert_eq!(progress_of(&json!({ "road": 120, "stage": 120, "stars": 360 })).stage, 120);
    assert_eq!(
        stages(rows_for_road(vec![row(9), row(119), row(120), row(121), row(138)], 120)),
        [9, 119, 120, 120, 120]
    );
    let folded = stages_for_road(
        vec![table(119, 1, &["a"]), table(120, 1, &["b"]), table(121, 2, &["c", "d"]), table(138, 5, &["e", "f", "g"])],
        120,
    );
    let seated: Vec<(i64, i64, Vec<String>)> = folded
        .into_iter()
        .map(|table| (table.stage, table.count, table.faces.into_iter().map(|face| face.id).collect()))
        .collect();
    assert_eq!(seated, [(119, 1, vec!["a".to_string()]), (120, 8, vec!["b".into(), "c".into(), "d".into()])]);
}

#[tokio::test]
async fn migration_018_widens_a_board_counted_in_120_to_a_hundred_and_thirty_eight_every_table_where_it_was() {
    let ladder = database(&["anna", "bruno"]).await;
    let db = ladder.db();
    // The board as 017 left it, checks of 120 and all.
    run(db, SUPERBA).await;
    ladder.sql("DELETE FROM campaign_road WHERE tables IN (138, 144)").await;
    record(db, "G:anna", 13, 30, None, day()).await.unwrap();
    record(db, "G:bruno", 120, 360, Some("crown"), day()).await.unwrap();
    assert!(record(db, "G:bruno", 121, 361, None, later(1)).await.is_err());
    run(db, FOURTH_ROAD).await;
    run(db, FOURTH_ROAD).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 13), ("G:bruno", 120)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:bruno", 138, 414, None, later(2)).await.unwrap();
    let top = &campaign_board(db, None).await.unwrap().top[0];
    assert_eq!((top.name.as_str(), top.stage, top.stars), ("bruno", 138, 414));
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(db).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,), (138,)]);
}

#[test]
fn an_app_on_the_roads_end_posts_and_reads_in_a_hundred_and_forty_four_every_table_as_it_is() {
    assert_eq!((STAGES, MAX_STARS), (144, 432));
    assert_eq!(invalid(json!({ "road": 144, "stage": 144, "stars": 432 })), None);
    assert_eq!(invalid(json!({ "road": 144, "stage": 145, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 144, "stage": 144, "stars": 433 })), Some("bad stars"));
    assert_eq!(invalid(json!({ "road": 144, "stage": 140, "stars": 421 })), Some("more stars than tables"));
    assert_eq!(progress_of(&json!({ "road": 144, "stage": 141, "stars": 400 })).stage, 141);
    assert_eq!(stages(rows_for_road(vec![row(9), row(138), row(139), row(144)], 144)), [9, 138, 139, 144]);
    assert_eq!(stages_for_road(vec![table(141, 2, &["a", "b"])], 144), vec![table(141, 2, &["a", "b"])]);
}

#[test]
fn an_app_on_the_fourth_road_still_counts_a_hundred_and_thirty_eight_and_reads_le_feste_as_its_138th() {
    assert_eq!(invalid(json!({ "road": 138, "stage": 138, "stars": 414 })), None);
    assert_eq!(invalid(json!({ "road": 138, "stage": 139, "stars": 0 })), Some("bad stage"));
    assert_eq!(invalid(json!({ "road": 138, "stage": 138, "stars": 415 })), Some("bad stars"));
    assert_eq!(progress_of(&json!({ "road": 138, "stage": 138, "stars": 414 })).stage, 138);
    assert_eq!(
        stages(rows_for_road(vec![row(9), row(137), row(138), row(139), row(144)], 138)),
        [9, 137, 138, 138, 138]
    );
    let folded = stages_for_road(
        vec![table(137, 1, &["a"]), table(138, 1, &["b"]), table(139, 2, &["c", "d"]), table(144, 5, &["e", "f", "g"])],
        138,
    );
    let seated: Vec<(i64, i64, Vec<String>)> = folded
        .into_iter()
        .map(|table| (table.stage, table.count, table.faces.into_iter().map(|face| face.id).collect()))
        .collect();
    assert_eq!(seated, [(137, 1, vec!["a".to_string()]), (138, 8, vec!["b".into(), "c".into(), "d".into()])]);
}

#[tokio::test]
async fn migration_019_widens_a_board_counted_in_138_to_a_hundred_and_forty_four_every_table_where_it_was() {
    let ladder = database(&["anna", "bruno"]).await;
    let db = ladder.db();
    // The board as 018 left it, checks of 138 and all.
    run(db, FOURTH_ROAD).await;
    ladder.sql("DELETE FROM campaign_road WHERE tables = 144").await;
    record(db, "G:anna", 13, 30, None, day()).await.unwrap();
    record(db, "G:bruno", 138, 414, Some("crown"), day()).await.unwrap();
    assert!(record(db, "G:bruno", 139, 415, None, later(1)).await.is_err());
    run(db, FESTE).await;
    run(db, FESTE).await;
    assert_eq!(stages_of(db).await, ids(&[("G:anna", 13), ("G:bruno", 138)]));
    assert_eq!(campaign_board(db, None).await.unwrap().top[0].mark.as_deref(), Some("crown"));
    record(db, "G:bruno", 144, 432, None, later(2)).await.unwrap();
    let top = &campaign_board(db, None).await.unwrap().top[0];
    assert_eq!((top.name.as_str(), top.stage, top.stars), ("bruno", 144, 432));
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(db).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,), (138,), (144,)]);
}
