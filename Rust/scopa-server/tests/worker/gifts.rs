//! gifts.test.ts: a card a day between friends, sent once and collected once.

use chrono::{DateTime, TimeZone, Utc};
use scopa_server::import::run_legacy;
use scopa_server::ladder::gifts::{
    MAX_TAKEN, collect_gifts, gift_of, invalid_gift, invalid_taken, is_near_today, send_gift,
};
use serde_json::{Value, json};
use sqlx::SqlitePool;

use crate::common::Ladder;

const ID_1: &str = "6f1c2a8e-0000-4000-8000-000000000001";
const ID_2: &str = "6f1c2a8e-0000-4000-8000-000000000002";

fn now() -> DateTime<Utc> {
    Utc.with_ymd_and_hms(2026, 10, 12, 9, 0, 0).unwrap()
}

fn gift(overrides: Value) -> Value {
    let mut gift = json!({ "id": ID_1, "to": "G:bruno", "card": "7c", "day": "2026-10-12" });
    gift.as_object_mut().unwrap().extend(overrides.as_object().unwrap().clone());
    gift
}

/// The real schema, then 013 on top of it, which must be safe to run again.
async fn database() -> Ladder {
    let ladder = Ladder::new().await;
    let mut conn = ladder.db().acquire().await.unwrap();
    run_legacy(&mut conn, include_str!("../../legacy/013-card-gifts.sql")).await.unwrap();
    drop(conn);
    ladder
        .sql(
            "INSERT INTO players (id, name, first_seen, last_seen) VALUES
               ('G:anna', 'Anna', '2026-10-01', '2026-10-01'), ('G:bruno', 'Bruno', '2026-10-01', '2026-10-01'),
               ('G:carla', 'Carla', '2026-10-01', '2026-10-01')",
        )
        .await;
    ladder
}

async fn send(db: &SqlitePool, sender: (&str, &str), overrides: Value) -> (u16, Value) {
    send_gift(db, sender.0, sender.1, &gift_of(&gift(overrides)), now()).await.unwrap()
}

const ANNA: (&str, &str) = ("G:anna", "Anna");
const BRUNO: (&str, &str) = ("G:bruno", "Bruno");

async fn waiting(db: &SqlitePool, player: &str, taken: &[&str]) -> Value {
    serde_json::to_value(collect_gifts(db, player, taken, now()).await.unwrap().gifts).unwrap()
}

#[test]
fn a_gift_is_a_known_card_never_the_settebello_from_a_phones_own_id() {
    let check = |card: &str| invalid_gift(&json!({ "id": ID_1, "to": "G:bruno", "card": card, "day": "2026-10-12" }));
    assert_eq!(check("10b"), None);
    assert_eq!(check("7d"), Some("not the settebello"));
    assert_eq!(check("11c"), Some("bad card"));
    assert_eq!(check("7x"), Some("bad card"));
    assert_eq!(
        invalid_gift(&json!({ "id": "one", "to": "G:bruno", "card": "7c", "day": "2026-10-12" })),
        Some("bad id")
    );
    assert_eq!(invalid_gift(&json!({ "id": ID_1, "to": "", "card": "7c", "day": "2026-10-12" })), Some("bad friend"));
    assert_eq!(invalid_gift(&json!({ "id": ID_1, "to": "G:bruno", "card": "7c", "day": "today" })), Some("bad day"));
    assert_eq!(invalid_gift(&Value::Null), Some("bad gift"));
}

#[test]
fn the_senders_day_may_be_a_time_zone_either_side_of_the_servers() {
    assert!(is_near_today("2026-10-12", now()));
    assert!(is_near_today("2026-10-11", now()));
    assert!(is_near_today("2026-10-13", now()));
    assert!(!is_near_today("2026-10-14", now()));
    assert!(!is_near_today("2026-10-09", now()));
}

