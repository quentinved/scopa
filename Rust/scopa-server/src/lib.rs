//! Scopa's game server: one binary on one box, replacing the Cloudflare Worker in `Server/`.
//!
//! It answers every `/v1` route the Worker did with the same JSON and status codes, keeps the
//! same SQLite schema (D1 was SQLite), and runs the relay tables and the ranked queue that
//! were Durable Objects as in-process actors. See `Docs/MultiplayerServer.md` for where it
//! goes next: tables the server hosts, and cross-play.

pub mod body;
pub mod config;
pub mod db;
pub mod error;
pub mod gamecenter;
pub mod http;
pub mod import;
pub mod ladder;
pub mod metrics;
pub mod pages;
pub mod presence;
pub mod queue;
pub mod rooms;
pub mod state;
pub mod time;

pub use http::{App, app, router};
pub use state::{App as AppState, Shared};
