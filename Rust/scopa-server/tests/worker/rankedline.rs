//! rankedline.test.ts: the ranked queue's `Line`, decision for decision.

use scopa_server::queue::line::{Line, Teammate};
use scopa_server::queue::{invalid_follow, invalid_seek};
use scopa_wire::queue::Format::{Duo, OneOnOne, TwoOnTwo};
use scopa_wire::queue::{FollowAnswer, Pairing};
use serde_json::json;

const STALE_MS: i64 = 8_000;
const PAIRED_MS: i64 = 30_000;

fn line() -> Line {
    Line::new(STALE_MS, PAIRED_MS)
}

fn pair_up(line: &mut Line, now: i64) {
    line.seek("a", "Ada", OneOnOne, now, "", None);
    line.seek("b", "Bea", TwoOnTwo, now + 1000, "", None);
    let found = line.find_match("b").expect("a match");
    line.settle(&found, "ABCD", now + 1000);
}

fn pairing(
    code: &str,
    host: &str,
    format: scopa_wire::queue::Format,
    opponent: &str,
    opponents: Option<[&str; 2]>,
) -> Pairing {
    Pairing {
        code: code.into(),
        host: host.into(),
        format,
        opponent: opponent.into(),
        opponents: opponents.map(|side| side.iter().map(|name| name.to_string()).collect()),
    }
}

#[test]
fn two_players_searching_meet_whatever_their_format() {
    let mut line = line();
    assert_eq!(line.seek("a", "Ada", OneOnOne, 0, "", None).searching, 0);
    assert_eq!(line.find_match("a"), None);
    assert_eq!(line.seek("b", "Bea", TwoOnTwo, 1000, "", None).searching, 1);
    let found = line.find_match("b").unwrap();
    assert_eq!(found.host(), "a");
    assert_eq!(found.guest(), "b");
}

#[test]
fn the_one_who_waited_longer_deals_in_their_format() {
    let mut line = line();
    pair_up(&mut line, 0);
    let for_guest = line.seek("b", "Bea", TwoOnTwo, 2000, "", None).pairing;
    let for_host = line.seek("a", "Ada", OneOnOne, 2000, "", None).pairing;
    assert_eq!(for_guest, Some(pairing("ABCD", "a", OneOnOne, "Ada", None)));
    assert_eq!(for_host, Some(pairing("ABCD", "a", OneOnOne, "Bea", None)));
}

#[test]
fn a_pairing_is_not_told_before_its_room_is_open() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "", None);
    line.seek("b", "Bea", OneOnOne, 0, "", None);
    line.find_match("b");
    assert_eq!(line.seek("a", "Ada", OneOnOne, 500, "", None).pairing, None);
    assert_eq!(line.seek("a", "Ada", OneOnOne, 500, "", None).searching, 0);
}

#[test]
fn the_same_format_is_preferred_over_a_longer_wait() {
    let mut line = line();
    line.seek("a", "Ada", TwoOnTwo, 0, "", None);
    line.seek("b", "Bea", OneOnOne, 100, "", None);
    line.seek("c", "Cal", OneOnOne, 200, "", None);
    assert_eq!(line.find_match("c").unwrap().host(), "b");
}

#[test]
fn a_phone_that_stops_asking_drops_out() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "", None);
    assert_eq!(line.seek("b", "Bea", OneOnOne, STALE_MS + 1, "", None).searching, 0);
    assert_eq!(line.find_match("b"), None);
}

#[test]
fn a_room_that_would_not_open_puts_both_back_in_the_line() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "", None);
    line.seek("b", "Bea", OneOnOne, 0, "", None);
    let found = line.find_match("b").unwrap();
    line.unmatch(&found);
    assert_eq!(line.seek("a", "Ada", OneOnOne, 100, "", None).searching, 1);
    assert!(line.find_match("a").is_some());
}

#[test]
fn leaving_before_the_partner_hears_of_it_frees_the_partner() {
    let mut line = line();
    pair_up(&mut line, 0);
    line.leave("a");
    assert_eq!(line.seek("b", "Bea", TwoOnTwo, 2000, "", None).pairing, None);
    line.seek("c", "Cal", TwoOnTwo, 2100, "", None);
    assert!(line.find_match("c").is_some());
}

#[test]
fn leaving_after_the_partner_was_told_leaves_the_partner_seated() {
    let mut line = line();
    pair_up(&mut line, 0);
    line.seek("b", "Bea", TwoOnTwo, 1500, "", None);
    line.leave("a");
    assert_eq!(line.seek("b", "Bea", TwoOnTwo, 2000, "", None).pairing.unwrap().code, "ABCD");
}

