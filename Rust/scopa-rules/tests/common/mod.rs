//! Reading the Swift fixtures, and comparing what Rust writes with what Swift wrote.
#![allow(dead_code)]

use std::path::PathBuf;

use scopa_rules::*;
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Map, Value};

pub fn load(name: &str) -> Value {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/golden").join(format!("{name}.json"));
    let text = std::fs::read_to_string(&path).unwrap_or_else(|error| panic!("{}: {error}", path.display()));
    serde_json::from_str(&text).unwrap()
}

pub fn decode<T: DeserializeOwned>(value: &Value) -> T {
    serde_json::from_value(value.clone()).unwrap_or_else(|error| panic!("decoding {value}: {error}"))
}

pub fn u64_of(value: &Value) -> u64 {
    value.as_u64().unwrap_or_else(|| panic!("not a u64: {value}"))
}

pub fn usize_of(value: &Value) -> usize {
    u64_of(value) as usize
}

pub fn i64_of(value: &Value) -> i64 {
    value.as_i64().unwrap_or_else(|| panic!("not an i64: {value}"))
}

/// A double sent as its bit pattern.
pub fn bits(value: &Value) -> f64 {
    f64::from_bits(u64_of(value))
}

/// Exactly the strength Swift had, unclamped and bit for bit.
pub fn strength(value: &Value) -> BotStrength {
    BotStrength { searches: value["searches"].as_bool().unwrap(), follows: bits(&value["follows"]) }
}

pub fn json<T: Serialize>(value: &T) -> Value {
    serde_json::to_value(value).unwrap()
}

/// Swift writes a dictionary keyed by an enum as a flat array in hash order, which changes
/// with every launch. Read as a map, the order stops mattering.
pub fn normalize(value: &Value) -> Value {
    match value {
        Value::Object(object) => {
            let mut out = Map::new();
            for (key, item) in object {
                let flat = matches!(key.as_str(), "categoryWinners" | "tallies" | "categoryPoints");
                let normalized = match item {
                    Value::Array(pairs) if flat => {
                        let mut map = Map::new();
                        for pair in pairs.chunks(2) {
                            map.insert(pair[0].as_str().unwrap().to_string(), normalize(&pair[1]));
                        }
                        Value::Object(map)
                    }
                    _ => normalize(item),
                };
                out.insert(key.clone(), normalized);
            }
            Value::Object(out)
        }
        Value::Array(items) => Value::Array(items.iter().map(normalize).collect()),
        other => other.clone(),
    }
}

/// What Rust writes for `value` means the same as what Swift wrote.
#[track_caller]
pub fn assert_same<T: Serialize>(value: &T, swift: &Value, context: &str) {
    let ours = normalize(&json(value));
    let theirs = normalize(swift);
    if ours != theirs {
        panic!("{context}: Rust and Swift disagree\n  rust:  {ours}\n  swift: {theirs}");
    }
}

/// Who plays a seat in a generated game.
pub enum SeatKind {
    Auto,
    Bot(BotStrength),
}

pub fn seat_kinds(value: &Value) -> Vec<SeatKind> {
    value
        .as_array()
        .unwrap()
        .iter()
        .map(|seat| if seat.get("auto").is_some() { SeatKind::Auto } else { SeatKind::Bot(strength(seat)) })
        .collect()
}

pub struct Played {
    pub batches: Vec<Vec<GameEvent>>,
    pub record: GameRecord,
    pub state: GameState,
}

/// A game played the way the iPhone's `HotSeatTable` plays it: the session shuffles from
/// the seeded generator, the bots draw from a stream seeded off a copy of it.
pub fn play(config: GameConfiguration, seed: u64, dealer: usize, seats: &[SeatKind], max_rounds: usize) -> Played {
    let mut session = GameSession::new(config, dealer, SeededGenerator::new(seed));
    let mut bot_rng = SeededGenerator::new(SeededGenerator::new(seed).next());
    let mut batches = Vec::new();
    let mut rounds = 0;
    loop {
        let state = session.state().clone();
        match &state.phase {
            Phase::Finished { .. } => break,
            Phase::AwaitingDeal | Phase::RoundOver(_) => {
                if rounds >= max_rounds {
                    break;
                }
                rounds += 1;
                batches.push(session.start_round());
            }
            Phase::Playing => {
                let seat = state.round.as_ref().unwrap().turn_seat;
                let chosen = match &seats[seat] {
                    SeatKind::Auto => automatic_move(&state).unwrap(),
                    SeatKind::Bot(strength) => Bot::new(*strength).choose(&state.view(seat), &mut bot_rng).unwrap(),
                };
                batches.push(session.play(chosen).unwrap());
            }
        }
    }
    Played { batches, record: session.record().clone(), state: session.state().clone() }
}

