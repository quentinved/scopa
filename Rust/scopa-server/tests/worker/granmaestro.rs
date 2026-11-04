//! granmaestro.test.ts: Gran Maestro through the server's own routes. A build that sends the
//! ladder header is told the points and the place past Maestro I; a build that does not is
//! told the ladder as 1.4 knows it, capped at Maestro I.

use scopa_server::ladder::ranking::{
    CAMPIONE_POINTS, CAMPIONI, GRAN_MAESTRO, GRAND_FLOOR, GRAND_HOUSE_LOSS, GRAND_HOUSE_WIN, HOUSE_WIN, floor_of,
    standing,
};
use scopa_server::time::season_of;
use serde_json::{Value, json};

use crate::common::{Ladder, identity};

const NEW: [(&str, &str); 1] = [("X-Scopa-Ladder", "2")];

fn season() -> String {
    season_of(chrono::Utc::now())
}

struct Seat {
    wins: i64,
    games: i64,
    season: String,
    at: &'static str,
}

impl Default for Seat {
    fn default() -> Self {
        Seat { wins: 10, games: 20, season: season(), at: "2026-01-01T00:00:00.000Z" }
    }
}

/// A player on the ladder, written straight into it. `at` orders a dead heat: earlier first.
async fn seat(ladder: &Ladder, id: &str, rating: i64, seat: Seat) {
    sqlx::query("INSERT INTO players (id, name, first_seen, last_seen) VALUES (?1, ?2, ?3, ?3)")
        .bind(id)
        .bind(&id[2..])
        .bind(seat.at)
        .execute(ladder.db())
        .await
        .unwrap();
    sqlx::query(
        "INSERT INTO ratings (player_id, rating, floor, games, wins, season, streak, updated_at) VALUES (?1, ?2, ?3, ?4, ?5, ?6, 0, ?7)",
    )
    .bind(id)
    .bind(rating)
    .bind(floor_of(standing(rating, true).league))
    .bind(seat.games)
    .bind(seat.wins)
    .bind(&seat.season)
    .bind(seat.at)
    .execute(ladder.db())
    .await
    .unwrap();
}

async fn rank(ladder: &Ladder, player: &str, headers: &[(&str, &str)]) -> Value {
    ladder.call(&format!("/v1/players/{}/rank", player.replace(':', "%3A")), None, headers).await.1
}

async fn board(ladder: &Ladder, query: &str, headers: &[(&str, &str)]) -> Value {
    ladder.call(&format!("/v1/ranked/board?{query}"), None, headers).await.1
}

#[tokio::test]
async fn a_build_without_the_header_is_told_maestro_i_as_1_4_always_was() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR + 340, Seat::default()).await;
    let old = rank(&ladder, "G:anna", &[]).await;
    assert_eq!(old["standing"]["title"], "Maestro I");
    assert_eq!(old["standing"]["league"], 5);
    assert_eq!(old["standing"]["progress"], 99);
    assert!(old.get("grand").is_none());
    let rows = &board(&ladder, "player=G:anna", &[]).await["top"];
    assert_eq!(rows[0]["standing"]["title"], "Maestro I");
    assert!(rows[0].get("place").is_none());
}

#[tokio::test]
async fn a_build_with_the_header_is_told_gran_maestro_its_points_and_its_place() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR + 340, Seat { wins: 12, ..Seat::default() }).await;
    seat(&ladder, "G:bruno", GRAND_FLOOR + 900, Seat::default()).await;
    seat(&ladder, "G:carla", GRAND_FLOOR - 50, Seat::default()).await;
    let anna = rank(&ladder, "G:anna", &NEW).await;
    assert_eq!(anna["standing"]["league"], GRAN_MAESTRO);
    assert_eq!(anna["standing"]["title"], "Gran Maestro");
    assert_eq!(anna["standing"]["progress"], 340);
    assert_eq!(anna["grand"], json!({ "points": 340, "place": 2, "campione": true }));
    // Below Gran Maestro there is nothing to place.
    let carla = rank(&ladder, "G:carla", &NEW).await;
    assert_eq!(carla["standing"]["title"], "Maestro I");
    assert_eq!(carla["grand"], Value::Null);
    assert!(carla.get("grand").is_some());
}