#[test]
fn a_pairing_is_forgotten_after_a_while() {
    let mut line = line();
    pair_up(&mut line, 0);
    line.seek("c", "Cal", OneOnOne, 1000 + PAIRED_MS + 1, "", None);
    assert_eq!(line.size(), 1);
}

#[test]
fn a_search_is_checked_before_it_joins() {
    assert_eq!(invalid_seek(&json!({ "player": "gc:1", "name": "Ada", "format": "1v1" })), None);
    assert_eq!(invalid_seek(&json!({ "player": "", "name": "Ada", "format": "1v1" })), Some("bad player"));
    assert_eq!(invalid_seek(&json!({ "player": "gc:1", "name": " ", "format": "1v1" })), Some("no name"));
    assert_eq!(invalid_seek(&json!({ "player": "gc:1", "name": "Ada", "format": "3v3" })), Some("bad format"));
    assert_eq!(invalid_seek(&json!({ "player": 7, "name": "Ada", "format": "1v1" })), Some("bad player"));
}

#[test]
fn leaving_while_the_room_opens_puts_the_partner_back_in_the_line() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "", None);
    line.seek("b", "Bea", OneOnOne, 0, "", None);
    let found = line.find_match("b").unwrap();
    line.leave("a");
    assert!(!line.settle(&found, "ABCD", 100));
    assert_eq!(line.seek("b", "Bea", OneOnOne, 200, "", None).pairing, None);
    line.seek("c", "Cal", OneOnOne, 300, "", None);
    assert_eq!(line.find_match("c").unwrap().host(), "b");
}

#[test]
fn a_new_search_on_the_same_phone_never_inherits_the_last_ones_pairing() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "s1", None);
    line.seek("b", "Bea", OneOnOne, 0, "t1", None);
    let found = line.find_match("b").unwrap();
    line.settle(&found, "ABCD", 0);
    assert_eq!(line.seek("a", "Ada", OneOnOne, 1000, "s1", None).pairing.unwrap().code, "ABCD");
    line.seek("b", "Bea", OneOnOne, 1000, "t1", None);
    let fresh = line.seek("a", "Ada", OneOnOne, 2000, "s2", None);
    assert_eq!(fresh.pairing, None);
    assert_eq!(line.find_match("a"), None);
}

#[test]
fn a_failed_settle_never_undoes_a_partners_newer_pairing() {
    let mut line = line();
    line.seek("a", "Ada", OneOnOne, 0, "", None);
    line.seek("b", "Bea", OneOnOne, 0, "", None);
    let first = line.find_match("b").unwrap();
    line.leave("a");
    line.seek("c", "Cal", OneOnOne, 100, "", None);
    let second = line.find_match("c").unwrap();
    assert!(line.settle(&second, "WXYZ", 200));
    assert!(!line.settle(&first, "ABCD", 300));
    assert_eq!(line.seek("b", "Bea", OneOnOne, 400, "", None).pairing.unwrap().code, "WXYZ");
}

fn cal() -> Teammate {
    Teammate { player: "c2".into(), name: "Cal".into() }
}

fn dee() -> Teammate {
    Teammate { player: "d2".into(), name: "Dee".into() }
}

/// A leader in the line with its teammate following, as both phones of a new pair are.
fn seek_as_pair(
    line: &mut Line,
    leader: &str,
    name: &str,
    teammate: Teammate,
    now: i64,
) -> scopa_wire::queue::SeekAnswer {
    line.seek(leader, name, Duo, now, "", Some(teammate.clone()));
    line.follow(&teammate.player, leader, now);
    line.seek(leader, name, Duo, now, "", Some(teammate))
}

fn pair_of_pairs(line: &mut Line, now: i64) {
    seek_as_pair(line, "a", "Ada", cal(), now);
    seek_as_pair(line, "b", "Bea", dee(), now + 1000);
    let found = line.find_match("b").expect("a match");
    assert!(line.settle(&found, "WXYZ", now + 1000));
}

#[test]
fn a_pair_only_meets_a_pair_and_a_solo_never_meets_one() {
    let mut line = line();
    seek_as_pair(&mut line, "a", "Ada", cal(), 0);
    assert_eq!(line.seek("s", "Sol", OneOnOne, 100, "", None).searching, 0);
    assert_eq!(line.find_match("s"), None);
    assert_eq!(line.find_match("a"), None);
    assert_eq!(seek_as_pair(&mut line, "b", "Bea", dee(), 200).searching, 1);
    let found = line.find_match("b").unwrap();
    assert_eq!(found.host(), "a");
    assert_eq!(found.guest(), "b");
    assert_eq!(line.seek("t", "Tom", TwoOnTwo, 300, "", None).searching, 1);
    assert_eq!(line.find_match("t").unwrap().guest(), "t");
}