pub fn digest_json(digest: &EventDigest) -> Value {
    serde_json::json!({
        "playedSeat": digest.played_seat,
        "playedCard": digest.played_card.map(|card| json(&card)),
        "captured": json(&digest.captured),
        "sweptSeat": digest.swept_seat,
        "declarations": digest.declarations.iter().map(|(seat, call, cards)| {
            serde_json::json!({"seat": seat, "call": call.raw_value(), "cards": json(cards)})
        }).collect::<Vec<_>>(),
        "leftovers": digest.leftovers.as_ref().map(|(side, cards)| serde_json::json!({"side": side, "cards": json(cards)})),
        "touchesLeftovers": digest.touches_leftovers,
        "roundScore": digest.round_score.as_ref().map(json),
        "winnerSide": digest.winner_side,
        "sweeps": digest.sweeps(),
        "isRefill": digest.is_refill,
        "startsARound": digest.starts_a_round(),
    })
}

/// Checks a played game against one Swift played from the same seed.
pub fn check_game(game: &Value) {
    let name = game["name"].as_str().unwrap();
    let config: GameConfiguration = decode(&game["configuration"]);
    let played = play(
        config,
        u64_of(&game["seed"]),
        usize_of(&game["dealerSeat"]),
        &seat_kinds(&game["seats"]),
        usize_of(&game["maxRounds"]),
    );
    let swift_batches = game["batches"].as_array().unwrap();
    for (index, (ours, theirs)) in played.batches.iter().zip(swift_batches).enumerate() {
        assert_same(ours, theirs, &format!("{name}: batch {index}"));
    }
    assert_eq!(played.batches.len(), swift_batches.len(), "{name}: batch count");
    for (index, (batch, theirs)) in played.batches.iter().zip(game["digests"].as_array().unwrap()).enumerate() {
        assert_same(&digest_json(&EventDigest::new(batch)), theirs, &format!("{name}: digest {index}"));
    }
    assert_same(&played.record, &game["record"], &format!("{name}: record"));
    assert_same(&played.state, &game["final"], &format!("{name}: final state"));
    assert_eq!(played.record.signature(), u64_of(&game["signature"]), "{name}: signature");
    assert_eq!(
        played.record.replay().final_state == played.state,
        game["replays"].as_bool().unwrap(),
        "{name}: replay"
    );

    // And Swift's own record, read here, replays to Swift's own final state.
    let record: GameRecord = decode(&game["record"]);
    let state: GameState = decode(&game["final"]);
    assert_eq!(record.replay().final_state, state, "{name}: Swift's record replays");
    assert_eq!(record.signature(), u64_of(&game["signature"]));
}

pub fn c(rank: Rank, suit: Suit) -> Card {
    Card::new(rank, suit)
}

/// A card of clubs, the Swift tests' default suit.
pub fn cl(rank: Rank) -> Card {
    Card::new(rank, Suit::Clubs)
}

pub fn players(count: usize) -> Vec<Player> {
    (0..count).map(|seat| Player::new(format!("p{seat}"), format!("P{seat}"))).collect()
}

pub fn table(count: usize, options: TableOptions) -> GameConfiguration {
    GameConfiguration::new(players(count), options).unwrap()
}

pub fn two() -> GameConfiguration {
    table(2, TableOptions::default())
}

/// A round in progress, built by hand.
pub fn playing(config: GameConfiguration, round: Round) -> GameState {
    let mut state = GameState::new(config, 0);
    state.round = Some(round);
    state.phase = Phase::Playing;
    state
}

pub fn round(stock: Vec<Card>, table: Vec<Card>, hands: Vec<Vec<Card>>, turn_seat: usize) -> Round {
    let sides = hands.len();
    Round {
        stock,
        table,
        hands,
        captures: vec![Vec::new(); sides],
        scope: vec![0; sides],
        turn_seat,
        last_capture_side: None,
    }
}

/// A view of a two-handed table, as the Swift bot and coach tests build one.
pub fn two_view(
    hand: Vec<Card>,
    table: Vec<Card>,
    stock: usize,
    turn_seat: usize,
    taken: Option<Vec<Vec<Card>>>,
    opponent_cards: usize,
) -> PlayerView {
    let config = GameConfiguration::with_players(vec![Player::new("a", "A"), Player::new("b", "B")]).unwrap();
    let piles = taken.clone().unwrap_or_default();
    PlayerView {
        seat: 0,
        hand,
        table,
        opponents: vec![Opponent {
            seat: 1,
            player: config.players[1].clone(),
            cards_in_hand: opponent_cards,
            hand: None,
        }],
        stock_count: stock,
        capture_counts: taken.as_ref().map_or(vec![0, 0], |piles| piles.iter().map(Vec::len).collect()),
        captures: piles.first().cloned().unwrap_or_default(),
        captured_by_side: piles,
        last_capture_side: None,
        scope: vec![0, 0],
        scores: vec![0, 0],
        turn_seat: Some(turn_seat),
        phase: Phase::Playing,
        round_number: 1,
        configuration: config.into(),
    }
}
