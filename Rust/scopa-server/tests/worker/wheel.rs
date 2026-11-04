//! wheel.test.ts: the wheel's strip, read back off everyone's ledger.

use chrono::{DateTime, Duration, TimeZone, Utc};
use scopa_server::import::run_legacy;
use scopa_server::ladder::wheel::{JACKPOT_DENARI, STRIP_SIZE, prize_of, wheel_strip};
use scopa_server::time::iso_seconds;
use scopa_wire::ladder::{Prize, Strip};
use serde_json::{Value, json};

use crate::common::Ladder;

fn now() -> DateTime<Utc> {
    Utc.with_ymd_and_hms(2026, 10, 4, 12, 0, 0).unwrap()
}

fn ago(hours: f64) -> String {
    iso_seconds(now() - Duration::milliseconds((hours * 3_600_000.0) as i64))
}

/// The real schema, then 011 on top of it, which must be safe to run again.
async fn database(names: &[&str]) -> Ladder {
    let ladder = Ladder::new().await;
    let mut conn = ladder.db().acquire().await.unwrap();
    run_legacy(&mut conn, include_str!("../../legacy/011-wheel-strip.sql")).await.unwrap();
    drop(conn);
    for name in names {
        sqlx::query(
            "INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, '2026-10-01', '2026-10-01')",
        )
        .bind(format!("G:{name}"))
        .bind(name)
        .execute(ladder.db())
        .await
        .unwrap();
    }
    ladder
}

/// One ledger row as AccountSync writes it, the entry encoded the way Swift encodes it.
async fn entry(
    ladder: &Ladder,
    name: &str,
    key: &str,
    amount: i64,
    reason: Value,
    hours_ago: f64,
    synced_hours_ago: f64,
) {
    let json = json!({ "key": key, "date": ago(hours_ago), "amount": amount, "reason": reason });
    sqlx::query("INSERT INTO ledger_entries (player_id, key, entry, added_at) VALUES (?1, ?2, ?3, ?4)")
        .bind(format!("G:{name}"))
        .bind(key)
        .bind(json.to_string())
        .bind(ago(synced_hours_ago))
        .execute(ladder.db())
        .await
        .unwrap();
}

async fn turn(ladder: &Ladder, name: &str, day: &str, amount: i64, hours_ago: f64, item: Option<&str>) {
    turn_synced(ladder, name, day, amount, hours_ago, item, hours_ago).await;
}

async fn turn_synced(
    ladder: &Ladder,
    name: &str,
    day: &str,
    amount: i64,
    hours_ago: f64,
    item: Option<&str>,
    synced: f64,
) {
    entry(ladder, name, &format!("wheel/{day}"), amount, json!({ "granted": { "_0": "wheel" } }), hours_ago, synced)
        .await;
    if let Some(item) = item {
        entry(ladder, name, &format!("wheel/{day}/item"), 0, json!({ "bought": { "_0": item } }), hours_ago, synced)
            .await;
    }
}

async fn strip(ladder: &Ladder, player: Option<&str>, friends: &[&str]) -> Strip {
    wheel_strip(ladder.db(), player, friends.iter().map(|id| id.to_string()).collect(), now()).await.unwrap()
}

#[test]
fn a_turns_prize_is_read_off_what_it_paid() {
    assert_eq!(prize_of(Some(75.0), None), Prize::Denari { denari: 75 });
    assert_eq!(prize_of(Some(JACKPOT_DENARI as f64), None), Prize::Jackpot);
    assert_eq!(prize_of(Some(0.0), None), Prize::Pack);
    assert_eq!(prize_of(Some(0.0), Some("seat.sail".into())), Prize::Item { item: "seat.sail".into() });
}

#[tokio::test]
async fn the_strip_is_the_last_days_turns_newest_first_the_reader_left_out() {
    let ladder = database(&["me", "ada", "bea", "cleo"]).await;
    turn(&ladder, "ada", "2026-10-04", 50, 1.0, None).await;
    turn(&ladder, "bea", "2026-10-04", 0, 2.0, Some("seat.sail")).await;
    turn(&ladder, "cleo", "2026-10-04", 0, 3.0, None).await;
    turn(&ladder, "me", "2026-10-04", 100, 0.5, None).await;
    turn(&ladder, "ada", "2026-10-02", 250, 40.0, None).await;
    let strip = strip(&ladder, Some("G:me"), &[]).await;
    let turns: Vec<(&str, Prize)> = strip.turns.iter().map(|turn| (turn.name.as_str(), turn.prize.clone())).collect();
    assert_eq!(
        turns,
        [
            ("ada", Prize::Denari { denari: 50 }),
            ("bea", Prize::Item { item: "seat.sail".into() }),
            ("cleo", Prize::Pack)
        ]
    );
    assert_eq!(strip.turns[0].at, ago(1.0));
}

#[tokio::test]
async fn friends_come_first_then_everyone_else() {
    let ladder = database(&["me", "ada", "bea"]).await;
    turn(&ladder, "ada", "2026-10-04", 25, 1.0, None).await;
    turn(&ladder, "bea", "2026-10-04", 75, 6.0, None).await;
    let strip = strip(&ladder, Some("G:me"), &["G:bea", "G:me"]).await;
    let turns: Vec<(&str, bool)> = strip.turns.iter().map(|turn| (turn.name.as_str(), turn.friend)).collect();
    assert_eq!(turns, [("bea", true), ("ada", false)]);
}

#[tokio::test]
async fn old_turns_a_device_only_just_synced_are_not_todays() {
    let ladder = database(&["ada"]).await;
    turn_synced(&ladder, "ada", "2026-09-20", 150, 24.0 * 14.0, None, 0.1).await;
    assert!(strip(&ladder, None, &[]).await.turns.is_empty());
}

#[tokio::test]
async fn debug_turns_and_other_grants_stay_off_the_strip() {
    let ladder = database(&["ada"]).await;
    entry(&ladder, "ada", "wheel/2026-10-04/debug/1234", 2_500, json!({ "granted": { "_0": "wheel" } }), 1.0, 1.0)
        .await;
    entry(&ladder, "ada", "gift/thanks", 500, json!({ "granted": { "_0": "gift" } }), 1.0, 1.0).await;
    assert_eq!(strip(&ladder, None, &[]).await, Strip { turns: Vec::new(), jackpots_this_week: 0 });
}

#[tokio::test]
async fn the_weeks_jackpots_are_counted_and_the_strip_is_capped() {
    let names: Vec<String> = (0..STRIP_SIZE + 3).map(|n| format!("p{n}")).collect();
    let ladder = database(&names.iter().map(String::as_str).collect::<Vec<_>>()).await;
    for (n, name) in names.iter().enumerate() {
        turn(&ladder, name, "2026-10-04", 25, n as f64 * 0.5 + 0.1, None).await;
    }
    turn(&ladder, "p0", "2026-10-01", JACKPOT_DENARI, 24.0 * 3.0, None).await;
    turn(&ladder, "p1", "2026-09-20", JACKPOT_DENARI, 24.0 * 14.0, None).await;
    let strip = strip(&ladder, None, &[]).await;
    assert_eq!(strip.turns.len(), STRIP_SIZE);
    assert_eq!(strip.jackpots_this_week, 1);
}
