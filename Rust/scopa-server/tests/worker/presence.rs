//! presence.test.ts: friend lists, and the heartbeat's mutual answer.

use chrono::Utc;
use scopa_server::presence::{MAX_FRIENDS, Presence, friend_set, invalid_friends};
use serde_json::{Value, json};

fn friends(value: Value) -> Option<&'static str> {
    invalid_friends(Some(&value))
}

#[test]
fn a_friend_list_is_a_list_of_ids_and_not_a_long_one() {
    assert_eq!(friends(json!(["A:1", "A:2"])), None);
    assert_eq!(friends(json!([])), None);
    assert_eq!(invalid_friends(None), Some("bad friends"));
    assert_eq!(friends(json!("A:1")), Some("bad friends"));
    assert_eq!(friends(json!([""])), Some("bad friend id"));
    assert_eq!(friends(json!([7])), Some("bad friend id"));
    assert_eq!(friends(json!(["x".repeat(101)])), Some("bad friend id"));
    let many: Vec<String> = (0..=MAX_FRIENDS).map(|i| format!("A:{i}")).collect();
    assert_eq!(friends(json!(many)), Some("too many friends"));
}

#[test]
fn the_list_is_a_set_in_order_without_the_player_in_it() {
    assert_eq!(friend_set(&["B", "A", "B", "me"], "me"), ["A", "B"]);
}

/// The Worker fingerprinted the list so an unchanged beat rewrote nothing; here the set itself
/// is kept, so the same friends in any order must make the same set and the same answer.
#[test]
fn the_same_friends_in_any_order_are_the_same_list() {
    assert_eq!(friend_set(&["B", "A"], "me"), friend_set(&["A", "B", "A"], "me"));
    assert_ne!(friend_set(&["B", "A"], "me"), friend_set(&["A"], "me"));
    let presence = Presence::default();
    let now = Utc::now();
    presence.beat("A", "Ada", friend_set(&["me"], "A"), now);
    presence.beat("B", "Bea", friend_set(&["me"], "B"), now);
    let once = presence.beat("me", "Me", friend_set(&["B", "A"], "me"), now);
    let again = presence.beat("me", "Me", friend_set(&["A", "B", "A"], "me"), now);
    assert_eq!(once, again);
    assert_eq!(once.len(), 2);
}