#[test]
fn collected_ids_are_a_short_list_of_gift_ids() {
    assert_eq!(invalid_taken(None), None);
    assert_eq!(invalid_taken(Some(&json!([ID_1]))), None);
    assert_eq!(invalid_taken(Some(&json!(["nope"]))), Some("bad taken"));
    assert_eq!(invalid_taken(Some(&json!(vec![ID_1; MAX_TAKEN + 1]))), Some("bad taken"));
}

#[tokio::test]
async fn a_card_goes_to_a_friend_once_and_the_same_gift_again_is_answered_the_same() {
    let ladder = database().await;
    let db = ladder.db();
    assert_eq!(send(db, ANNA, json!({})).await, (200, json!({ "id": ID_1, "card": "7c", "fresh": true })));
    assert_eq!(send(db, ANNA, json!({})).await, (200, json!({ "id": ID_1, "card": "7c", "fresh": false })));
    assert_eq!(
        send(db, ANNA, json!({ "id": ID_1.to_uppercase() })).await,
        (200, json!({ "id": ID_1, "card": "7c", "fresh": false }))
    );
}

#[tokio::test]
async fn one_card_a_day_per_sender_whoever_it_is_for() {
    let ladder = database().await;
    let db = ladder.db();
    send(db, ANNA, json!({})).await;
    assert_eq!(send(db, ANNA, json!({ "id": ID_2, "to": "G:carla" })).await, (429, json!({ "error": "one a day" })));
    assert_eq!(send(db, ANNA, json!({ "id": ID_2, "day": "2026-10-13" })).await.0, 200);
    assert_eq!(send(db, BRUNO, json!({ "id": "6f1c2a8e-0000-4000-8000-000000000003", "to": "G:anna" })).await.0, 200);
}

#[tokio::test]
async fn a_gift_needs_somebody_to_go_to() {
    let ladder = database().await;
    let db = ladder.db();
    assert_eq!(send(db, ANNA, json!({ "to": "G:nobody" })).await, (404, json!({ "error": "unknown player" })));
    assert_eq!(send(db, ANNA, json!({ "to": "G:anna" })).await, (400, json!({ "error": "not to yourself" })));
    assert_eq!(send(db, ANNA, json!({ "day": "2026-10-01" })).await, (400, json!({ "error": "bad day" })));
    // Nothing was written by any of them, so today's gift is still to give.
    assert_eq!(send(db, ANNA, json!({})).await.0, 200);
}

#[tokio::test]
async fn another_players_gift_id_is_not_theirs_to_reuse() {
    let ladder = database().await;
    let db = ladder.db();
    send(db, ANNA, json!({})).await;
    assert_eq!(send(db, BRUNO, json!({ "to": "G:anna" })).await, (409, json!({ "error": "taken id" })));
}

#[tokio::test]
async fn a_gift_waits_for_its_friend_until_their_phone_says_it_has_it() {
    let ladder = database().await;
    let db = ladder.db();
    send(db, ANNA, json!({})).await;
    assert_eq!(
        waiting(db, "G:bruno", &[]).await,
        json!([{ "id": ID_1, "from": "Anna", "card": "7c", "sentAt": "2026-10-12T09:00:00.000Z" }])
    );
    // Asked again before saying so, it is handed over again.
    assert_eq!(waiting(db, "G:bruno", &[]).await.as_array().unwrap().len(), 1);
    assert_eq!(waiting(db, "G:bruno", &[&ID_1.to_uppercase()]).await, json!([]));
}

#[tokio::test]
async fn only_the_friend_it_is_for_can_collect_it_or_put_it_away() {
    let ladder = database().await;
    let db = ladder.db();
    send(db, ANNA, json!({})).await;
    assert_eq!(waiting(db, "G:carla", &[ID_1]).await, json!([]));
    assert_eq!(waiting(db, "G:anna", &[ID_1]).await, json!([]));
    assert_eq!(waiting(db, "G:bruno", &[]).await.as_array().unwrap().len(), 1);
}
