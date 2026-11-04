//! keeprun.test.ts: keeping a run with an ad, end to end through the server's own routes.
//! Games go in as the phones report them, over the real schema, and the rank is read back.

use scopa_server::ladder::ranking::{KEEPABLE_RUN, streak_bonus};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::common::{Ladder, identity};

const ANNA: &str = "G:anna";
const BRUNO: &str = "G:bruno";

#[derive(Debug, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase")]
struct Rank {
    rating: i64,
    games: i64,
    wins: i64,
    streak: i64,
    streak_bonus: i64,
    keepable_run: Option<Value>,
    last_change: Option<i64>,
}

fn game_id() -> String {
    let mut bytes = [0u8; 16];
    getrandom::fill(&mut bytes).unwrap();
    let hex: String = bytes.iter().map(|byte| format!("{byte:02x}")).collect();
    format!("{}-{}-{}-{}-{}", &hex[..8], &hex[8..12], &hex[12..16], &hex[16..20], &hex[20..])
}

fn read(value: Value) -> Rank {
    serde_json::from_value(value).unwrap()
}

async fn rank(ladder: &Ladder, player: &str) -> Rank {
    read(ladder.get(&format!("/v1/players/{player}/rank")).await)
}

async fn keep(ladder: &Ladder, game: &str, player: &str) -> Rank {
    read(ladder.post("/v1/ranked/keep-run", json!({ "gameID": game, "identity": identity(player) })).await.1)
}

/// A game against the house, as the one phone reports it.
async fn house(ladder: &Ladder, won: bool) -> (String, Rank) {
    let game = game_id();
    let (_, rank) =
        ladder.post("/v1/ranked/house", json!({ "gameID": game, "won": won, "identity": identity(ANNA) })).await;
    (game, read(rank))
}

async fn wins(ladder: &Ladder, count: usize) {
    for _ in 0..count {
        house(ladder, true).await;
    }
}

/// A game between people, reported by both phones, which settles it at once.
async fn people(ladder: &Ladder, winner: &str, loser: &str) -> String {
    let game = game_id();
    for reporter in [winner, loser] {
        let body =
            json!({ "gameID": game, "players": [winner, loser], "winnerID": winner, "identity": identity(reporter) });
        ladder.post("/v1/ranked", body).await;
    }
    game
}

/// As if the player's last game had been in a season long gone; the next read rolls them over.
async fn last_season(ladder: &Ladder) {
    ladder.sql("UPDATE ratings SET season = '2000-01' WHERE player_id = 'G:anna'").await;
}

#[tokio::test]
async fn a_loss_that_ends_a_run_of_three_leaves_it_to_keep_and_keeping_it_leaves_the_loss_standing() {
    let ladder = Ladder::new().await;
    for _ in 0..3 {
        people(&ladder, ANNA, BRUNO).await;
    }
    let lost = people(&ladder, BRUNO, ANNA).await;
    let broken = rank(&ladder, ANNA).await;
    assert_eq!(broken.streak, 0);
    assert_eq!(broken.keepable_run, Some(json!({ "gameID": lost, "run": 3 })));
    assert!(broken.last_change.unwrap() < 0);
    // The winner had no run to lose.
    assert_eq!(rank(&ladder, BRUNO).await.keepable_run, None);

    let kept = keep(&ladder, &lost, ANNA).await;
    assert_eq!(kept.streak, 3);
    assert_eq!(kept.streak_bonus, streak_bonus(3));
    assert_eq!(kept.keepable_run, None);
    // Only the run comes back: the loss is still a loss, and still cost what it cost.
    assert_eq!(kept.rating, broken.rating);
    assert_eq!(kept.last_change, broken.last_change);
    assert_eq!((kept.games, kept.wins), (4, 3));
}

#[tokio::test]
async fn a_run_too_short_to_keep_is_not_offered() {
    let ladder = Ladder::new().await;
    wins(&ladder, KEEPABLE_RUN as usize - 1).await;
    let (game, after) = house(&ladder, false).await;
    assert_eq!(after.keepable_run, None);
    assert_eq!(keep(&ladder, &game, ANNA).await.streak, 0);
}

