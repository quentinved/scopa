//! The relay tables and the ranked queue, over a real listener and real web sockets, speaking
//! `room.ts`'s wire exactly: what 1.4 and 1.5's `RelaySession` reads.

mod common;

use std::net::SocketAddr;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

use axum::ServiceExt;
use common::Ladder;
use futures_util::{SinkExt, StreamExt};
use scopa_server::config::{self, Config};
use scopa_server::http;
use scopa_server::rooms::room::{Command, Room, RoomRecord};
use scopa_wire::room::Seat;
use serde_json::{Value, json};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::{mpsc, oneshot};
use tokio_tungstenite::tungstenite::Message;
use tokio_tungstenite::tungstenite::protocol::frame::coding::CloseCode;
use tokio_tungstenite::{MaybeTlsStream, WebSocketStream, connect_async};

type Socket = WebSocketStream<MaybeTlsStream<TcpStream>>;

/// The app on a loopback port for this test only; it stops with the test's runtime.
async fn listen(ladder: &Ladder) -> SocketAddr {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let address = listener.local_addr().unwrap();
    let service = http::app(ladder.app.clone()).into_make_service_with_connect_info::<SocketAddr>();
    tokio::spawn(async move { axum::serve(listener, service).await });
    address
}

async fn open(ladder: &Ladder, host: &str, capacity: u32) -> String {
    let (status, opened) = ladder.post("/v1/rooms", json!({ "host": host, "name": "Ada", "capacity": capacity })).await;
    assert_eq!(status, 200);
    opened["code"].as_str().unwrap().to_string()
}

async fn sit(address: SocketAddr, code: &str, player: &str, name: &str) -> Socket {
    let url = format!("ws://{address}/v1/rooms/{code}/socket?player={player}&name={name}");
    connect_async(url).await.unwrap().0
}

/// The next frame the room sends, as JSON. Pings and pongs are not frames the app sees.
async fn next(socket: &mut Socket) -> Value {
    loop {
        let message = tokio::time::timeout(Duration::from_secs(5), socket.next())
            .await
            .expect("a frame in time")
            .unwrap()
            .unwrap();
        match message {
            Message::Text(text) => return serde_json::from_str(&text).unwrap(),
            Message::Close(frame) => {
                return json!({ "closed": frame.map(|frame| (u16::from(frame.code), frame.reason.to_string())) });
            }
            _ => continue,
        }
    }
}

/// Nothing arrives for a moment.
async fn quiet(socket: &mut Socket) {
    assert!(tokio::time::timeout(Duration::from_millis(300), socket.next()).await.is_err(), "expected nothing");
}

async fn say(socket: &mut Socket, to: &str, data: &str) {
    socket.send(Message::text(json!({ "to": to, "data": data }).to_string())).await.unwrap();
}

#[tokio::test]
async fn a_table_opens_under_a_code_and_a_link_on_the_host_its_caller_knows() {
    let ladder = Ladder::new().await;
    let (status, opened) = ladder.post("/v1/rooms", json!({ "host": " gc:1 ", "name": "Ada" })).await;
    assert_eq!(status, 200);
    let code = opened["code"].as_str().unwrap();
    assert!(scopa_server::rooms::code::is_code(code));
    assert_eq!(opened["link"], format!("https://scopa.example.com/j/{code}"));
    let legacy = [("X-Forwarded-Host", "scopa-ladder.quentin-vedrenne.workers.dev")];
    let (_, through_proxy) = ladder.call("/v1/rooms", Some(&json!({ "host": "gc:1", "name": "Ada" })), &legacy).await;
    assert!(
        through_proxy["link"].as_str().unwrap().starts_with("https://scopa-ladder.quentin-vedrenne.workers.dev/j/")
    );

    let (status, text) = ladder.raw("GET", &format!("/v1/rooms/{}", code.to_lowercase()), None, &[]).await;
    assert_eq!(status, 200);
    let shown: Value = serde_json::from_str(&text).unwrap();
    assert_eq!(shown, json!({ "open": true, "host": "Ada", "seated": 0, "capacity": 4, "players": [] }));
    assert_eq!(ladder.get("/v1/rooms/ZZZZ").await, json!({ "open": false }));
    let (status, refused) = ladder.call(&format!("/v1/rooms/{code}/socket?player=gc:2"), None, &[]).await;
    assert_eq!((status.as_u16(), refused), (426, json!({ "error": "expected a websocket" })));
    assert_eq!(ladder.post(&format!("/v1/rooms/{code}"), json!({})).await.1, json!({ "error": "not found" }));
}

