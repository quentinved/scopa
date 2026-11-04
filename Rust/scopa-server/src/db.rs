//! One SQLite file in WAL mode, with the migrations built into the binary and run at start.
//!
//! D1 was SQLite, so the Worker's SQL runs here as it was written: `json_each`, `json_patch`,
//! `INSERT OR IGNORE` and upserts included. Foreign keys are enforced, as D1 enforces them.

use std::path::Path;
use std::time::Duration;

use sqlx::migrate::{MigrateError, Migrator};
use sqlx::sqlite::{SqliteConnectOptions, SqliteJournalMode, SqlitePool, SqlitePoolOptions, SqliteSynchronous};

pub static MIGRATOR: Migrator = sqlx::migrate!("./migrations");

/// Opens (or creates) the database. Writers queue on SQLite's lock for up to five seconds.
pub async fn open(path: &Path) -> Result<SqlitePool, sqlx::Error> {
    let options = SqliteConnectOptions::new()
        .filename(path)
        .create_if_missing(true)
        .journal_mode(SqliteJournalMode::Wal)
        .synchronous(SqliteSynchronous::Normal)
        .busy_timeout(Duration::from_secs(5))
        .foreign_keys(true);
    SqlitePoolOptions::new().max_connections(8).connect_with(options).await
}

/// Runs what this binary has not yet run. A migration from a newer binary that this one does
/// not know is let be, so a rollback to the previous binary still starts: migrations here are
/// additive, as the wire is.
pub async fn migrate(pool: &SqlitePool) -> Result<(), MigrateError> {
    let mut migrator = sqlx::migrate!("./migrations");
    migrator.set_ignore_missing(true);
    migrator.run(pool).await
}

/// A consistent copy of the live database, safe while it serves: `VACUUM INTO`.
pub async fn backup(pool: &SqlitePool, destination: &Path) -> Result<(), sqlx::Error> {
    let path = destination.to_string_lossy().to_string();
    sqlx::query("VACUUM INTO ?1").bind(path).execute(pool).await?;
    Ok(())
}
