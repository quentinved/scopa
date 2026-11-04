//! The server's settings: `scopa.toml`, then `SCOPA_*` environment variables over it. Every
//! value has a default, so an empty file is a working local server; the comments in
//! `scopa.toml` say which ones must be decided before going live.

use std::path::{Path, PathBuf};

use serde::Deserialize;

#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    /// Where the HTTP server listens. Caddy sits in front, so loopback by default.
    pub listen: String,
    /// Prometheus text at `/metrics`, loopback only. Empty turns it off.
    pub metrics_listen: String,
    pub database: PathBuf,
    /// The origin links are built on: invitations, and nothing else yet.
    pub public_url: String,
    /// Hosts the old Worker answered on. A request forwarded from one of them by the proxy
    /// gets its invitation links on that host, the only one an old build's entitlement knows.
    pub legacy_hosts: Vec<String>,
    /// Shared with the proxy Worker, which sends it in `X-Scopa-Proxy`. Only then is its
    /// `X-Client-IP` believed. Set it in the environment, never in this file.
    pub proxy_secret: String,
    /// `json` for journald, `pretty` for a terminal.
    pub log_format: String,
    pub game_center: GameCenter,
    pub links: Links,
    pub rooms: Rooms,
    pub queue: Queue,
    pub clients: Clients,
    pub ranked: Ranked,
    pub palio: Palio,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct GameCenter {
    /// Only signatures made for this app are accepted.
    pub bundle_id: String,
    /// Signatures older than this are refused, so a captured one cannot be replayed for long.
    pub max_signature_age_seconds: f64,
    /// Apple's certificates are fetched once per URL and kept this long.
    pub certificate_cache_hours: u64,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Links {
    /// Team id and bundle id, as the association file wants them.
    pub apple_app_ids: Vec<String>,
    /// "https://apps.apple.com/app/id…": the invitation page's button. Empty, it says the
    /// app is on the App Store instead.
    pub app_store_url: String,
    /// The Play listing, for when Android ships. Empty leaves it off the page.
    pub play_store_url: String,
    pub android_package: String,
    /// SHA-256 fingerprints of the Android signing key, for `assetlinks.json`.
    pub android_cert_sha256: Vec<String>,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Rooms {
    /// A room is gone after this whether or not anybody said goodbye.
    pub lifetime_hours: u64,
    /// An empty room is swept this long after the last person left.
    pub empty_grace_minutes: u64,
    pub sweep_minutes: u64,
    pub max_message_bytes: usize,
    /// Per socket, averaged over five seconds.
    pub messages_per_second: u32,
    /// A socket that sends nothing for this long, not even the app's 25 s ping, is dead.
    pub idle_timeout_seconds: u64,
    /// Tables open at once, past which `/v1/rooms` answers 503.
    pub max_rooms: usize,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Queue {
    /// The app polls every 1.5 s; a search that stops polling is gone after this.
    pub stale_ms: i64,
    /// A pairing is kept this long so a late poll still learns where to sit.
    pub paired_ms: i64,
}

/// The minimum builds, by `X-Scopa-Client`. Below one, HTTP answers 426 `{"error":"update"}`
/// and a socket closes with 4026. Zero lets every build in, and builds that send no header
/// (1.5 and older) are always let in: they have no card to show.
#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Clients {
    pub minimum_ios_build: u32,
    pub minimum_android_build: u32,
}

/// Ranked as the server will host it (M5). Read now so the file is final; nothing in M0–M2
/// hosts a ranked table yet.
#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Ranked {
    /// With no turn clock, the server plays for a seat after this long.
    pub idle_limit_seconds: u64,
    /// After this many in a row, the bot covers the seat until a move or a join.
    pub idle_turns_before_bot: u32,
    /// A human gone this soon after the first deal calls the game off.
    pub early_leave_window_seconds: u64,
    /// Early leaves a day that cost nothing; past them a leave is a loss.
    pub free_early_leaves_per_day: u32,
}

/// The monthly tug-of-war between platforms (M6). Read now so the file is final.
#[derive(Clone, Debug, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Palio {
    /// The two contrade, iOS's first. The iOS build never names the other platform.
    pub sides: [String; 2],
    /// Under this many counted games in a month, nobody wins it.
    pub minimum_games: u32,
    /// Counted games a day between the same two accounts.
    pub games_per_pair_per_day: u32,
}

impl Default for Config {
    fn default() -> Self {
        Config {
            listen: "127.0.0.1:8080".into(),
            metrics_listen: "127.0.0.1:9090".into(),
            database: PathBuf::from("scopa.db"),
            public_url: "https://scopa.example.com".into(),
            legacy_hosts: vec!["scopa-ladder.quentin-vedrenne.workers.dev".into()],
            proxy_secret: String::new(),
            log_format: "json".into(),
            game_center: GameCenter::default(),
            links: Links::default(),
            rooms: Rooms::default(),
            queue: Queue::default(),
            clients: Clients::default(),
            ranked: Ranked::default(),
            palio: Palio::default(),
        }
    }
}

