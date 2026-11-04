//! Held to what the Worker answered: `tests/golden/worker-v1.json` is a session of every
//! non-room `/v1` route as the Worker's own code answered it (recorded by
//! `scopa-server/tests/parity/record-worker.ts`). Every successful answer must read into its
//! type here and write back as the same JSON, `null`s and missing keys kept apart.

use std::path::PathBuf;

use scopa_wire::ladder::*;
use scopa_wire::queue::{FollowAnswer, Format, Pairing, Seek, SeekAnswer};
use scopa_wire::room::{Address, Down, Outbound, Seat};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Value, json};

fn through<T: Serialize + DeserializeOwned>(value: &Value) -> Value {
    let read: T = serde_json::from_value(value.clone()).unwrap_or_else(|error| panic!("reading {value}: {error}"));
    serde_json::to_value(read).unwrap()
}

/// The type the Worker's answer to `method path` is.
fn round_trip(method: &str, path: &str, answer: &Value) -> Option<Value> {
    let route = path.split('?').next().unwrap();
    let written = match (method, route) {
        ("POST", "/v1/daily") => through::<DailyPlace>(answer),
        ("GET", day) if day.starts_with("/v1/daily/") => through::<DailyBoard>(answer),
        ("POST", "/v1/weekly") => through::<WeeklyPlace>(answer),
        ("GET", week) if week.starts_with("/v1/weekly/") => through::<WeeklyBoard>(answer),
        ("POST", "/v1/ranked" | "/v1/ranked/house" | "/v1/ranked/keep-run" | "/v1/ranked/claim") => {
            through::<Rank>(answer)
        }
        ("GET", rank) if rank.starts_with("/v1/players/") => through::<Rank>(answer),
        ("GET", "/v1/ranked/board") | ("POST", "/v1/ranked/board/friends") => through::<SeasonBoard>(answer),
        ("POST", "/v1/profile/read" | "/v1/profile/write") => through::<Account>(answer),
        ("POST", "/v1/presence") => through::<Presence>(answer),
        ("POST", "/v1/presence/leave") | ("GET", "/v1/health" | "/v1//health/") => through::<Done>(answer),
        ("GET", "/v1/online") => through::<Online>(answer),
        ("POST", "/v1/codes/redeem") => through::<FriendGift>(answer),
        ("POST", "/v1/coupons/redeem") => through::<Reward>(answer),
        ("GET", "/v1/gifts") => through::<GiftsOpen>(answer),
        ("POST", "/v1/gifts/send") => through::<GiftSent>(answer),
        ("POST", "/v1/gifts/collect") => through::<Collected>(answer),
        ("POST", "/v1/campaign") => through::<Place>(answer),
        ("GET", "/v1/campaign/board") | ("POST", "/v1/campaign/board/friends") => through::<CampaignBoard>(answer),
        ("POST", "/v1/campaign/stages") => through::<Stages>(answer),
        ("POST", "/v1/wheel/today") => through::<Strip>(answer),
        _ => return None,
    };
    Some(written)
}

#[test]
fn every_answer_the_worker_gave_reads_and_writes_the_same() {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/golden/worker-v1.json");
    let session: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let mut checked = 0;
    for step in session["steps"].as_array().unwrap() {
        let (Some(answer), Some(200)) = (step.get("json"), step["status"].as_u64()) else { continue };
        let Some(written) = round_trip(step["method"].as_str().unwrap(), step["path"].as_str().unwrap(), answer) else {
            continue;
        };
        assert_eq!(&written, answer, "{}", step["name"]);
        checked += 1;
    }
    assert!(checked >= 80, "only {checked} answers had a type");
}

#[test]
fn every_refusal_is_an_error_and_a_stale_write_is_an_account_too() {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/golden/worker-v1.json");
    let session: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    for step in session["steps"].as_array().unwrap() {
        let (Some(answer), Some(status)) = (step.get("json"), step["status"].as_u64()) else { continue };
        if status >= 400 {
            let refusal: Refusal =
                serde_json::from_value(answer.clone()).unwrap_or_else(|_| panic!("{}", step["name"]));
            assert!(!refusal.error.is_empty());
        }
        if status == 409 && step["path"] == "/v1/profile/write" {
            serde_json::from_value::<Account>(answer.clone()).unwrap();
        }
    }
}

#[test]
fn identities_read_as_game_center_writes_them() {
    let identity = json!({
        "gamePlayerID": "A:_abc", "teamPlayerID": "T:_def", "bundleID": "com.quentinvedrenne.scopa",
        "publicKeyURL": "https://static.gc.apple.com/public-key/gc-prod-4.cer", "signature": "c2ln", "salt": "c2FsdA==",
        "timestamp": 1_800_000_000_000u64, "displayName": "Ada",
    });
    let read: Identity = serde_json::from_value(identity.clone()).unwrap();
    assert_eq!(read.game_player_id, "A:_abc");
    assert_eq!(serde_json::to_value(&read).unwrap()["timestamp"], 1.8e12);
}

// MARK: The socket and the queue, as room.ts and rankedline.ts wrote them

#[test]
fn room_frames_are_written_as_the_worker_wrote_them() {
    let welcome = Down::Welcome {
        you: "b".into(),
        host: "a".into(),
        capacity: 2,
        present: vec![Seat { id: "a".into(), name: "Ada".into() }],
    };
    assert_eq!(
        serde_json::to_string(&welcome).unwrap(),
        r#"{"type":"welcome","you":"b","host":"a","capacity":2,"present":[{"id":"a","name":"Ada"}]}"#
    );
    assert_eq!(
        serde_json::to_string(&Down::Relay { from: "a".into(), data: "{}".into() }).unwrap(),
        r#"{"type":"relay","from":"a","data":"{}"}"#
    );
    assert_eq!(
        serde_json::to_string(&Down::Joined { player: "b".into(), name: "Bea".into() }).unwrap(),
        r#"{"type":"joined","player":"b","name":"Bea"}"#
    );
    assert_eq!(serde_json::to_string(&Down::Left { player: "b".into() }).unwrap(), r#"{"type":"left","player":"b"}"#);
    let up: Outbound = serde_json::from_str(r#"{"to":"p:gc:T1","data":"x"}"#).unwrap();
    assert_eq!(Address::parse(&up.to), Address::Player("gc:T1".into()));
    assert_eq!(Address::parse("host"), Address::Host);
    assert_eq!(Address::parse("all"), Address::All);
}

#[test]
fn the_queue_speaks_as_ranked_queue_swift_reads_it() {
    let seek: Seek = serde_json::from_value(json!({ "player": "gc:1", "name": "Ada", "format": "duo", "search": "s",
        "teammate": "gc:2", "teammateName": "Cal" }))
    .unwrap();
    assert_eq!(seek.format, Format::Duo);
    assert_eq!(seek.teammate_name.as_deref(), Some("Cal"));
    let solo = Pairing {
        code: "ABCD".into(),
        host: "a".into(),
        format: Format::OneOnOne,
        opponent: "Bea".into(),
        opponents: None,
    };
    assert_eq!(
        serde_json::to_string(&SeekAnswer { searching: 0, pairing: Some(solo) }).unwrap(),
        r#"{"searching":0,"pairing":{"code":"ABCD","host":"a","format":"1v1","opponent":"Bea"}}"#
    );
    assert_eq!(serde_json::to_string(&SeekAnswer { searching: 2, pairing: None }).unwrap(), r#"{"searching":2}"#);
    assert_eq!(
        serde_json::to_string(&FollowAnswer { searching: 0, in_line: false, pairing: None }).unwrap(),
        r#"{"searching":0,"inLine":false}"#
    );
}
