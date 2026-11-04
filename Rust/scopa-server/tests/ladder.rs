//! What the server holds beyond the Worker's own tests: a report that arrives twice at the
//! same instant (two phones agreeing, or one phone retrying) moves the ladder once.

mod common;

use common::{Ladder, identity};
use serde_json::{Value, json};

const GAME: &str = "6f1c2a8e-0000-4000-8000-00000000c0de";

async fn rank(ladder: &Ladder, player: &str) -> Value {
    ladder.get(&format!("/v1/players/{player}/rank")).await
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn a_house_game_posted_four_times_at_once_is_paid_once() {
    let ladder = Ladder::new().await;
    let post =
        || ladder.post("/v1/ranked/house", json!({ "gameID": GAME, "won": true, "identity": identity("G:anna") }));
    let (a, b, c, d) = tokio::join!(post(), post(), post(), post());
    for (status, _) in [a, b, c, d] {
        assert_eq!(status, 200);
    }
    let anna = rank(&ladder, "G:anna").await;
    assert_eq!(
        (anna["games"].clone(), anna["rating"].clone(), anna["house"]["playedToday"].clone()),
        (json!(1), json!(25), json!(1))
    );
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn two_phones_reporting_together_settle_the_game_once() {
    let ladder = Ladder::new().await;
    let report = |reporter: &'static str| {
        let body = json!({ "gameID": GAME, "players": ["G:anna", "G:bruno"], "winnerID": "G:anna", "identity": identity(reporter) });
        ladder.post("/v1/ranked", body)
    };
    let (a, b) = tokio::join!(report("G:anna"), report("G:bruno"));
    assert_eq!((a.0.as_u16(), b.0.as_u16()), (200, 200));
    let (anna, bruno) = (rank(&ladder, "G:anna").await, rank(&ladder, "G:bruno").await);
    assert_eq!(
        (anna["games"].clone(), anna["wins"].clone(), anna["lastChange"].clone()),
        (json!(1), json!(1), json!(20))
    );
    assert_eq!((bruno["games"].clone(), bruno["wins"].clone()), (json!(1), json!(0)));
}