#[test]
fn the_pair_that_waited_longer_hosts_and_each_hears_the_whole_other_side() {
    let mut line = line();
    pair_of_pairs(&mut line, 0);
    assert_eq!(
        line.seek("a", "Ada", Duo, 2000, "", Some(cal())).pairing,
        Some(pairing("WXYZ", "a", Duo, "Bea", Some(["Bea", "Dee"])))
    );
    assert_eq!(
        line.seek("b", "Bea", Duo, 2000, "", Some(dee())).pairing,
        Some(pairing("WXYZ", "a", Duo, "Ada", Some(["Ada", "Cal"])))
    );
}

#[test]
fn the_teammate_follows_its_leader_and_hears_the_pairing_only_after_the_leader_has() {
    let mut line = line();
    line.seek("a", "Ada", Duo, 0, "", Some(cal()));
    assert_eq!(line.follow("c2", "a", 100), FollowAnswer { searching: 0, in_line: true, pairing: None });
    seek_as_pair(&mut line, "b", "Bea", dee(), 500);
    assert_eq!(line.follow("c2", "a", 600).searching, 1);
    let found = line.find_match("b").unwrap();
    line.settle(&found, "WXYZ", 1000);
    assert_eq!(line.follow("c2", "a", 1100).pairing, None);
    let leaders = line.seek("a", "Ada", Duo, 1200, "", Some(cal())).pairing;
    assert_eq!(line.follow("c2", "a", 1300).pairing, leaders);
    assert_eq!(line.follow("d2", "b", 1300).pairing, None);
}

#[test]
fn only_the_named_teammate_can_follow_a_leader() {
    let mut line = line();
    line.seek("a", "Ada", Duo, 0, "", Some(cal()));
    assert_eq!(line.follow("x", "a", 100), FollowAnswer { searching: 0, in_line: false, pairing: None });
    assert_eq!(line.follow("c2", "nobody", 100), FollowAnswer { searching: 0, in_line: false, pairing: None });
}

#[test]
fn a_leader_who_takes_the_house_before_hearing_of_a_pairing_frees_the_other_pair() {
    let mut line = line();
    pair_of_pairs(&mut line, 0);
    line.leave("a");
    assert_eq!(line.follow("c2", "a", 1500), FollowAnswer { searching: 0, in_line: false, pairing: None });
    assert_eq!(line.seek("b", "Bea", Duo, 1600, "", Some(dee())).pairing, None);
    assert!(line.follow("d2", "b", 1700).in_line);
    seek_as_pair(&mut line, "e", "Eve", Teammate { player: "f2".into(), name: "Fay".into() }, 1800);
    assert_eq!(line.find_match("e").unwrap().host(), "b");
}

#[test]
fn a_pair_whose_teammate_never_follows_as_on_an_older_app_is_never_paired() {
    let mut line = line();
    line.seek("a", "Ada", Duo, 0, "", Some(cal()));
    assert_eq!(seek_as_pair(&mut line, "b", "Bea", dee(), 100).searching, 0);
    assert_eq!(line.find_match("b"), None);
    assert_eq!(line.find_match("a"), None);
    line.follow("c2", "a", 200);
    assert_eq!(line.find_match("a").unwrap().guest(), "b");
}

#[test]
fn a_leader_who_stops_asking_takes_the_followers_search_with_them() {
    let mut line = line();
    line.seek("a", "Ada", Duo, 0, "", Some(cal()));
    assert!(!line.follow("c2", "a", STALE_MS + 1).in_line);
}

#[test]
fn a_duos_search_is_checked_before_it_joins() {
    let duo = |extra: serde_json::Value| {
        let mut body = json!({ "player": "gc:1", "name": "Ada", "format": "duo" });
        body.as_object_mut().unwrap().extend(extra.as_object().unwrap().clone());
        body
    };
    assert_eq!(invalid_seek(&duo(json!({ "teammate": "gc:2", "teammateName": "Cal" }))), None);
    assert_eq!(invalid_seek(&duo(json!({}))), Some("bad teammate"));
    assert_eq!(invalid_seek(&duo(json!({ "teammate": "gc:1", "teammateName": "Cal" }))), Some("bad teammate"));
    assert_eq!(invalid_seek(&duo(json!({ "teammate": "gc:2", "teammateName": " " }))), Some("no teammate name"));
    assert_eq!(invalid_follow(&json!({ "player": "gc:2", "leader": "gc:1" })), None);
    assert_eq!(invalid_follow(&json!({ "player": "gc:2" })), Some("bad leader"));
    assert_eq!(invalid_follow(&json!({ "player": "gc:2", "leader": "gc:2" })), Some("bad leader"));
}