#[tokio::test]
async fn keeping_a_run_asks_for_the_game_that_broke_it_signed() {
    let ladder = Ladder::new().await;
    wins(&ladder, 3).await;
    let (game, _) = house(&ladder, false).await;
    let bad = ladder.post("/v1/ranked/keep-run", json!({ "gameID": "nope", "identity": identity(ANNA) })).await;
    assert_eq!(bad.0, 400);
    let mut forged = identity(ANNA);
    forged["gamePlayerID"] = json!(BRUNO);
    assert_eq!(ladder.post("/v1/ranked/keep-run", json!({ "gameID": game, "identity": forged })).await.0, 401);
    let elsewhere = keep(&ladder, &game_id(), ANNA).await;
    assert_eq!(elsewhere.streak, 0);
    assert_eq!(elsewhere.keepable_run.unwrap()["run"], 3);
}

#[tokio::test]
async fn the_next_game_closes_the_window_won_or_lost() {
    let ladder = Ladder::new().await;
    wins(&ladder, 3).await;
    let first = house(&ladder, false).await.0;
    assert_eq!(house(&ladder, true).await.1.keepable_run, None);
    assert_eq!(keep(&ladder, &first, ANNA).await.streak, 1);

    wins(&ladder, 2).await;
    let second = house(&ladder, false).await.0;
    assert_eq!(house(&ladder, false).await.1.keepable_run, None);
    assert_eq!(keep(&ladder, &second, ANNA).await.streak, 0);
}

#[tokio::test]
async fn a_run_is_kept_once_broken_again_it_is_gone_and_the_next_run_starts_afresh() {
    let ladder = Ladder::new().await;
    wins(&ladder, 2).await;
    let lost = house(&ladder, false).await.0;
    assert_eq!(keep(&ladder, &lost, ANNA).await.streak, 2);
    wins(&ladder, 1).await;
    let (again, after) = house(&ladder, false).await;
    assert_eq!(after.streak, 0);
    assert_eq!(after.keepable_run, None);
    assert_eq!(keep(&ladder, &again, ANNA).await.streak, 0);

    wins(&ladder, 2).await;
    let (fresh, after) = house(&ladder, false).await;
    assert_eq!(after.keepable_run, Some(json!({ "gameID": fresh, "run": 2 })));
    assert_eq!(keep(&ladder, &fresh, ANNA).await.streak, 2);
}

#[tokio::test]
async fn keeping_twice_keeps_once() {
    let ladder = Ladder::new().await;
    wins(&ladder, 3).await;
    let (game, _) = house(&ladder, false).await;
    let once = keep(&ladder, &game, ANNA).await;
    assert_eq!(once.streak, 3);
    assert_eq!(keep(&ladder, &game, ANNA).await, once);
    // Nor does it reach back once the kept run has moved on.
    wins(&ladder, 1).await;
    assert_eq!(keep(&ladder, &game, ANNA).await.streak, 4);
}

#[tokio::test]
async fn a_new_season_takes_a_run_to_keep_with_it() {
    let ladder = Ladder::new().await;
    wins(&ladder, 3).await;
    let (game, _) = house(&ladder, false).await;
    last_season(&ladder).await;
    let after = rank(&ladder, ANNA).await;
    assert_eq!(after.keepable_run, None);
    assert_eq!(after.streak, 0);
    assert_eq!(keep(&ladder, &game, ANNA).await.streak, 0);
}

#[tokio::test]
async fn a_run_kept_last_season_does_not_spend_this_seasons_keep() {
    let ladder = Ladder::new().await;
    wins(&ladder, 2).await;
    let lost = house(&ladder, false).await.0;
    keep(&ladder, &lost, ANNA).await;
    last_season(&ladder).await;
    assert_eq!(rank(&ladder, ANNA).await.streak, 0);

    wins(&ladder, 2).await;
    let (game, after) = house(&ladder, false).await;
    assert_eq!(after.keepable_run, Some(json!({ "gameID": game, "run": 2 })));
}