#[tokio::test]
async fn two_phones_meet_and_the_relay_carries_their_envelopes_unopened() {
    let ladder = Ladder::new().await;
    let address = listen(&ladder).await;
    let code = open(&ladder, "host-1", 4).await;

    let mut host = sit(address, &code, "host-1", "Ada").await;
    assert_eq!(
        next(&mut host).await,
        json!({ "type": "welcome", "you": "host-1", "host": "host-1", "capacity": 4, "present": [] })
    );
    let mut guest = sit(address, &code, "guest-2", "Bea").await;
    let welcome = next(&mut guest).await;
    assert_eq!(
        welcome,
        json!({ "type": "welcome", "you": "guest-2", "host": "host-1", "capacity": 4, "present": [{ "id": "host-1", "name": "Ada" }] })
    );
    assert_eq!(next(&mut host).await, json!({ "type": "joined", "player": "guest-2", "name": "Bea" }));

    let envelope = r#"{"from":"guest-2","message":{"join":{"_0":{"id":"guest-2","name":"Bea"}}}}"#;
    say(&mut guest, "host", envelope).await;
    assert_eq!(next(&mut host).await, json!({ "type": "relay", "from": "guest-2", "data": envelope }));
    say(&mut host, "all", "to everyone").await;
    assert_eq!(next(&mut guest).await, json!({ "type": "relay", "from": "host-1", "data": "to everyone" }));
    quiet(&mut host).await;
    say(&mut host, "p:guest-2", "just you").await;
    assert_eq!(next(&mut guest).await["data"], "just you");
    // Not JSON, or to oneself: dropped, and the socket stays.
    guest.send(Message::text("nope")).await.unwrap();
    say(&mut guest, "p:guest-2", "myself").await;
    quiet(&mut host).await;
    quiet(&mut guest).await;

    let status = ladder.get(&format!("/v1/rooms/{code}")).await;
    assert_eq!((status["seated"].clone(), status["players"].clone()), (json!(2), json!(["Ada", "Bea"])));
    drop(guest);
    assert_eq!(next(&mut host).await, json!({ "type": "left", "player": "guest-2" }));
}

#[tokio::test]
async fn a_phone_coming_back_replaces_its_old_socket_without_a_departure() {
    let ladder = Ladder::new().await;
    let address = listen(&ladder).await;
    let code = open(&ladder, "host-1", 2).await;
    let mut host = sit(address, &code, "host-1", "Ada").await;
    next(&mut host).await;
    let mut first = sit(address, &code, "guest-2", "Bea").await;
    next(&mut first).await;
    next(&mut host).await;

    let mut second = sit(address, &code, "guest-2", "Bea").await;
    assert_eq!(next(&mut first).await, json!({ "closed": [1000, "replaced"] }));
    assert_eq!(next(&mut second).await["present"], json!([{ "id": "host-1", "name": "Ada" }]));
    assert_eq!(next(&mut host).await, json!({ "type": "joined", "player": "guest-2", "name": "Bea" }));
    quiet(&mut host).await;

    // A two-seat table is full now.
    let url = format!("ws://{address}/v1/rooms/{code}/socket?player=third&name=Cal");
    match connect_async(url).await {
        Err(tokio_tungstenite::tungstenite::Error::Http(response)) => assert_eq!(response.status(), 409),
        other => panic!("a third player sat down: {other:?}"),
    }
    let url = format!("ws://{address}/v1/rooms/{code}/socket?name=Cal");
    match connect_async(url).await {
        Err(tokio_tungstenite::tungstenite::Error::Http(response)) => assert_eq!(response.status(), 400),
        other => panic!("a socket with no player: {other:?}"),
    }
}