#[tokio::test]
async fn campione_is_the_top_ten_and_only_from_three_hundred_points() {
    let ladder = Ladder::new().await;
    for i in 0..=CAMPIONI {
        seat(&ladder, &format!("G:p{i}"), GRAND_FLOOR + 2_000 - i * 10, Seat::default()).await;
    }
    seat(&ladder, "G:early", GRAND_FLOOR + CAMPIONE_POINTS - 1, Seat { games: 30, ..Seat::default() }).await;
    let last = rank(&ladder, &format!("G:p{}", CAMPIONI - 1), &NEW).await;
    assert_eq!(last["grand"], json!({ "points": 2_000 - (CAMPIONI - 1) * 10, "place": CAMPIONI, "campione": true }));
    assert_eq!(rank(&ladder, &format!("G:p{CAMPIONI}"), &NEW).await["grand"]["campione"], false);

    let empty = Ladder::new().await;
    seat(&empty, "G:first", GRAND_FLOOR + CAMPIONE_POINTS - 1, Seat::default()).await;
    assert_eq!(
        rank(&empty, "G:first", &NEW).await["grand"],
        json!({ "points": CAMPIONE_POINTS - 1, "place": 1, "campione": false })
    );
}

#[tokio::test]
async fn a_dead_heat_goes_to_whoever_got_there_first_as_on_the_board() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:later", GRAND_FLOOR + 400, Seat { at: "2026-01-02T00:00:00.000Z", ..Seat::default() }).await;
    seat(&ladder, "G:sooner", GRAND_FLOOR + 400, Seat { at: "2026-01-01T00:00:00.000Z", ..Seat::default() }).await;
    assert_eq!(rank(&ladder, "G:sooner", &NEW).await["grand"]["place"], 1);
    assert_eq!(rank(&ladder, "G:later", &NEW).await["grand"]["place"], 2);
}

#[tokio::test]
async fn a_gran_maestro_carried_into_a_season_with_no_game_yet_has_points_but_no_place() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR, Seat { games: 0, wins: 0, ..Seat::default() }).await;
    assert_eq!(rank(&ladder, "G:anna", &NEW).await["grand"], json!({ "points": 0, "place": null, "campione": false }));
}

#[tokio::test]
async fn gran_maestros_own_board_lists_only_gran_maestri_placed_with_the_readers_place() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR + 340, Seat::default()).await;
    seat(&ladder, "G:bruno", GRAND_FLOOR + 120, Seat::default()).await;
    seat(&ladder, "G:carla", GRAND_FLOOR - 50, Seat::default()).await;
    seat(&ladder, "G:dario", GRAND_FLOOR + 999, Seat { season: "2000-01".into(), ..Seat::default() }).await;
    let grand = board(&ladder, "tier=grand&player=G:bruno", &NEW).await;
    let top = grand["top"].as_array().unwrap();
    assert_eq!(top.iter().map(|row| row["id"].as_str().unwrap()).collect::<Vec<_>>(), ["G:anna", "G:bruno"]);
    assert_eq!(
        top.iter().map(|row| (row["place"].clone(), row["campione"].clone())).collect::<Vec<_>>(),
        [(json!(1), json!(true)), (json!(2), json!(false))]
    );
    assert_eq!(top[0]["standing"]["title"], "Gran Maestro");
    assert_eq!(grand["you"], json!({ "season": season(), "played": 2, "rank": 2 }));
    assert_eq!(board(&ladder, "tier=grand&player=G:carla", &NEW).await["you"]["rank"], Value::Null);
}

