//! The router, and the Worker's habits around it: paths are matched with empty segments
//! dropped, so a trailing or doubled slash is tolerated; anything unknown, or known under
//! another method, is a 404 `{"error": "not found"}`; and builds below the configured minimum
//! are told to update.

use std::net::SocketAddr;
use std::time::Instant;

use axum::Router;
use axum::body::Body;
use axum::extract::{ConnectInfo, Request, State};
use axum::http::{HeaderMap, Method, Uri, header};
use axum::middleware::{self, Next};
use axum::response::Response;
use axum::routing::{any, get, post};
use serde_json::json;
use tower::util::MapRequest;

use crate::config::Config;
use crate::error::{answer, ok};
use crate::ladder::{account, campaign, codes, coupons, daily, gifts, ranked, season, weekly, wheel};
use crate::state::Shared;
use crate::{pages, presence, queue, rooms};

/// The whole server as one service: the router behind the path normalisation.
pub type App = MapRequest<Router, fn(Request) -> Request>;

pub fn app(state: Shared) -> App {
    tower::ServiceBuilder::new().map_request(normalise_path as fn(Request) -> Request).service(router(state))
}

pub fn router(state: Shared) -> Router {
    Router::new()
        .route("/v1/daily", post(daily::post))
        .route("/v1/daily/{day}", get(daily::board))
        .route("/v1/weekly", post(weekly::post))
        .route("/v1/weekly/{week}", get(weekly::board))
        .route("/v1/ranked", post(ranked::post_ranked))
        .route("/v1/ranked/claim", post(ranked::post_claim))
        .route("/v1/ranked/house", post(ranked::post_house))
        .route("/v1/ranked/keep-run", post(ranked::post_keep_run))
        .route("/v1/ranked/queue", post(queue::seek))
        .route("/v1/ranked/queue/leave", post(queue::leave))
        .route("/v1/ranked/queue/follow", post(queue::follow))
        .route("/v1/ranked/board", get(season::board))
        .route("/v1/ranked/board/friends", post(season::friends))
        .route("/v1/players/{id}/rank", get(ranked::get_rank))
        .route("/v1/profile/read", post(account::read))
        .route("/v1/profile/write", post(account::write))
        .route("/v1/online", get(presence::online))
        .route("/v1/presence", post(presence::post))
        .route("/v1/presence/leave", post(presence::leave))
        .route("/v1/codes/redeem", post(codes::redeem))
        .route("/v1/coupons/redeem", post(coupons::redeem))
        .route("/v1/gifts", get(gifts::open))
        .route("/v1/gifts/send", post(gifts::send))
        .route("/v1/gifts/collect", post(gifts::collect))
        .route("/v1/campaign", post(campaign::post))
        .route("/v1/campaign/board", get(campaign::board))
        .route("/v1/campaign/board/friends", post(campaign::friends))
        .route("/v1/campaign/stages", post(campaign::stages))
        .route("/v1/wheel/today", post(wheel::today))
        .route("/v1/health", get(health))
        .route("/health", get(health))
        .route("/v1/rooms", post(rooms::open_room))
        .route("/v1/rooms/{code}", any(rooms::room_status))
        .route("/v1/rooms/{code}/{*rest}", any(rooms::room_leaf))
        .route("/.well-known/apple-app-site-association", get(pages::site_association))
        .route("/.well-known/assetlinks.json", get(pages::asset_links))
        .route("/j", get(pages::invite_bare))
        .route("/j/{code}", get(pages::invite_code))
        .route("/j/{code}/{*rest}", get(pages::invite_code))
        .route("/privacy", get(pages::privacy))
        .route("/support", get(pages::support))
        .fallback(fallback)
        .method_not_allowed_fallback(not_found)
        .layer(middleware::from_fn_with_state(state.clone(), gate))
        .with_state(state)
}

async fn health() -> crate::error::Reply {
    ok(&json!({ "ok": true }))
}

async fn not_found() -> Response {
    answer(404, &json!({ "error": "not found" }))
}

/// The Worker matched `/j` with no end anchor, so `/jxyz` was an invitation with no code.
async fn fallback(state: State<Shared>, method: Method, uri: Uri) -> Response {
    if method == Method::GET && uri.path().starts_with("/j") {
        return pages::invite_bare(state).await;
    }
    not_found().await
}

/// "/v1//daily/" is "/v1/daily": empty segments dropped, the query kept.
fn normalise_path(mut request: Request) -> Request {
    let uri = request.uri();
    let path =
        format!("/{}", uri.path().split('/').filter(|segment| !segment.is_empty()).collect::<Vec<_>>().join("/"));
    if path != uri.path() {
        let rebuilt = match uri.query() {
            Some(query) => format!("{path}?{query}"),
            None => path,
        };
        if let Ok(rebuilt) = rebuilt.parse() {
            *request.uri_mut() = rebuilt;
        }
    }
    request
}

