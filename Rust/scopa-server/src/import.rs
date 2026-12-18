//! `scopa-server import-d1`: the live D1 database, as `wrangler d1 export` wrote it, into a
//! fresh SQLite file the server can open.
//!
//! A live D1 can lag `schema.sql` (the notes show 014 and 015 pending at times), so the export
//! is brought level before the baseline migration runs: the `ALTER TABLE`s of 001, 004 and 014
//! are applied only for columns that are missing, since they cannot run twice; then 012 only on
//! a campaign board still counted in thirty, and 015 only on one still checked at thirty-six,
//! in that order, because 012 run after 015 would put the old checks back. Those two are the
//! Worker's own files, copied into `legacy/`. The third road's widening (the Worker's 016) is
//! migration 0003 here, La Superba's (the Worker's 017) is 0004, the fourth road's (the
//! Worker's 018) is 0005 and Le Feste's (the Worker's 019) is 0006, so they run with the rest,
//! on a board D1 widened already or not; the rows past 114 wait outside the board while 0003,
//! 0004 and 0005, whose checks stop at 114, 120 and 138, run. Cloudflare's `_cf_*` tables are dropped.
//!
//! The target is written beside itself and renamed into place at the end, and an existing file
//! is never overwritten without `--force`, so a live database cannot be clobbered by mistake.

use std::path::{Path, PathBuf};

use serde_json::Value;
use sqlx::sqlite::{SqliteConnectOptions, SqliteJournalMode, SqlitePoolOptions};
use sqlx::{Connection, Row, SqliteConnection, SqlitePool};

use crate::db;

pub const LEGACY_010: &str = include_str!("../legacy/010-campaign.sql");
pub const LEGACY_012: &str = include_str!("../legacy/012-campaign-piemonte.sql");
pub const LEGACY_015: &str = include_str!("../legacy/015-campaign-second-road.sql");

/// Columns `ratings` gained after it was first made, with the statement that adds each.
const RATING_COLUMNS: [(&str, &str); 5] = [
    ("season", "ALTER TABLE ratings ADD COLUMN season TEXT NOT NULL DEFAULT ''"),
    ("streak", "ALTER TABLE ratings ADD COLUMN streak INTEGER NOT NULL DEFAULT 0"),
    ("broken_run", "ALTER TABLE ratings ADD COLUMN broken_run INTEGER NOT NULL DEFAULT 0"),
    ("broken_game", "ALTER TABLE ratings ADD COLUMN broken_game TEXT"),
    ("run_kept", "ALTER TABLE ratings ADD COLUMN run_kept INTEGER NOT NULL DEFAULT 0"),
];