impl Default for GameCenter {
    fn default() -> Self {
        GameCenter {
            bundle_id: "com.quentinvedrenne.scopa".into(),
            max_signature_age_seconds: 3600.0,
            certificate_cache_hours: 24,
        }
    }
}

impl Default for Links {
    fn default() -> Self {
        Links {
            apple_app_ids: vec!["7WBNUC3KR9.com.quentinvedrenne.scopa".into()],
            app_store_url: String::new(),
            play_store_url: String::new(),
            android_package: "com.quentinvedrenne.scopa".into(),
            android_cert_sha256: Vec::new(),
        }
    }
}

impl Default for Rooms {
    fn default() -> Self {
        Rooms {
            lifetime_hours: 12,
            empty_grace_minutes: 30,
            sweep_minutes: 10,
            max_message_bytes: 64 * 1024,
            messages_per_second: 40,
            idle_timeout_seconds: 90,
            max_rooms: 5_000,
        }
    }
}

impl Default for Queue {
    fn default() -> Self {
        Queue { stale_ms: 8_000, paired_ms: 30_000 }
    }
}

impl Default for Ranked {
    fn default() -> Self {
        Ranked {
            idle_limit_seconds: 60,
            idle_turns_before_bot: 3,
            early_leave_window_seconds: 120,
            free_early_leaves_per_day: 3,
        }
    }
}

impl Default for Palio {
    fn default() -> Self {
        Palio { sides: ["Mela".into(), "Verde".into()], minimum_games: 30, games_per_pair_per_day: 3 }
    }
}

#[derive(Debug, thiserror::Error)]
pub enum ConfigError {
    #[error("reading {0}: {1}")]
    Read(PathBuf, std::io::Error),
    #[error("{0}: {1}")]
    Parse(PathBuf, toml::de::Error),
    #[error("{0} is not a number: {1}")]
    Number(&'static str, String),
}

impl Config {
    /// The file, if there is one, then the environment over it.
    pub fn load(path: Option<&Path>) -> Result<Config, ConfigError> {
        let mut config = match path {
            Some(path) => Self::from_file(path)?,
            None => Config::default(),
        };
        config.apply_env(|key| std::env::var(key).ok())?;
        Ok(config)
    }

    pub fn from_file(path: &Path) -> Result<Config, ConfigError> {
        let text = std::fs::read_to_string(path).map_err(|error| ConfigError::Read(path.into(), error))?;
        toml::from_str(&text).map_err(|error| ConfigError::Parse(path.into(), error))
    }

    /// The settings that differ between boxes, and the one secret.
    pub fn apply_env(&mut self, var: impl Fn(&str) -> Option<String>) -> Result<(), ConfigError> {
        let text = |key: &str, slot: &mut String| {
            if let Some(value) = var(key) {
                *slot = value;
            }
        };
        text("SCOPA_LISTEN", &mut self.listen);
        text("SCOPA_METRICS_LISTEN", &mut self.metrics_listen);
        text("SCOPA_PUBLIC_URL", &mut self.public_url);
        text("SCOPA_PROXY_SECRET", &mut self.proxy_secret);
        text("SCOPA_LOG_FORMAT", &mut self.log_format);
        text("SCOPA_BUNDLE_ID", &mut self.game_center.bundle_id);
        if let Some(path) = var("SCOPA_DATABASE") {
            self.database = PathBuf::from(path);
        }
        if let Some(age) = var("SCOPA_MAX_SIGNATURE_AGE_SECONDS") {
            self.game_center.max_signature_age_seconds =
                age.parse().map_err(|_| ConfigError::Number("SCOPA_MAX_SIGNATURE_AGE_SECONDS", age))?;
        }
        Ok(())
    }

    /// The public origin without a trailing slash.
    pub fn origin(&self) -> &str {
        self.public_url.trim_end_matches('/')
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_shipped_file_is_the_defaults_with_its_comments() {
        let shipped = Config::from_file(&PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("scopa.toml")).unwrap();
        let defaults = Config::default();
        assert_eq!(format!("{shipped:?}"), format!("{defaults:?}"));
    }

    #[test]
    fn the_environment_wins() {
        let mut config = Config::default();
        config
            .apply_env(|key| match key {
                "SCOPA_PUBLIC_URL" => Some("https://scopa.test/".into()),
                "SCOPA_DATABASE" => Some("/tmp/x.db".into()),
                _ => None,
            })
            .unwrap();
        assert_eq!(config.origin(), "https://scopa.test");
        assert_eq!(config.database, PathBuf::from("/tmp/x.db"));
        assert!(config.apply_env(|key| (key == "SCOPA_MAX_SIGNATURE_AGE_SECONDS").then(|| "soon".into())).is_err());
    }
}
