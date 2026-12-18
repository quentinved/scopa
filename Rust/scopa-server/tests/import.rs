//! `scopa-server import-d1`: an export from a D1 that lags the schema comes out level, and
//! the server serves it.

mod common;

use std::sync::Arc;

use common::{Ladder, identity};
use scopa_server::config::Config;
use scopa_server::db;
use scopa_server::import::{ImportError, import};
use scopa_server::state::App;
use serde_json::json;

/// What `wrangler d1 export` writes, from a D1 that never ran 012, 014 or 015.
const OLD_EXPORT: &str = r#"PRAGMA defer_foreign_keys=TRUE;
CREATE TABLE players (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  first_seen  TEXT NOT NULL,
  last_seen   TEXT NOT NULL
);
INSERT INTO "players" ("id","name","first_seen","last_seen") VALUES('G:anna','Anna','2026-09-01T10:00:00.000Z','2026-10-30T10:00:00.000Z');
INSERT INTO "players" ("id","name","first_seen","last_seen") VALUES('G:bruno','Bruno','2026-09-02T10:00:00.000Z','2026-10-29T10:00:00.000Z');
CREATE TABLE ratings (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  rating     INTEGER NOT NULL DEFAULT 0,
  floor      INTEGER NOT NULL DEFAULT 0,
  games      INTEGER NOT NULL DEFAULT 0,
  wins       INTEGER NOT NULL DEFAULT 0,
  season     TEXT NOT NULL DEFAULT '',
  streak     INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);
INSERT INTO "ratings" ("player_id","rating","floor","games","wins","season","streak","updated_at") VALUES('G:anna',640,600,12,8,'$SEASON',2,'2026-10-30T10:00:00.000Z');
CREATE TABLE campaign_progress (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  stage      INTEGER NOT NULL CHECK (stage BETWEEN 1 AND 30),
  stars      INTEGER NOT NULL CHECK (stars BETWEEN 0 AND 90),
  mark       TEXT,
  livery     TEXT,
  cornice    TEXT,
  updated_at TEXT NOT NULL
);
INSERT INTO "campaign_progress" ("player_id","stage","stars","mark","livery","cornice","updated_at") VALUES('G:anna',7,18,'sail',NULL,NULL,'2026-10-01T10:00:00.000Z');
INSERT INTO "campaign_progress" ("player_id","stage","stars","mark","livery","cornice","updated_at") VALUES('G:bruno',4,9,NULL,NULL,NULL,'2026-10-01T11:00:00.000Z');
CREATE TABLE ledger_entries (
  seq        INTEGER PRIMARY KEY AUTOINCREMENT,
  player_id  TEXT NOT NULL REFERENCES players(id),
  key        TEXT NOT NULL,
  entry      TEXT NOT NULL,
  added_at   TEXT NOT NULL,
  UNIQUE (player_id, key)
);
INSERT INTO "ledger_entries" ("seq","player_id","key","entry","added_at") VALUES(7,'G:anna','gift/thanks','{"key":"gift/thanks","amount":500}','2026-10-01T10:00:00.000Z');
INSERT INTO "ledger_entries" ("seq","player_id","key","entry","added_at") VALUES(9,'G:ghost','buy/x','{}','2026-10-01T10:00:00.000Z');
CREATE TABLE _cf_KV (key TEXT PRIMARY KEY, value BLOB) WITHOUT ROWID;
INSERT INTO "_cf_KV" VALUES('version',X'01');
DELETE FROM sqlite_sequence;
INSERT INTO "sqlite_sequence" VALUES('ledger_entries',9);
CREATE INDEX ledger_entries_by_player ON ledger_entries (player_id, seq);
"#;

/// The export, with Anna's rating in this season so the first look does not roll it over.
fn old_export() -> String {
    OLD_EXPORT.replace("$SEASON", &scopa_server::time::season_of(chrono::Utc::now()))
}

