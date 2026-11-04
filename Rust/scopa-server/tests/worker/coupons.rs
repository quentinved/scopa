//! coupons.test.ts: rewards, refusals, and one use per player.

use chrono::{DateTime, TimeZone, Utc};
use scopa_server::import::run_legacy;
use scopa_server::ladder::codes::normalise_code;
use scopa_server::ladder::coupons::{Coupon, MAX_PACKS, Redeemer, device_of, is_over, redeem_coupon, reward_of};
use scopa_wire::ladder::Reward;
use serde_json::{Value, json};
use sqlx::SqlitePool;

use crate::common::Ladder;

fn now() -> DateTime<Utc> {
    Utc.with_ymd_and_hms(2026, 10, 1, 12, 0, 0).unwrap()
}

fn anna() -> Redeemer {
    Redeemer { id: "G:anna".into(), name: "Anna".into(), device: Some("phone-a".into()) }
}

fn bruno() -> Redeemer {
    Redeemer { id: "G:bruno".into(), name: "Bruno".into(), device: Some("phone-b".into()) }
}

fn row() -> Coupon {
    Coupon {
        code: "NATALE".into(),
        denari: 500.0,
        packs: Some("velluto".into()),
        items: Some("felt.notte".into()),
        max_uses: None,
        expires_at: None,
        disabled_at: None,
    }
}

/// The real schema, then 009 on top of it, which must be safe to run again.
async fn database(coupons: &[&str]) -> Ladder {
    let ladder = Ladder::new().await;
    let mut conn = ladder.db().acquire().await.unwrap();
    run_legacy(&mut conn, include_str!("../../legacy/009-coupons.sql")).await.unwrap();
    drop(conn);
    for values in coupons {
        ladder
            .sql(&format!(
                "INSERT INTO coupons (code, denari, packs, items, max_uses, expires_at, disabled_at, note, created_at) VALUES {values}"
            ))
            .await;
    }
    ladder
}

async fn redeem(db: &SqlitePool, code: &str, player: &Redeemer, at: DateTime<Utc>) -> (u16, Value) {
    redeem_coupon(db, code, player, at).await.unwrap()
}

#[test]
fn a_coupon_is_typed_and_forgiven_like_a_friend_code() {
    assert_eq!(normalise_code(Some(&json!(" natale-2026 "))), "NATALE2026");
    assert_eq!(normalise_code(Some(&json!("Café"))), "CAFE");
    assert_eq!(normalise_code(Some(&json!(""))), "");
    assert_eq!(normalise_code(Some(&json!(7))), "");
}

fn reward(denari: i64, packs: &[&str], items: &[&str]) -> Reward {
    Reward {
        code: "NATALE".into(),
        denari,
        packs: packs.iter().map(|pack| pack.to_string()).collect(),
        items: items.iter().map(|item| item.to_string()).collect(),
    }
}

#[test]
fn a_reward_carries_only_what_the_app_knows_how_to_hand_over() {
    let messy = Coupon {
        packs: Some("velluto, reliquia,legendary".into()),
        items: Some("felt.notte,felt.notte,wand.magic,cheer.oro".into()),
        ..row()
    };
    assert_eq!(reward_of(&messy), reward(500, &["velluto", "reliquia"], &["felt.notte", "cheer.oro"]));
    assert_eq!(
        reward_of(&Coupon { denari: -5.0, packs: None, items: Some(String::new()), ..row() }),
        reward(0, &[], &[])
    );
    let many = Coupon { packs: Some(vec!["bottega"; MAX_PACKS + 3].join(",")), ..row() };
    assert_eq!(reward_of(&many).packs.len(), MAX_PACKS);
}

#[test]
fn the_album_decks_can_be_handed_over_like_any_deck_on_the_shelves() {
    let decks = Coupon { packs: None, items: Some("deck.maiolica,deck.mosaico,skin.piacentina".into()), ..row() };
    assert_eq!(reward_of(&decks).items, ["deck.maiolica", "deck.mosaico", "skin.piacentina"]);
}

#[test]
fn a_coupon_is_over_after_its_last_instant_or_when_taken_off_by_hand() {
    let at = |text: &str| Some(text.to_string());
    assert!(!is_over(&row(), now()));
    assert!(!is_over(&Coupon { expires_at: at("2026-10-01T12:00:00Z"), ..row() }, now()));
    assert!(is_over(&Coupon { expires_at: at("2026-10-01T11:59:59Z"), ..row() }, now()));
    assert!(is_over(&Coupon { disabled_at: at("2026-09-30T00:00:00Z"), ..row() }, now()));
    assert!(is_over(&Coupon { expires_at: at("soon"), ..row() }, now()));
}