#[tokio::test]
async fn two_searches_are_paired_at_a_table_both_can_sit_at() {
    let ladder = Ladder::new().await;
    let address = listen(&ladder).await;
    let seek = |player: &str, name: &str, format: &str| json!({ "player": player, "name": name, "format": format, "search": format!("s-{player}") });
    let (_, first) = ladder.post("/v1/ranked/queue", seek("gc:a", "Ada", "1v1")).await;
    assert_eq!(first, json!({ "searching": 0 }));
    let (_, second) = ladder.post("/v1/ranked/queue", seek("gc:b", "Bea", "2v2")).await;
    let pairing = second["pairing"].clone();
    assert_eq!(
        (pairing["host"].clone(), pairing["format"].clone(), pairing["opponent"].clone()),
        (json!("gc:a"), json!("1v1"), json!("Ada"))
    );
    let (_, again) = ladder.post("/v1/ranked/queue", seek("gc:a", "Ada", "1v1")).await;
    assert_eq!(again["pairing"]["code"], pairing["code"]);
    assert_eq!(again["pairing"]["opponent"], "Bea");

    let code = pairing["code"].as_str().unwrap();
    assert_eq!(ladder.get(&format!("/v1/rooms/{code}")).await["capacity"], 2);
    let mut host = sit(address, code, "gc:a", "Ada").await;
    assert_eq!(next(&mut host).await["host"], "gc:a");
    let mut guest = sit(address, code, "gc:b", "Bea").await;
    assert_eq!(next(&mut guest).await["host"], "gc:a");

    assert_eq!(ladder.post("/v1/ranked/queue/leave", json!({ "player": "gc:a" })).await.1, json!({ "ok": true }));
    assert_eq!(ladder.post("/v1/ranked/queue", json!({ "name": "x" })).await.1, json!({ "error": "bad player" }));
    let (status, refused) = ladder.raw("POST", "/v1/ranked/queue", Some("not json".into()), &[]).await;
    assert_eq!((status.as_u16(), refused.as_str()), (400, r#"{"error":"bad player"}"#));
    let follow = ladder.post("/v1/ranked/queue/follow", json!({ "player": "gc:c", "leader": "gc:a" })).await.1;
    assert_eq!(follow, json!({ "searching": 0, "inLine": false }));
}

#[tokio::test]
async fn open_tables_come_back_after_a_restart() {
    let ladder = Ladder::new().await;
    let code = open(&ladder, "host-1", 3).await;
    // The row lands in the background.
    for _ in 0..50 {
        let kept: Option<(String,)> =
            sqlx::query_as("SELECT code FROM relay_rooms").fetch_optional(ladder.db()).await.unwrap();
        if kept.is_some() {
            break;
        }
        tokio::time::sleep(Duration::from_millis(20)).await;
    }
    let restarted = scopa_server::state::App::new(
        ladder.app.config.clone(),
        ladder.db().clone(),
        common::fetch(),
        scopa_server::time::system_clock(),
    );
    assert_eq!(restarted.rooms.restore().await.unwrap(), 1);
    let again = Ladder { app: restarted, clock: ladder.clock.clone(), dir: tempfile::tempdir().unwrap() };
    assert_eq!(again.get(&format!("/v1/rooms/{code}")).await["capacity"], 3);
}

#[tokio::test]
async fn a_build_below_the_minimum_is_told_to_update() {
    let mut config = Config::default();
    config.clients.minimum_ios_build = 20;
    let ladder = Ladder::with_config(config).await;
    let old = [("X-Scopa-Client", "ios/1.6 (14)")];
    assert_eq!(
        ladder.call("/v1/health", None, &old).await,
        (axum::http::StatusCode::UPGRADE_REQUIRED, json!({ "error": "update" }))
    );
    assert_eq!(ladder.call("/v1/health", None, &[("X-Scopa-Client", "ios/1.7 (20)")]).await.1, json!({ "ok": true }));
    assert_eq!(ladder.get("/v1/health").await, json!({ "ok": true }));

    let address = listen(&ladder).await;
    let code = open(&ladder, "host-1", 2).await;
    let mut request = tokio_tungstenite::tungstenite::client::IntoClientRequest::into_client_request(format!(
        "ws://{address}/v1/rooms/{code}/socket?player=p&name=P"
    ))
    .unwrap();
    request.headers_mut().insert("X-Scopa-Client", "ios/1.6 (14)".parse().unwrap());
    let (mut socket, _) = connect_async(request).await.unwrap();
    match tokio::time::timeout(Duration::from_secs(5), socket.next()).await.unwrap().unwrap().unwrap() {
        Message::Close(Some(frame)) => assert_eq!(frame.code, CloseCode::from(4026)),
        other => panic!("not closed: {other:?}"),
    }
}

// MARK: The room's clock, paused

fn limits() -> config::Rooms {
    config::Rooms { sweep_minutes: 1, empty_grace_minutes: 30, lifetime_hours: 12, ..config::Rooms::default() }
}

fn record() -> Arc<RoomRecord> {
    Arc::new(RoomRecord { code: "K7QM".into(), host: "h".into(), host_name: "Ada".into(), capacity: 2, opened_at: 0 })
}

fn start(lifetime: Duration) -> (mpsc::UnboundedSender<Command>, Arc<AtomicBool>) {
    let (inbox, commands) = mpsc::unbounded_channel();
    let ended = Arc::new(AtomicBool::new(false));
    let flag = ended.clone();
    let room = Room::new(record(), limits(), tokio::time::Instant::now() + lifetime);
    tokio::spawn(room.run(commands, move |_| flag.store(true, Ordering::SeqCst)));
    (inbox, ended)
}

async fn settle() {
    for _ in 0..10 {
        tokio::task::yield_now().await;
    }
}

#[tokio::test(start_paused = true)]
async fn an_empty_table_is_swept_after_its_grace_and_not_before() {
    let (_inbox, ended) = start(Duration::from_secs(12 * 3600));
    tokio::time::advance(Duration::from_secs(29 * 60)).await;
    settle().await;
    assert!(!ended.load(Ordering::SeqCst));
    tokio::time::advance(Duration::from_secs(3 * 60)).await;
    settle().await;
    assert!(ended.load(Ordering::SeqCst));
}

#[tokio::test(start_paused = true)]
async fn a_table_with_somebody_at_it_stays_until_its_day_is_up() {
    let (inbox, ended) = start(Duration::from_secs(2 * 3600));
    let (out, mut frames) = mpsc::unbounded_channel();
    let (reply, joined) = oneshot::channel();
    inbox.send(Command::Join { seat: Seat { id: "h".into(), name: "Ada".into() }, out, reply }).unwrap();
    assert!(joined.await.unwrap().is_ok());
    tokio::time::advance(Duration::from_secs(90 * 60)).await;
    settle().await;
    assert!(!ended.load(Ordering::SeqCst));
    tokio::time::advance(Duration::from_secs(40 * 60)).await;
    settle().await;
    assert!(ended.load(Ordering::SeqCst));
    let mut last = None;
    while let Ok(frame) = frames.try_recv() {
        last = Some(format!("{frame:?}"));
    }
    assert_eq!(last.as_deref(), Some(r#"Close(1000, "table closed")"#));
}