async fn serving(path: std::path::PathBuf) -> Ladder {
    let config = Config { database: path, ..Config::default() };
    let pool = db::open(&config.database).await.unwrap();
    db::migrate(&pool).await.unwrap();
    let ladder = Ladder::new().await;
    let clock = ladder.clock.clone();
    let app = App::new(config, pool, common::fetch(), Arc::new(move || clock.now()));
    Ladder { app, clock: ladder.clock.clone(), dir: ladder.dir }
}

#[tokio::test]
async fn an_old_export_is_brought_level_and_served() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, old_export()).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();

    for note in [
        "ratings: added broken_run",
        "ratings: added run_kept",
        "campaign: ran 012",
        "campaign: ran 015",
        "dropped Cloudflare's _cf_KV",
    ] {
        assert!(report.notes.iter().any(|known| known.starts_with(note)), "no note {note:?} in {:?}", report.notes);
    }
    assert!(report.notes.iter().any(|note| note.contains("1 rows point at a player")), "{:?}", report.notes);
    let rows = |table: &str| report.tables.iter().find(|(name, _)| name == table).map(|(_, rows)| *rows);
    assert_eq!(
        (rows("players"), rows("ratings"), rows("relay_rooms"), rows("_cf_KV")),
        (Some(2), Some(1), Some(0), None)
    );

    let ladder = serving(into.clone()).await;
    let board = ladder.get("/v1/campaign/board?road=60").await;
    let stages: Vec<(&str, i64)> = board["top"]
        .as_array()
        .unwrap()
        .iter()
        .map(|row| (row["id"].as_str().unwrap(), row["stage"].as_i64().unwrap()))
        .collect();
    assert_eq!(stages, [("G:anna", 13), ("G:bruno", 4)]);
    assert_eq!(ladder.get("/v1/campaign/board").await["top"][0]["stage"], 7);
    let written = ladder
        .post("/v1/campaign", json!({ "road": 60, "stage": 52, "stars": 150, "identity": identity("G:bruno") }))
        .await;
    assert_eq!(written.1["rank"], 1);

    // The purse reads on from where D1 left it, and new rows count on past its last.
    let (_, account) = ladder.post("/v1/profile/read", json!({ "since": 0, "identity": identity("G:anna") })).await;
    assert_eq!((account["since"].clone(), account["ledger"][0]["amount"].clone()), (json!(7), json!(500)));
    let entry = json!({ "key": "wheel/x", "entry": { "amount": 1 } });
    let (_, account) = ladder
        .post("/v1/profile/write", json!({ "rev": 0, "ledger": [entry], "since": 7, "identity": identity("G:anna") }))
        .await;
    assert_eq!(account["since"], 10);
    let rank = ladder.get("/v1/players/G:anna/rank").await;
    assert_eq!(
        (rank["rating"].clone(), rank["streak"].clone(), rank["keepableRun"].clone()),
        (json!(640), json!(2), json!(null))
    );
}

#[tokio::test]
async fn an_existing_database_is_never_overwritten_without_force() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, old_export()).unwrap();
    let into = dir.path().join("scopa.db");
    std::fs::write(&into, b"live").unwrap();
    assert!(matches!(import(&export, &into, false).await, Err(ImportError::Exists(_))));
    assert_eq!(std::fs::read(&into).unwrap(), b"live");
    import(&export, &into, true).await.unwrap();
    assert!(!dir.path().join("scopa.importing").exists());
}

