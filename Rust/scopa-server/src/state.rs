//! What every route shares: the settings, the database, the clock, Game Center's verifier,
//! and the in-memory parts (presence, the tables, the ranked queue, the counters).

use std::sync::Arc;
use std::time::Duration;

use chrono::{DateTime, Utc};
use serde_json::Value;
use sqlx::SqlitePool;

use crate::config::Config;
use crate::error::ApiError;
use crate::gamecenter::{Fetch, Verifier};
use crate::metrics::Metrics;
use crate::presence::Presence;
use crate::queue::Queue;
use crate::rooms::Rooms;
use crate::time::{Clock, iso, millis};

pub struct App {
    pub config: Config,
    pub db: SqlitePool,
    pub clock: Clock,
    pub verifier: Verifier,
    pub presence: Presence,
    pub rooms: Rooms,
    pub queue: Queue,
    pub metrics: Arc<Metrics>,
}

pub type Shared = Arc<App>;

impl App {
    /// Everything but the network: certificates come from `fetch` and time from `clock`.
    pub fn new(config: Config, db: SqlitePool, fetch: Fetch, clock: Clock) -> Shared {
        let game_center = &config.game_center;
        let verifier = Verifier::new(
            game_center.bundle_id.clone(),
            game_center.max_signature_age_seconds,
            Duration::from_secs(game_center.certificate_cache_hours * 3600),
            fetch,
        );
        let metrics = Arc::new(Metrics::default());
        let rooms = Rooms::new(config.rooms.clone(), db.clone(), clock.clone(), metrics.clone());
        let queue = Queue::new(config.queue.clone());
        Arc::new(App { config, db, clock, verifier, presence: Presence::default(), rooms, queue, metrics })
    }

    pub fn now(&self) -> DateTime<Utc> {
        (self.clock)()
    }

    /// `new Date().toISOString()`.
    pub fn stamp(&self) -> String {
        iso(self.now())
    }

    /// Checks the body's `identity`, as `verifyIdentity(body.identity, …)` did.
    pub async fn verify(&self, body: &Value) -> Result<(), ApiError> {
        let verdict = self.verifier.verify(body.get("identity"), millis(self.now())).await;
        if matches!(verdict, Err(ApiError::Identity(_))) {
            self.metrics.identity_refused();
        }
        verdict
    }
}