/// Every request: the version gate, the counters, and a line in the log.
async fn gate(State(app): State<Shared>, request: Request<Body>, next: Next) -> Response {
    let started = Instant::now();
    let method = request.method().clone();
    let path = request.uri().path().to_string();
    let upgrade = request.headers().contains_key(header::UPGRADE);
    let ip = client_ip(&app.config, request.headers(), request.extensions().get::<ConnectInfo<SocketAddr>>());
    let client =
        request.headers().get("x-scopa-client").and_then(|value| value.to_str().ok()).unwrap_or("-").to_string();
    let response = if !upgrade && client_too_old(&app.config, request.headers()) {
        answer(426, &json!({ "error": "update" }))
    } else {
        next.run(request).await
    };
    let status = response.status().as_u16();
    app.metrics.request(status);
    let ms = started.elapsed().as_millis() as u64;
    match status {
        500.. => tracing::warn!(%method, %path, status, ms, %ip, %client, "request"),
        _ => tracing::debug!(%method, %path, status, ms, %ip, %client, "request"),
    }
    response
}

/// `X-Scopa-Client: ios/1.6 (14)`: below the configured build, the app is told to update.
/// Builds that send nothing are let in: they predate the header and cannot show the card.
pub fn client_too_old(config: &Config, headers: &HeaderMap) -> bool {
    let Some(client) = headers.get("x-scopa-client").and_then(|value| value.to_str().ok()) else { return false };
    let platform = client.split('/').next().unwrap_or("").trim().to_ascii_lowercase();
    let build = client
        .split_once('(')
        .and_then(|(_, rest)| rest.split(')').next())
        .and_then(|build| build.trim().parse::<u32>().ok());
    let minimum = match platform.as_str() {
        "ios" => config.clients.minimum_ios_build,
        "android" => config.clients.minimum_android_build,
        _ => 0,
    };
    minimum > 0 && build.is_none_or(|build| build < minimum)
}

/// The origin invitation links are built on. Through the proxy, an old build's request
/// carries the Worker's host, and its links must stay there: that is the host its
/// entitlement opens.
pub fn link_origin(config: &Config, headers: &HeaderMap) -> String {
    let forwarded = headers.get("x-forwarded-host").and_then(|value| value.to_str().ok()).map(str::trim);
    match forwarded {
        Some(host) if config.legacy_hosts.iter().any(|legacy| legacy.eq_ignore_ascii_case(host)) => {
            format!("https://{host}")
        }
        _ => config.origin().to_string(),
    }
}

/// Who is asking, for the log: the proxy's word when it proves itself, Caddy's otherwise.
pub fn client_ip(config: &Config, headers: &HeaderMap, peer: Option<&ConnectInfo<SocketAddr>>) -> String {
    let header = |name: &str| headers.get(name).and_then(|value| value.to_str().ok()).map(str::to_string);
    let proxied = !config.proxy_secret.is_empty()
        && header("x-scopa-proxy")
            .is_some_and(|secret| constant_time_eq(secret.as_bytes(), config.proxy_secret.as_bytes()));
    if proxied && let Some(ip) = header("x-client-ip").filter(|ip| !ip.is_empty()) {
        return ip;
    }
    let peer = peer.map(|ConnectInfo(address)| address.ip());
    match peer {
        Some(ip) if ip.is_loopback() => header("x-real-ip").unwrap_or_else(|| ip.to_string()),
        Some(ip) => ip.to_string(),
        None => "-".into(),
    }
}

fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    a.len() == b.len() && a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn paths_drop_empty_segments() {
        let request = normalise_path(Request::builder().uri("/v1//health/?x=1").body(Body::empty()).unwrap());
        assert_eq!(request.uri(), "/v1/health?x=1");
    }

    #[test]
    fn old_builds_are_told_to_update_only_when_a_minimum_is_set() {
        let mut config = Config::default();
        let mut headers = HeaderMap::new();
        headers.insert("x-scopa-client", "ios/1.6 (14)".parse().unwrap());
        assert!(!client_too_old(&config, &headers));
        config.clients.minimum_ios_build = 15;
        assert!(client_too_old(&config, &headers));
        config.clients.minimum_ios_build = 14;
        assert!(!client_too_old(&config, &headers));
        assert!(!client_too_old(&config, &HeaderMap::new()));
    }

    #[test]
    fn links_stay_on_the_host_an_old_build_knows() {
        let config = Config::default();
        let mut headers = HeaderMap::new();
        assert_eq!(link_origin(&config, &headers), "https://scopa.example.com");
        headers.insert("x-forwarded-host", "scopa-ladder.quentin-vedrenne.workers.dev".parse().unwrap());
        assert_eq!(link_origin(&config, &headers), "https://scopa-ladder.quentin-vedrenne.workers.dev");
        headers.insert("x-forwarded-host", "evil.example".parse().unwrap());
        assert_eq!(link_origin(&config, &headers), "https://scopa.example.com");
    }
}