#[tokio::test]
async fn a_json_export_loads_into_the_baseline_and_is_renumbered_like_012_would() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.json");
    let tables = json!({
        "players": [{ "id": "G:anna", "name": "Anna", "first_seen": "2026-09-01", "last_seen": "2026-10-01" }],
        // As `wrangler d1 execute --json` answers.
        "campaign_progress": [{ "results": [{ "player_id": "G:anna", "stage": 9, "stars": 20, "mark": null, "livery": null,
            "cornice": null, "updated_at": "2026-10-01T10:00:00.000Z" }], "success": true }],
        "_cf_KV": [{ "key": "x", "value": "y" }],
    });
    std::fs::write(&export, tables.to_string()).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();
    assert!(report.notes.iter().any(|note| note.contains("renumbered")));
    let ladder = serving(into).await;
    assert_eq!(ladder.get("/v1/campaign/board?road=60").await["top"][0]["stage"], 15);
}

/// An export from a D1 that ran 016: its board already checked at 114, a row past sixty on it.
const THIRD_ROAD_EXPORT: &str = r#"PRAGMA defer_foreign_keys=TRUE;
CREATE TABLE players (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  first_seen  TEXT NOT NULL,
  last_seen   TEXT NOT NULL
);
INSERT INTO "players" ("id","name","first_seen","last_seen") VALUES('G:anna','Anna','2026-09-01T10:00:00.000Z','2026-11-04T10:00:00.000Z');
INSERT INTO "players" ("id","name","first_seen","last_seen") VALUES('G:bruno','Bruno','2026-09-02T10:00:00.000Z','2026-11-04T10:00:00.000Z');
CREATE TABLE campaign_road (tables INTEGER PRIMARY KEY);
INSERT INTO "campaign_road" ("tables") VALUES(36);
INSERT INTO "campaign_road" ("tables") VALUES(60);
INSERT INTO "campaign_road" ("tables") VALUES(114);
CREATE TABLE "campaign_progress" (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  stage      INTEGER NOT NULL CHECK (stage BETWEEN 1 AND 114),
  stars      INTEGER NOT NULL CHECK (stars BETWEEN 0 AND 342),
  mark       TEXT,
  livery     TEXT,
  cornice    TEXT,
  updated_at TEXT NOT NULL
);
INSERT INTO "campaign_progress" ("player_id","stage","stars","mark","livery","cornice","updated_at") VALUES('G:anna',90,250,'crown',NULL,NULL,'2026-11-04T10:00:00.000Z');
INSERT INTO "campaign_progress" ("player_id","stage","stars","mark","livery","cornice","updated_at") VALUES('G:bruno',13,30,NULL,NULL,NULL,'2026-11-04T11:00:00.000Z');
"#;

#[tokio::test]
async fn an_export_already_on_the_third_road_keeps_every_table_and_each_road_reads_its_own() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, THIRD_ROAD_EXPORT).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();
    assert!(!report.notes.iter().any(|note| note.starts_with("campaign:")), "{:?}", report.notes);

    let ladder = serving(into).await;
    let stages = |board: serde_json::Value| -> Vec<i64> {
        board["top"].as_array().unwrap().iter().map(|row| row["stage"].as_i64().unwrap()).collect()
    };
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=120").await), [90, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=114").await), [90, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=60").await), [60, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=36").await), [36, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board").await), [30, 7]);
    let written = ladder
        .post("/v1/campaign", json!({ "road": 114, "stage": 114, "stars": 342, "identity": identity("G:bruno") }))
        .await;
    assert_eq!(written.1["rank"], 1);
    // 0004 widened it on to La Superba.
    let written = ladder
        .post("/v1/campaign", json!({ "road": 120, "stage": 120, "stars": 360, "identity": identity("G:anna") }))
        .await;
    assert_eq!(written.1["rank"], 1);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=114").await), [114, 114]);
}

/// The same export from a D1 that ran 017 as well: checked at 120, and Anna on La Superba.
fn superba_export() -> String {
    THIRD_ROAD_EXPORT
        .replace("BETWEEN 1 AND 114", "BETWEEN 1 AND 120")
        .replace("BETWEEN 0 AND 342", "BETWEEN 0 AND 360")
        .replace("VALUES(114);", "VALUES(114);\nINSERT INTO \"campaign_road\" (\"tables\") VALUES(120);")
        .replace("'G:anna',90,250", "'G:anna',118,350")
}