#[test]
fn a_device_id_is_a_short_string_or_nothing() {
    assert_eq!(device_of(Some(&json!("5F0C-11"))), Some("5F0C-11".into()));
    assert_eq!(device_of(Some(&json!(""))), None);
    assert_eq!(device_of(Some(&json!(42))), None);
    assert_eq!(device_of(Some(&json!("x".repeat(65)))), None);
}

#[tokio::test]
async fn each_player_takes_a_coupon_once_and_as_many_different_coupons_as_there_are() {
    let ladder = database(&[
        "('NATALE', 500, 'velluto', 'felt.notte', NULL, NULL, NULL, 'xmas', '2026-09-30')",
        "('PASQUA', 0, 'forziere', '', NULL, NULL, NULL, NULL, '2026-09-30')",
    ])
    .await;
    let db = ladder.db();
    let first = redeem(db, "NATALE", &anna(), now()).await;
    assert_eq!(first, (200, json!({ "code": "NATALE", "denari": 500, "packs": ["velluto"], "items": ["felt.notte"] })));
    assert_eq!(redeem(db, "PASQUA", &anna(), now()).await.0, 200);
    assert_eq!(redeem(db, "NATALE", &bruno(), now()).await.0, 200);
    let again = redeem(db, "NATALE", &anna(), now()).await;
    assert_eq!(again.0, 409);
    assert_eq!(again.1["error"], "already redeemed");
}

#[tokio::test]
async fn the_reward_rides_along_with_a_refusal_only_to_the_phone_that_took_it() {
    let ladder = database(&["('NATALE', 500, '', '', NULL, NULL, NULL, NULL, '2026-09-30')"]).await;
    let db = ladder.db();
    redeem(db, "NATALE", &anna(), now()).await;
    assert_eq!(
        redeem(db, "NATALE", &anna(), now()).await.1,
        json!({ "error": "already redeemed", "code": "NATALE", "denari": 500, "packs": [], "items": [] })
    );
    let ipad = Redeemer { device: Some("ipad".into()), ..anna() };
    assert_eq!(redeem(db, "NATALE", &ipad, now()).await.1, json!({ "error": "already redeemed", "code": "NATALE" }));
    let unnamed = Redeemer { device: None, ..anna() };
    assert_eq!(redeem(db, "NATALE", &unnamed, now()).await.1, json!({ "error": "already redeemed", "code": "NATALE" }));
}

#[tokio::test]
async fn every_refusal_says_which_it_is() {
    let ladder = database(&[
        "('OLD', 100, '', '', NULL, '2026-09-01T23:59:59Z', NULL, NULL, '2026-08-01')",
        "('OFF', 100, '', '', NULL, NULL, '2026-09-30T08:00:00Z', NULL, '2026-08-01')",
        "('ONE', 100, '', '', 1, NULL, NULL, NULL, '2026-08-01')",
    ])
    .await;
    let db = ladder.db();
    assert_eq!(redeem(db, "NOPE", &anna(), now()).await, (404, json!({ "error": "unknown code" })));
    assert_eq!(redeem(db, "OLD", &anna(), now()).await, (410, json!({ "error": "expired" })));
    assert_eq!(redeem(db, "OFF", &anna(), now()).await, (410, json!({ "error": "expired" })));
    assert_eq!(redeem(db, "ONE", &anna(), now()).await.0, 200);
    assert_eq!(redeem(db, "ONE", &bruno(), now()).await, (410, json!({ "error": "used up" })));
    // Anna took the last one herself, which is the thing worth telling her.
    assert_eq!(redeem(db, "ONE", &anna(), now()).await.1["error"], "already redeemed");
}

#[tokio::test]
async fn a_coupon_taken_before_it_ran_out_still_answers_as_taken() {
    let ladder = database(&["('NATALE', 100, '', '', NULL, '2026-10-01T00:00:00Z', NULL, NULL, '2026-09-01')"]).await;
    let db = ladder.db();
    let before = Utc.with_ymd_and_hms(2026, 9, 30, 0, 0, 0).unwrap();
    assert_eq!(redeem(db, "NATALE", &anna(), before).await.0, 200);
    assert_eq!(redeem(db, "NATALE", &anna(), now()).await.1["error"], "already redeemed");
    assert_eq!(redeem(db, "NATALE", &bruno(), now()).await.1["error"], "expired");
}

#[tokio::test]
async fn the_table_refuses_a_coupon_worth_nothing() {
    let ladder = Ladder::new().await;
    let refused =
        sqlx::query("INSERT INTO coupons (code, created_at) VALUES ('EMPTY', '2026-09-30')").execute(ladder.db()).await;
    assert!(refused.is_err());
}