#[derive(Debug, thiserror::Error)]
pub enum ImportError {
    #[error("{0} already exists; pass --force to replace it (stop the server first)")]
    Exists(PathBuf),
    #[error("reading {0}: {1}")]
    Read(PathBuf, std::io::Error),
    #[error("{0} is neither a .sql export nor a .json one")]
    Format(PathBuf),
    #[error("the JSON export is not an object of tables: {0}")]
    Json(String),
    #[error("database: {0}")]
    Database(#[from] sqlx::Error),
    #[error("migrations: {0}")]
    Migrate(#[from] sqlx::migrate::MigrateError),
    #[error("the imported schema still differs from the baseline: {0}")]
    Schema(String),
    #[error("integrity check failed: {0}")]
    Integrity(String),
    #[error("{0}")]
    Io(#[from] std::io::Error),
}

/// What was imported: rows per table, and what was done to bring the schema level.
#[derive(Debug, Default)]
pub struct Report {
    pub tables: Vec<(String, i64)>,
    pub notes: Vec<String>,
}

pub async fn import(source: &Path, into: &Path, force: bool) -> Result<Report, ImportError> {
    if into.exists() && !force {
        return Err(ImportError::Exists(into.into()));
    }
    let text = std::fs::read_to_string(source).map_err(|error| ImportError::Read(source.into(), error))?;
    let staging = into.with_extension("importing");
    remove_database(&staging)?;
    let options = SqliteConnectOptions::new()
        .filename(&staging)
        .create_if_missing(true)
        .journal_mode(SqliteJournalMode::Delete)
        .foreign_keys(false);
    let pool = SqlitePoolOptions::new().max_connections(1).connect_with(options).await?;
    let mut report = Report::default();
    match source.extension().and_then(|extension| extension.to_str()) {
        Some("sql") => load_sql(&pool, &text, &mut report).await?,
        Some("json") => load_json(&pool, &text, &mut report).await?,
        _ => return Err(ImportError::Format(source.into())),
    }
    check(&pool, &mut report).await?;
    sqlx::query("PRAGMA journal_mode = WAL").execute(&pool).await?;
    pool.close().await;
    remove_database(into)?;
    std::fs::rename(&staging, into)?;
    Ok(report)
}

fn remove_database(path: &Path) -> std::io::Result<()> {
    for suffix in ["", "-wal", "-shm"] {
        let file = PathBuf::from(format!("{}{suffix}", path.display()));
        if file.exists() {
            std::fs::remove_file(file)?;
        }
    }
    Ok(())
}

/// A `wrangler d1 export` dump: run as it is, then brought level and migrated.
async fn load_sql(pool: &SqlitePool, dump: &str, report: &mut Report) -> Result<(), ImportError> {
    sqlx::raw_sql(dump).execute(pool).await?;
    let mut conn = pool.acquire().await?;
    drop_cloudflare_tables(&mut conn, report).await?;
    level(&mut conn, report).await?;
    drop(conn);
    db::migrate(pool).await?;
    put_superba_back(&mut *pool.acquire().await?).await?;
    Ok(())
}

/// `{"table": [rows…]}`, each table's value either the rows or wrangler's `--json` answer
/// (`[{"results": [rows…]}]`), loaded into the baseline schema.
async fn load_json(pool: &SqlitePool, text: &str, report: &mut Report) -> Result<(), ImportError> {
    let tables: serde_json::Map<String, Value> = match serde_json::from_str(text) {
        Ok(Value::Object(tables)) => tables,
        Ok(_) => return Err(ImportError::Json("the top level is not an object".into())),
        Err(error) => return Err(ImportError::Json(error.to_string())),
    };
    db::migrate(pool).await?;
    let mut conn = pool.acquire().await?;
    let counted_in_36 =
        rows_of(tables.get("campaign_road")).iter().any(|row| row.get("tables").and_then(Value::as_i64) == Some(36));
    for (table, rows) in &tables {
        if table.starts_with("_cf_") || table.starts_with("sqlite_") || table == "_sqlx_migrations" {
            continue;
        }
        for row in rows_of(Some(rows)) {
            insert_row(&mut conn, table, row).await?;
        }
    }
    if tables.contains_key("campaign_progress") && !counted_in_36 {
        sqlx::query("UPDATE campaign_progress SET stage = stage + 6 WHERE stage > 6").execute(&mut *conn).await?;
        report.notes.push("campaign: renumbered a board counted in thirty, as 012 does".into());
    }
    Ok(())
}

fn rows_of(value: Option<&Value>) -> Vec<&serde_json::Map<String, Value>> {
    let Some(Value::Array(items)) = value else { return Vec::new() };
    let wrangler = items.iter().all(|item| item.get("results").is_some()) && !items.is_empty();
    let rows: Vec<&Value> = match wrangler {
        true => items.iter().filter_map(|item| item.get("results")?.as_array()).flatten().collect(),
        false => items.iter().collect(),
    };
    rows.into_iter().filter_map(Value::as_object).collect()
}

async fn insert_row(
    conn: &mut SqliteConnection,
    table: &str,
    row: &serde_json::Map<String, Value>,
) -> sqlx::Result<()> {
    let columns: Vec<String> = row.keys().map(|column| format!("\"{}\"", column.replace('"', "\"\""))).collect();
    let marks: Vec<String> = (1..=row.len()).map(|at| format!("?{at}")).collect();
    let sql = format!(
        "INSERT OR IGNORE INTO \"{}\" ({}) VALUES ({})",
        table.replace('"', "\"\""),
        columns.join(", "),
        marks.join(", ")
    );
    let mut query = sqlx::query(&sql);
    for value in row.values() {
        query = match value {
            Value::Null => query.bind(None::<String>),
            Value::Bool(flag) => query.bind(i64::from(*flag)),
            Value::Number(number) => match number.as_i64() {
                Some(whole) => query.bind(whole),
                None => query.bind(number.as_f64()),
            },
            Value::String(text) => query.bind(text.clone()),
            other => query.bind(other.to_string()),
        };
    }
    query.execute(conn).await?;
    Ok(())
}

async fn drop_cloudflare_tables(conn: &mut SqliteConnection, report: &mut Report) -> sqlx::Result<()> {
    let names: Vec<(String,)> =
        sqlx::query_as("SELECT name FROM sqlite_master WHERE type = 'table' AND name LIKE '\\_cf\\_%' ESCAPE '\\'")
            .fetch_all(&mut *conn)
            .await?;
    for (name,) in names {
        sqlx::query(&format!("DROP TABLE \"{name}\"")).execute(&mut *conn).await?;
        report.notes.push(format!("dropped Cloudflare's {name}"));
    }
    Ok(())
}

async fn table_exists(conn: &mut SqliteConnection, name: &str) -> sqlx::Result<bool> {
    let row: Option<(i64,)> = sqlx::query_as("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?1")
        .bind(name)
        .fetch_optional(&mut *conn)
        .await?;
    Ok(row.is_some())
}

async fn columns_of(conn: &mut SqliteConnection, table: &str) -> sqlx::Result<Vec<String>> {
    let rows = sqlx::query(&format!("PRAGMA table_info(\"{table}\")")).fetch_all(&mut *conn).await?;
    Ok(rows.iter().map(|row| row.get::<String, _>("name")).collect())
}

/// Brings an export from an older D1 up to the shape `schema.sql` describes.
pub async fn level(conn: &mut SqliteConnection, report: &mut Report) -> sqlx::Result<()> {
    if table_exists(conn, "ratings").await? {
        let present = columns_of(conn, "ratings").await?;
        for (column, statement) in RATING_COLUMNS {
            if !present.iter().any(|known| known == column) {
                sqlx::query(statement).execute(&mut *conn).await?;
                report.notes.push(format!("ratings: added {column}"));
            }
        }
    }
    level_campaign(conn, report).await
}

/// 012 for a board still counted in thirty, then 015 for one still checked at thirty-six. A
/// board checked at sixty, at 114 because D1 ran 016, at 120 because it ran 017 too, at 138
/// because it ran 018 as well, or at 144 because it ran 019, is left alone (015 would narrow it
/// back, or fail on its rows past sixty); migrations 0003 to 0006 take any of them to 144, once
/// the rows past 114 are set aside from the narrower checks of 0003, 0004 and 0005.
pub async fn level_campaign(conn: &mut SqliteConnection, report: &mut Report) -> sqlx::Result<()> {
    if !table_exists(conn, "campaign_progress").await? {
        return Ok(());
    }
    let counted_in_36 = table_exists(conn, "campaign_road").await?
        && sqlx::query("SELECT 1 FROM campaign_road WHERE tables = 36").fetch_optional(&mut *conn).await?.is_some();
    if !counted_in_36 {
        run_legacy(conn, LEGACY_012).await?;
        report.notes.push("campaign: ran 012 (Piemonte's renumbering)".into());
    }
    let (shape,): (String,) =
        sqlx::query_as("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'campaign_progress'")
            .fetch_one(&mut *conn)
            .await?;
    let past_114 = ["BETWEEN 1 AND 120", "BETWEEN 1 AND 138", "BETWEEN 1 AND 144"];
    let widened =
        ["BETWEEN 1 AND 60", "BETWEEN 1 AND 114"].iter().chain(&past_114).any(|checks| shape.contains(checks));
    if !widened {
        run_legacy(conn, LEGACY_015).await?;
        report.notes.push("campaign: ran 015 (the second road's sixty tables)".into());
    }
    if past_114.iter().any(|checks| shape.contains(checks)) {
        set_superba_aside(conn, report).await?;
    }
    Ok(())
}

/// Where La Superba's rows, the fourth road's and Le Feste's wait while migrations 0003, 0004
/// and 0005, which check the board at 114, 120 and 138, run.
const SUPERBA_ASIDE: &str = "campaign_progress_superba";

/// The rows past the third road's 114 tables, out of the board until 0006 has widened it.
async fn set_superba_aside(conn: &mut SqliteConnection, report: &mut Report) -> sqlx::Result<()> {
    sqlx::raw_sql(&format!(
        "CREATE TABLE {SUPERBA_ASIDE} AS SELECT * FROM campaign_progress WHERE stage > 114 OR stars > 342;
         DELETE FROM campaign_progress WHERE stage > 114 OR stars > 342;"
    ))
    .execute(&mut *conn)
    .await?;
    let (rows,): (i64,) =
        sqlx::query_as(&format!("SELECT COUNT(*) FROM {SUPERBA_ASIDE}")).fetch_one(&mut *conn).await?;
    if rows > 0 {
        report.notes.push(format!("campaign: set {rows} rows past 114 aside while 0003 ran"));
    }
    Ok(())
}

/// Back onto the board, now that 0006 checks it at 144.
async fn put_superba_back(conn: &mut SqliteConnection) -> sqlx::Result<()> {
    if !table_exists(conn, SUPERBA_ASIDE).await? {
        return Ok(());
    }
    let columns = "player_id, stage, stars, mark, livery, cornice, updated_at";
    sqlx::raw_sql(&format!(
        "INSERT INTO campaign_progress ({columns}) SELECT {columns} FROM {SUPERBA_ASIDE};
         DROP TABLE {SUPERBA_ASIDE};"
    ))
    .execute(&mut *conn)
    .await?;
    Ok(())
}

/// A Worker migration file, statement by statement as SQLite parses it: some of their comments
/// have semicolons in them.
pub async fn run_legacy(conn: &mut SqliteConnection, file: &str) -> sqlx::Result<()> {
    sqlx::raw_sql(file).execute(&mut *conn).await?;
    Ok(())
}

/// The schema matches a fresh baseline's, the file is sound, and what the foreign keys say.
async fn check(pool: &SqlitePool, report: &mut Report) -> Result<(), ImportError> {
    let mut conn = pool.acquire().await?;
    let mut fresh = SqliteConnection::connect("sqlite::memory:").await?;
    db::MIGRATOR.run(&mut fresh).await?;
    let tables: Vec<(String,)> =
        sqlx::query_as("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != '_sqlx_migrations' ORDER BY name")
            .fetch_all(&mut fresh)
            .await?;
    for (table,) in &tables {
        let wanted = columns_of(&mut fresh, table).await?;
        let present = columns_of(&mut conn, table).await?;
        if let Some(missing) = wanted.iter().find(|column| !present.contains(column)) {
            return Err(ImportError::Schema(format!("{table} has no {missing}")));
        }
        let (rows,): (i64,) =
            sqlx::query_as(&format!("SELECT COUNT(*) FROM \"{table}\"")).fetch_one(&mut *conn).await?;
        report.tables.push((table.clone(), rows));
    }
    let (integrity,): (String,) = sqlx::query_as("PRAGMA integrity_check").fetch_one(&mut *conn).await?;
    if integrity != "ok" {
        return Err(ImportError::Integrity(integrity));
    }
    let orphans = sqlx::query("PRAGMA foreign_key_check").fetch_all(&mut *conn).await?.len();
    if orphans > 0 {
        report
            .notes
            .push(format!("{orphans} rows point at a player that is not there (D1 let them in; left as they are)"));
    }
    Ok(())
}