#[tokio::test]
async fn an_export_already_on_la_superba_keeps_every_table_past_the_third_road() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, superba_export()).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();
    let notes: Vec<&String> = report.notes.iter().filter(|note| note.starts_with("campaign:")).collect();
    assert_eq!(notes, ["campaign: set 1 rows past 114 aside while 0003 ran"], "{:?}", report.notes);

    let ladder = serving(into).await;
    let stages = |board: serde_json::Value| -> Vec<i64> {
        board["top"].as_array().unwrap().iter().map(|row| row["stage"].as_i64().unwrap()).collect()
    };
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=120").await), [118, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=114").await), [114, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=60").await), [60, 13]);
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,), (138,), (144,)]);
    let written = ladder
        .post("/v1/campaign", json!({ "road": 120, "stage": 120, "stars": 360, "identity": identity("G:bruno") }))
        .await;
    assert_eq!(written.1["rank"], 1);
}

/// The same export from a D1 that ran 018 as well: checked at 138, and Anna on the fourth road.
fn fourth_road_export() -> String {
    superba_export()
        .replace("BETWEEN 1 AND 120", "BETWEEN 1 AND 138")
        .replace("BETWEEN 0 AND 360", "BETWEEN 0 AND 414")
        .replace("VALUES(120);", "VALUES(120);\nINSERT INTO \"campaign_road\" (\"tables\") VALUES(138);")
        .replace("'G:anna',118,350", "'G:anna',130,400")
}

#[tokio::test]
async fn an_export_already_on_the_fourth_road_keeps_every_table_past_la_superba() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, fourth_road_export()).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();
    let notes: Vec<&String> = report.notes.iter().filter(|note| note.starts_with("campaign:")).collect();
    assert_eq!(notes, ["campaign: set 1 rows past 114 aside while 0003 ran"], "{:?}", report.notes);

    let ladder = serving(into).await;
    let stages = |board: serde_json::Value| -> Vec<i64> {
        board["top"].as_array().unwrap().iter().map(|row| row["stage"].as_i64().unwrap()).collect()
    };
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=138").await), [130, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=120").await), [120, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=114").await), [114, 13]);
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,), (138,), (144,)]);
    let written = ladder
        .post("/v1/campaign", json!({ "road": 138, "stage": 138, "stars": 414, "identity": identity("G:bruno") }))
        .await;
    assert_eq!(written.1["rank"], 1);
}

/// The same export from a D1 that ran 019 as well: checked at 144, and Anna on Le Feste.
fn feste_export() -> String {
    fourth_road_export()
        .replace("BETWEEN 1 AND 138", "BETWEEN 1 AND 144")
        .replace("BETWEEN 0 AND 414", "BETWEEN 0 AND 432")
        .replace("VALUES(138);", "VALUES(138);\nINSERT INTO \"campaign_road\" (\"tables\") VALUES(144);")
        .replace("'G:anna',130,400", "'G:anna',141,420")
}

#[tokio::test]
async fn an_export_already_on_le_feste_keeps_every_table_past_the_fourth_road() {
    let dir = tempfile::tempdir().unwrap();
    let export = dir.path().join("scopa-d1.sql");
    std::fs::write(&export, feste_export()).unwrap();
    let into = dir.path().join("scopa.db");
    let report = import(&export, &into, false).await.unwrap();
    let notes: Vec<&String> = report.notes.iter().filter(|note| note.starts_with("campaign:")).collect();
    assert_eq!(notes, ["campaign: set 1 rows past 114 aside while 0003 ran"], "{:?}", report.notes);

    let ladder = serving(into).await;
    let stages = |board: serde_json::Value| -> Vec<i64> {
        board["top"].as_array().unwrap().iter().map(|row| row["stage"].as_i64().unwrap()).collect()
    };
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=144").await), [141, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=138").await), [138, 13]);
    assert_eq!(stages(ladder.get("/v1/campaign/board?road=120").await), [120, 13]);
    let roads: Vec<(i64,)> =
        sqlx::query_as("SELECT tables FROM campaign_road ORDER BY tables").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(roads, [(36,), (60,), (114,), (120,), (138,), (144,)]);
    let written = ladder
        .post("/v1/campaign", json!({ "road": 144, "stage": 144, "stars": 432, "identity": identity("G:bruno") }))
        .await;
    assert_eq!(written.1["rank"], 1);
}

