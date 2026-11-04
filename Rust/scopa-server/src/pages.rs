//! The few pages the server answers besides JSON: the privacy policy and support page (App
//! Store Connect and AdMob need public URLs for them), the page behind an invitation link,
//! and the two files that let the apps open those links.
//!
//! The policy and support pages are the Worker's, rendered once and kept byte for byte in
//! `assets/`. Every claim in them is a claim about the code: keep them true.

use std::collections::HashMap;

use axum::extract::{Path, State};
use axum::http::{HeaderValue, StatusCode, header};
use axum::response::{IntoResponse, Response};
use serde::Serialize;

use crate::config::Links;
use crate::rooms::code::normalise_code;
use crate::state::Shared;

const PRIVACY: &str = include_str!("../assets/privacy.html");
const SUPPORT: &str = include_str!("../assets/support.html");
const INVITE_STYLE: &str = include_str!("../assets/invite.css");

fn page(status: StatusCode, content_type: &'static str, cache: &'static str, body: String) -> Response {
    let mut response = (status, body).into_response();
    let headers = response.headers_mut();
    headers.insert(header::CONTENT_TYPE, HeaderValue::from_static(content_type));
    headers.insert(header::CACHE_CONTROL, HeaderValue::from_static(cache));
    response
}

/// Crawled by Apple and Google rather than read often. A day is plenty.
pub async fn privacy() -> Response {
    page(StatusCode::OK, "text/html; charset=utf-8", "public, max-age=86400", PRIVACY.into())
}

pub async fn support() -> Response {
    page(StatusCode::OK, "text/html; charset=utf-8", "public, max-age=86400", SUPPORT.into())
}

#[derive(Serialize)]
struct Association {
    applinks: AppLinks,
}

#[derive(Serialize)]
struct AppLinks {
    details: Vec<Detail>,
}

#[derive(Serialize)]
struct Detail {
    #[serde(rename = "appIDs")]
    app_ids: Vec<String>,
    components: Vec<Component>,
}

#[derive(Serialize)]
struct Component {
    #[serde(rename = "/")]
    path: &'static str,
    comment: &'static str,
}

/// What iOS fetches to decide the app may open these links: unsigned JSON at the exact path
/// Apple looks in, with no redirect. Only invitation links open the app.
pub async fn site_association(State(app): State<Shared>) -> Response {
    let body = Association {
        applinks: AppLinks {
            details: vec![Detail {
                app_ids: app.config.links.apple_app_ids.clone(),
                components: vec![Component { path: "/j/*", comment: "An invitation to a table" }],
            }],
        },
    };
    page(StatusCode::OK, "application/json", "public, max-age=3600", serde_json::to_string(&body).unwrap_or_default())
}

/// Android's App Links: the release key may open `/j/*`.
pub async fn asset_links(State(app): State<Shared>) -> Response {
    let links = &app.config.links;
    let body = serde_json::json!([{
        "relation": ["delegate_permission/common.handle_all_urls"],
        "target": {
            "namespace": "android_app",
            "package_name": links.android_package,
            "sha256_cert_fingerprints": links.android_cert_sha256,
        },
    }]);
    page(StatusCode::OK, "application/json", "public, max-age=3600", body.to_string())
}

/// `/j/CODE`: on a phone with Scopa installed the app opens instead; this is the page everybody
/// else gets. The code is in the URL and the page is the same for everyone with it.
pub async fn invite_code(State(app): State<Shared>, Path(params): Path<HashMap<String, String>>) -> Response {
    invite(&app, &normalise_code(params.get("code").map(String::as_str).unwrap_or("")))
}

/// `/j` with no code, and anything else under `/j` the Worker's pattern caught.
pub async fn invite_bare(State(app): State<Shared>) -> Response {
    invite(&app, "")
}

fn invite(app: &Shared, code: &str) -> Response {
    let status = if code.is_empty() { StatusCode::NOT_FOUND } else { StatusCode::OK };
    page(status, "text/html; charset=utf-8", "public, max-age=600", invite_page(code, &app.config.links))
}

pub fn invite_page(code: &str, links: &Links) -> String {
    if code.is_empty() {
        return shell(
            "That link is not a table",
            &format!(
                "<h1>Nothing here</h1>
       <p>An invitation link ends in a four-letter table code. This one does not.</p>
       {}",
                get_scopa(links)
            ),
        );
    }
    shell(
        &format!("Table {code} · Scopa"),
        &format!(
            "<h1>You are invited to a game of Scopa</h1>
     <p>Open this link on an iPhone with Scopa installed and you will be seated straight away.
        Otherwise, get the app and type the code in.</p>
     <div class=\"code\">{code}</div>
     {}
     <small>Tables are kept for a few hours and then they are gone.</small>",
            get_scopa(links)
        ),
    )
}

/// A button while there is somewhere to send them, a line when there is not.
fn get_scopa(links: &Links) -> String {
    let mut out = match links.app_store_url.as_str() {
        "" => "<p>Scopa is on the App Store for iPhone and iPad.</p>".to_string(),
        url => format!("<p><a class=\"get\" href=\"{}\">Get Scopa</a></p>", escape(url)),
    };
    if !links.play_store_url.is_empty() {
        out.push_str(&format!(
            "<p><a class=\"get\" href=\"{}\">Get it on Google Play</a></p>",
            escape(&links.play_store_url)
        ));
    }
    out
}

fn escape(text: &str) -> String {
    text.replace('&', "&amp;").replace('"', "&quot;").replace('<', "&lt;").replace('>', "&gt;")
}

fn shell(title: &str, body: &str) -> String {
    format!(
        "<!doctype html>
<html lang=\"en\">
<head>
<meta charset=\"utf-8\">
<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">
<title>{title}</title>
<style>{INVITE_STYLE}</style>
</head>
<body><main>{body}</main></body>
</html>"
    )
}