#[tokio::test]
async fn the_seasons_boards_place_their_gran_maestri_too_the_friends_by_the_whole_season() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR + 600, Seat::default()).await;
    seat(&ladder, "G:bruno", GRAND_FLOOR + 320, Seat::default()).await;
    seat(&ladder, "G:carla", 900, Seat::default()).await;
    let everyone = board(&ladder, "player=G:carla", &NEW).await;
    let places: Vec<Option<&Value>> = everyone["top"].as_array().unwrap().iter().map(|row| row.get("place")).collect();
    assert_eq!(places, [Some(&json!(1)), Some(&json!(2)), None]);
    assert_eq!(everyone["top"][2]["standing"]["title"], "Platinum III");

    let body = json!({ "player": "G:carla", "friends": ["G:bruno"] });
    let friends = ladder.call("/v1/ranked/board/friends", Some(&body), &NEW).await.1;
    let rows: Vec<(&str, Option<&Value>)> =
        friends["top"].as_array().unwrap().iter().map(|row| (row["id"].as_str().unwrap(), row.get("place"))).collect();
    assert_eq!(rows, [("G:bruno", Some(&json!(2))), ("G:carla", None)]);
    assert_eq!(friends["top"][0]["campione"], true);
    let old = ladder.call("/v1/ranked/board/friends", Some(&body), &[]).await.1;
    assert_eq!(old["top"][0]["standing"]["title"], "Maestro I");
    assert!(old["top"][0].get("place").is_none());
}

#[tokio::test]
async fn a_finished_season_carries_its_final_place_from_finishes_and_rows_not_rolled_over_yet() {
    let ladder = Ladder::new().await;
    let last = || Seat { season: "2000-01".into(), ..Seat::default() };
    seat(&ladder, "G:anna", GRAND_FLOOR + 500, last()).await;
    seat(&ladder, "G:bruno", GRAND_FLOOR + 800, last()).await;
    seat(&ladder, "G:carla", GRAND_FLOOR + 900, last()).await;
    // Carla's next look puts her season away first; Bruno has not been back since.
    rank(&ladder, "G:carla", &NEW).await;
    let anna = rank(&ladder, "G:anna", &NEW).await;
    assert_eq!(anna["rating"], GRAND_FLOOR);
    assert_eq!(anna["finish"]["standing"]["title"], "Gran Maestro");
    assert_eq!(anna["finish"]["grand"], json!({ "points": 500, "place": 3, "campione": true }));
    let old = rank(&ladder, "G:bruno", &[]).await;
    assert_eq!(old["finish"]["standing"]["title"], "Maestro I");
    assert!(old["finish"].get("grand").is_none());
}

fn game_id() -> String {
    let mut bytes = [0u8; 16];
    getrandom::fill(&mut bytes).unwrap();
    let hex: String = bytes.iter().map(|byte| format!("{byte:02x}")).collect();
    format!("{}-{}-{}-{}-{}", &hex[..8], &hex[8..12], &hex[12..16], &hex[16..20], &hex[20..])
}

async fn house(ladder: &Ladder, player: &str, won: bool, headers: &[(&str, &str)]) -> Value {
    let body = json!({ "gameID": game_id(), "won": won, "identity": identity(player) });
    ladder.call("/v1/ranked/house", Some(&body), headers).await.1
}

#[tokio::test]
async fn a_house_game_in_gran_maestro_pays_fifteen_and_costs_ten_and_the_answer_quotes_it() {
    let ladder = Ladder::new().await;
    seat(&ladder, "G:anna", GRAND_FLOOR + 100, Seat::default()).await;
    let win = house(&ladder, "G:anna", true, &NEW).await;
    assert_eq!(win["lastChange"], GRAND_HOUSE_WIN);
    assert_eq!(
        (win["house"]["win"].clone(), win["house"]["loss"].clone()),
        (json!(GRAND_HOUSE_WIN), json!(GRAND_HOUSE_LOSS))
    );
    assert_eq!(win["grand"]["points"], 100 + GRAND_HOUSE_WIN);
    // An old build is paid the same, since the server settles it, and told it as Maestro I.
    let loss = house(&ladder, "G:anna", false, &[]).await;
    assert_eq!(loss["lastChange"], GRAND_HOUSE_LOSS);
    assert_eq!(loss["standing"]["title"], "Maestro I");
    assert!(loss.get("grand").is_none());

    seat(&ladder, "G:bruno", GRAND_FLOOR - 10, Seat::default()).await;
    let climb = house(&ladder, "G:bruno", true, &NEW).await;
    assert_eq!(climb["rating"], GRAND_FLOOR - 10 + HOUSE_WIN);
    assert_eq!(climb["standing"]["title"], "Gran Maestro");
    assert_eq!(
        (climb["house"]["win"].clone(), climb["house"]["loss"].clone()),
        (json!(GRAND_HOUSE_WIN), json!(GRAND_HOUSE_LOSS))
    );
}