#[tokio::test]
async fn migration_0003_carries_a_campaign_row_without_its_player_over() {
    let ladder = Ladder::new().await;
    // A row D1 let in without its player, on a database from before 0003.
    ladder
        .sql(
            "PRAGMA foreign_keys = OFF;
             INSERT INTO campaign_progress (player_id, stage, stars, updated_at) VALUES ('G:ghost', 40, 100, '2026-11-01');
             DELETE FROM _sqlx_migrations WHERE version = 3;
             PRAGMA foreign_keys = ON;",
        )
        .await;
    db::migrate(ladder.db()).await.unwrap();
    let rows: Vec<(String, i64)> =
        sqlx::query_as("SELECT player_id, stage FROM campaign_progress").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(rows, [("G:ghost".to_string(), 40)]);
}

#[tokio::test]
async fn migration_0004_carries_a_campaign_row_without_its_player_over() {
    let ladder = Ladder::new().await;
    // A row D1 let in without its player, on La Superba, on a database from before 0004.
    ladder
        .sql(
            "PRAGMA foreign_keys = OFF;
             INSERT INTO campaign_progress (player_id, stage, stars, updated_at) VALUES ('G:ghost', 118, 350, '2026-11-04');
             DELETE FROM _sqlx_migrations WHERE version = 4;
             PRAGMA foreign_keys = ON;",
        )
        .await;
    db::migrate(ladder.db()).await.unwrap();
    let rows: Vec<(String, i64)> =
        sqlx::query_as("SELECT player_id, stage FROM campaign_progress").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(rows, [("G:ghost".to_string(), 118)]);
}

#[tokio::test]
async fn migration_0005_carries_a_campaign_row_without_its_player_over() {
    let ladder = Ladder::new().await;
    // A row D1 let in without its player, on the fourth road, on a database from before 0005.
    ladder
        .sql(
            "PRAGMA foreign_keys = OFF;
             INSERT INTO campaign_progress (player_id, stage, stars, updated_at) VALUES ('G:ghost', 130, 400, '2026-12-03');
             DELETE FROM _sqlx_migrations WHERE version = 5;
             PRAGMA foreign_keys = ON;",
        )
        .await;
    db::migrate(ladder.db()).await.unwrap();
    let rows: Vec<(String, i64)> =
        sqlx::query_as("SELECT player_id, stage FROM campaign_progress").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(rows, [("G:ghost".to_string(), 130)]);
}

#[tokio::test]
async fn migration_0006_carries_a_campaign_row_without_its_player_over() {
    let ladder = Ladder::new().await;
    // A row D1 let in without its player, on Le Feste, on a database from before 0006.
    ladder
        .sql(
            "PRAGMA foreign_keys = OFF;
             INSERT INTO campaign_progress (player_id, stage, stars, updated_at) VALUES ('G:ghost', 141, 420, '2026-12-18');
             DELETE FROM _sqlx_migrations WHERE version = 6;
             PRAGMA foreign_keys = ON;",
        )
        .await;
    db::migrate(ladder.db()).await.unwrap();
    let rows: Vec<(String, i64)> =
        sqlx::query_as("SELECT player_id, stage FROM campaign_progress").fetch_all(ladder.db()).await.unwrap();
    assert_eq!(rows, [("G:ghost".to_string(), 141)]);
}
