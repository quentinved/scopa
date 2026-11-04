//! `scopa-server`: serve, migrate, back up, or import the Worker's D1 database.

use std::net::SocketAddr;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use axum::ServiceExt;
use axum::routing::get;
use clap::{Parser, Subcommand};
use scopa_server::config::Config;
use scopa_server::gamecenter::Verifier;
use scopa_server::state::App;
use scopa_server::{db, http, import, time};
use tracing_subscriber::EnvFilter;

#[derive(Parser)]
#[command(version, about = "Scopa's game server")]
struct Cli {
    /// The settings file. Without one the defaults hold, and `SCOPA_*` variables override both.
    #[arg(long, short, env = "SCOPA_CONFIG", global = true)]
    config: Option<PathBuf>,
    #[command(subcommand)]
    command: Option<Command>,
}

#[derive(Subcommand)]
enum Command {
    /// Migrate, put open tables back, and serve (the default).
    Serve,
    /// Run the migrations built into this binary, then stop.
    Migrate,
    /// A consistent copy of the live database, safe while it serves (`VACUUM INTO`).
    Backup { destination: PathBuf },
    /// Turn a `wrangler d1 export` dump (.sql) or a JSON export into a database file.
    #[command(name = "import-d1")]
    ImportD1 {
        export: PathBuf,
        /// Where to write it. Defaults to the configured database.
        #[arg(long)]
        into: Option<PathBuf>,
        /// Replace a file that is already there. Stop the server first.
        #[arg(long)]
        force: bool,
    },
}

fn main() -> ExitCode {
    let cli = Cli::parse();
    let config = match Config::load(cli.config.as_deref()) {
        Ok(config) => config,
        Err(error) => {
            eprintln!("scopa-server: {error}");
            return ExitCode::from(78);
        }
    };
    init_logging(&config);
    let runtime = tokio::runtime::Builder::new_multi_thread().enable_all().build().expect("a tokio runtime");
    let outcome = runtime.block_on(async {
        match cli.command.unwrap_or(Command::Serve) {
            Command::Serve => serve(config).await,
            Command::Migrate => migrate(&config).await,
            Command::Backup { destination } => backup(&config, &destination).await,
            Command::ImportD1 { export, into, force } => {
                import_d1(&export, &into.unwrap_or(config.database), force).await
            }
        }
    });
    match outcome {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            tracing::error!(%error, "stopped");
            eprintln!("scopa-server: {error}");
            ExitCode::FAILURE
        }
    }
}

type Outcome = Result<(), Box<dyn std::error::Error>>;

fn init_logging(config: &Config) {
    let filter = EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info"));
    let builder = tracing_subscriber::fmt().with_env_filter(filter).with_writer(std::io::stderr);
    if config.log_format == "pretty" {
        builder.init();
    } else {
        builder.json().flatten_event(true).with_current_span(false).init();
    }
}

async fn serve(config: Config) -> Outcome {
    let pool = db::open(&config.database).await?;
    db::migrate(&pool).await?;
    let app = App::new(config.clone(), pool, Verifier::apple(), time::system_clock());
    let restored = app.rooms.restore().await?;
    if !config.metrics_listen.is_empty() {
        let metrics = app.clone();
        let router = axum::Router::new()
            .route("/metrics", get(move || async move { metrics.metrics.render(metrics.presence.len()) }));
        let listener = tokio::net::TcpListener::bind(&config.metrics_listen).await?;
        tokio::spawn(async move { axum::serve(listener, router).await });
    }
    let listener = tokio::net::TcpListener::bind(&config.listen).await?;
    tracing::info!(listen = %config.listen, database = %config.database.display(), restored, "serving");
    let service = http::app(app.clone()).into_make_service_with_connect_info::<SocketAddr>();
    axum::serve(listener, service).with_graceful_shutdown(shutdown()).await?;
    tracing::info!(sockets = app.metrics.sockets(), "stopped; open tables come back on the next start");
    Ok(())
}

/// SIGTERM from systemd, or ^C at a terminal.
async fn shutdown() {
    let interrupt = tokio::signal::ctrl_c();
    #[cfg(unix)]
    {
        let mut terminate =
            tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate()).expect("a SIGTERM handler");
        tokio::select! {
            _ = interrupt => {},
            _ = terminate.recv() => {},
        }
    }
    #[cfg(not(unix))]
    let _ = interrupt.await;
}

async fn migrate(config: &Config) -> Outcome {
    let pool = db::open(&config.database).await?;
    db::migrate(&pool).await?;
    println!("{} is at the latest schema", config.database.display());
    Ok(())
}

async fn backup(config: &Config, destination: &Path) -> Outcome {
    let pool = db::open(&config.database).await?;
    db::backup(&pool, destination).await?;
    println!("{} copied to {}", config.database.display(), destination.display());
    Ok(())
}

async fn import_d1(export: &Path, into: &Path, force: bool) -> Outcome {
    let report = import::import(export, into, force).await?;
    for note in &report.notes {
        println!("note: {note}");
    }
    for (table, rows) in &report.tables {
        println!("{table:>24}  {rows}");
    }
    println!("imported {} into {}", export.display(), into.display());
    Ok(())
}
