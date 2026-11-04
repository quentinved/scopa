//! Held to what the iPhone does: every fixture here was written by Swift's own ScopaCore
//! (see `golden-gen`), and Rust has to come out the same, to the bit.

mod common;

use std::collections::BTreeSet;

use common::*;
use scopa_rules::coach::{self, Note};
use scopa_rules::domain::{daily_deal, deck, ranking, rules, search};
use scopa_rules::*;
use serde_json::{Value, json};

// MARK: Randomness

#[test]
fn seeded_generator_is_split_mix() {
    let fixture = load("random");
    for entry in fixture["seeds"].as_array().unwrap() {
        let mut rng = SeededGenerator::new(u64_of(&entry["seed"]));
        for expected in entry["next"].as_array().unwrap() {
            assert_eq!(rng.next(), u64_of(expected));
        }
    }
}

#[test]
fn bounded_draws_reject_like_swift() {
    let fixture = load("random");
    let mut rng = SeededGenerator::new(7);
    for pair in fixture["bounded"].as_array().unwrap() {
        assert_eq!(rng.next_below(u64_of(&pair[0])), u64_of(&pair[1]), "bound {}", pair[0]);
    }
    let mut rng = SeededGenerator::new(9);
    for triple in fixture["ints"].as_array().unwrap() {
        let range = i64_of(&triple[0])..i64_of(&triple[1]);
        assert_eq!(rng.int_in(range.clone()), i64_of(&triple[2]), "range {range:?}");
    }
}

#[test]
fn doubles_are_the_same_bits() {
    let fixture = load("random");
    let mut rng = SeededGenerator::new(11);
    for expected in fixture["doubles"].as_array().unwrap() {
        assert_eq!(rng.unit_double().to_bits(), u64_of(expected));
    }
}

#[test]
fn shuffles_and_picks_match() {
    let fixture = load("random");
    for entry in fixture["shuffles"].as_array().unwrap() {
        let mut rng = SeededGenerator::new(u64_of(&entry["seed"]));
        let items: Vec<i64> = (0..i64_of(&entry["count"])).collect();
        let shuffled = rng.shuffled(&items);
        assert_eq!(json(&shuffled), entry["shuffled"], "seed {} count {}", entry["seed"], entry["count"]);
        assert_eq!(rng.next(), u64_of(&entry["after"]));
    }
    let mut rng = SeededGenerator::new(13);
    for pair in fixture["elements"].as_array().unwrap() {
        let items: Vec<i64> = (0..i64_of(&pair[0])).collect();
        assert_eq!(*rng.random_element(&items).unwrap(), i64_of(&pair[1]));
    }
    assert_eq!(rng.next(), u64_of(&fixture["elementsAfter"]));
}

// MARK: Decks

#[test]
fn shuffled_decks_match_for_every_table() {
    let fixture = load("decks");
    assert_same(&deck::STANDARD.to_vec(), &fixture["standard"], "standard deck");
    for entry in fixture["decks"].as_array().unwrap() {
        let config: Option<GameConfiguration> = decode(&entry["configuration"]);
        let mut rng = SeededGenerator::new(u64_of(&entry["seed"]));
        let shuffled = rules::shuffled_deck(config.as_ref(), &mut rng);
        let context = format!("{} seed {}", entry["table"], entry["seed"]);
        assert_same(&shuffled, &entry["deck"], &context);
        assert_eq!(rng.next(), u64_of(&entry["after"]), "{context}: draws used");
    }
    for entry in fixture["plain"].as_array().unwrap() {
        let mut rng = SeededGenerator::new(u64_of(&entry["seed"]));
        assert_same(&deck::shuffled(&mut rng), &entry["deck"], "Deck.shuffled");
    }
    let c = Card::new;
    let stacked = deck::stacked(
        &[c(Rank::Ace, Suit::Coins), c(Rank::Two, Suit::Cups)],
        &[
            vec![vec![c(Rank::Three, Suit::Swords)], vec![c(Rank::Four, Suit::Clubs)]],
            vec![vec![c(Rank::Five, Suit::Coins)], vec![c(Rank::King, Suit::Cups)]],
        ],
    );
    assert_same(&stacked, &fixture["stacked"], "stacked");
}

// MARK: Ranking and the house

#[test]
fn the_ladder_matches() {
    let fixture = load("ranking");
    for entry in fixture["standings"].as_array().unwrap() {
        let standing = ranking::standing(i64_of(&entry["rating"]));
        assert_eq!(standing.league as i64, i64_of(&entry["league"]));
        assert_eq!(standing.division, i64_of(&entry["division"]));
        assert_eq!(standing.progress, i64_of(&entry["progress"]));
        assert_eq!(standing.title(), entry["title"].as_str().unwrap());
        assert_eq!(standing.step(), i64_of(&entry["step"]));
        assert_eq!(standing.points(), entry["points"].as_i64());
        assert_same(&standing, &entry["swift"], "standing");
        assert_eq!(decode::<Standing>(&entry["swift"]), standing);
    }
    for entry in fixture["points"].as_array().unwrap() {
        let league = League::from_raw_value(i64_of(&entry[2])).unwrap();
        assert_eq!(ranking::points(entry[0].as_bool().unwrap(), i64_of(&entry[1]), league), i64_of(&entry[3]));
    }
    for entry in fixture["changes"].as_array().unwrap() {
        let others: Vec<i64> = entry["others"].as_array().unwrap().iter().map(i64_of).collect();
        let change = ranking::change(
            i64_of(&entry["rating"]),
            &others,
            entry["won"].as_bool().unwrap(),
            entry["winner"].as_i64(),
            i64_of(&entry["streak"]),
        );
        assert_eq!(change, i64_of(&entry["change"]), "{entry}");
    }
    for entry in fixture["house"].as_array().unwrap() {
        let house = BotStrength::house(i64_of(&entry["step"]), i64_of(&entry["losses"]));
        let expected = strength(&entry["strength"]);
        assert_eq!(house.searches, expected.searches);
        assert_eq!(house.follows.to_bits(), expected.follows.to_bits(), "{entry}");
    }
    for entry in fixture["leagues"].as_array().unwrap() {
        let league = League::from_raw_value(i64_of(&entry["league"])).unwrap();
        assert_eq!(league.name(), entry["name"].as_str().unwrap());
        assert_eq!(league.is_forgiving(), entry["isForgiving"].as_bool().unwrap());
        assert_eq!(league.has_divisions(), entry["hasDivisions"].as_bool().unwrap());
        assert_eq!(ranking::floor(league), i64_of(&entry["floor"]));
        assert_eq!(BotStrength::house_in(league).follows.to_bits(), strength(&entry["house"]).follows.to_bits());
    }
    for entry in fixture["houseRatings"].as_array().unwrap() {
        assert_eq!(ranking::house_rating(i64_of(&entry[0]), i64_of(&entry[1])), i64_of(&entry[2]));
    }
    for entry in fixture["apply"].as_array().unwrap() {
        let (rating, floor) = ranking::apply(i64_of(&entry[0]), i64_of(&entry[1]), i64_of(&entry[2]));
        assert_eq!((rating, floor), (i64_of(&entry[3]), i64_of(&entry[4])));
    }
    for entry in fixture["houseChanges"].as_array().unwrap() {
        let change = ranking::house_change(entry[0].as_bool().unwrap(), i64_of(&entry[1]), i64_of(&entry[2]));
        assert_eq!(change, i64_of(&entry[3]));
    }
    for entry in fixture["houseSteps"].as_array().unwrap() {
        let steps: Vec<i64> = entry[0].as_array().unwrap().iter().map(i64_of).collect();
        assert_eq!(ranking::house_step(&steps), i64_of(&entry[1]));
    }
    for entry in fixture["levels"].as_array().unwrap() {
        let level: BotLevel = decode(&entry["level"]);
        assert_eq!(level.strength().follows.to_bits(), strength(&entry["strength"]).follows.to_bits());
        assert_eq!(level.strength().searches, strength(&entry["strength"]).searches);
    }
    for entry in fixture["campioni"].as_array().unwrap() {
        assert_eq!(ranking::is_campione(entry[0].as_i64(), i64_of(&entry[1])), entry[2].as_bool().unwrap());
    }
    for (wins, expected) in (-1..=12).zip(fixture["streakBonus"].as_array().unwrap()) {
        assert_eq!(ranking::streak_bonus(wins), i64_of(expected));
    }
    let constants = &fixture["constants"];
    assert_eq!(ranking::GRAND_FLOOR, i64_of(&constants["grandFloor"]));
    assert_eq!(ranking::GRAND_STEP, i64_of(&constants["grandStep"]));
    assert_eq!(ranking::TOP, i64_of(&constants["top"]));
    assert_eq!(BotStrength::TOP_STEP, i64_of(&constants["topStep"]));
}

// MARK: JSON

fn round_trip(kind: &str, value: &Value) -> Value {
    fn through<T: serde::Serialize + serde::de::DeserializeOwned + PartialEq + std::fmt::Debug>(
        value: &Value,
    ) -> Value {
        let decoded: T = decode(value);
        let encoded = json(&decoded);
        // What Rust writes reads back as the same value.
        assert_eq!(decode::<T>(&encoded), decoded);
        encoded
    }
    match kind {
        "Card" => through::<Card>(value),
        "Move" => through::<Move>(value),
        "MoveError" => through::<MoveError>(value),
        "RoundScore" => through::<RoundScore>(value),
        "GameEvent" => through::<GameEvent>(value),
        "Phase" => through::<Phase>(value),
        "Player" => through::<Player>(value),
        "GameConfiguration" => through::<GameConfiguration>(value),
        "GameState" => through::<GameState>(value),
        "PlayerView" => through::<PlayerView>(value),
        "GameRecord" => through::<GameRecord>(value),
        "ScorePad" => through::<ScorePad>(value),
        "Standing" => through::<Standing>(value),
        other => panic!("no type {other}"),
    }
}

fn refuses(kind: &str, input: &str) -> bool {
    fn fails<T: serde::de::DeserializeOwned>(input: &str) -> bool {
        serde_json::from_str::<T>(input).is_err()
    }
    match kind {
        "Card" => fails::<Card>(input),
        "Player" => fails::<Player>(input),
        "GameConfiguration" => fails::<GameConfiguration>(input),
        "RoundScore" => fails::<RoundScore>(input),
        "GameEvent" => fails::<GameEvent>(input),
        "Phase" => fails::<Phase>(input),
        "ScorePad" => fails::<ScorePad>(input),
        other => panic!("no type {other}"),
    }
}

#[test]
fn every_type_reads_and_writes_what_swift_does() {
    let fixture = load("wire");
    let samples = fixture["samples"].as_array().unwrap();
    for sample in samples {
        let kind = sample["type"].as_str().unwrap();
        let written = match sample.get("input") {
            // An older build's JSON, read here and written back: what Swift writes for it.
            Some(input) => round_trip(kind, &serde_json::from_str(input.as_str().unwrap()).unwrap()),
            None => round_trip(kind, &sample["swift"]),
        };
        assert_eq!(
            normalize(&written),
            normalize(&sample["swift"]),
            "{kind}: {}",
            sample.get("input").unwrap_or(&sample["swift"])
        );
    }
    for refused in fixture["refused"].as_array().unwrap() {
        let kind = refused["type"].as_str().unwrap();
        let input = refused["input"].as_str().unwrap();
        assert!(refuses(kind, input), "{kind} read {input}, which Swift refuses");
    }
    assert!(samples.len() > 60);
}

#[test]
fn rust_writes_keys_in_declaration_order() {
    let config = GameConfiguration::with_players(vec![Player::new("a", "A"), Player::bot("b", "B")]).unwrap();
    assert_eq!(
        serde_json::to_string(&config).unwrap(),
        r#"{"players":[{"id":"a","name":"A"},{"id":"b","name":"B","isBot":true}],"teams":false,"targetScore":11,"turnClock":"off","primiera":"mostSevens","ties":"classic"}"#
    );
    assert_eq!(serde_json::to_string(&GameEvent::Dealt).unwrap(), r#"{"dealt":{}}"#);
    assert_eq!(serde_json::to_string(&Phase::Finished { winner_side: 1 }).unwrap(), r#"{"finished":{"winnerSide":1}}"#);
}

// MARK: Whole games

#[test]
fn every_game_plays_out_the_same() {
    let fixture = load("games");
    for game in fixture.as_array().unwrap() {
        check_game(game);
    }
}

#[test]
fn the_daily_deal_is_the_same_everywhere() {
    let fixture = load("daily");
    for entry in fixture["days"].as_array().unwrap() {
        let day = entry["day"].as_str().unwrap();
        assert_eq!(daily_deal::seed(day), u64_of(&entry["seed"]), "{day}");
        let mut rng = daily_deal::generator(day);
        assert_same(&rules::shuffled_deck(None, &mut rng), &entry["deck"], day);
    }
    for game in fixture["games"].as_array().unwrap() {
        check_game(game);
    }
    assert_eq!(daily_deal::day(2026, 9, 8), "2026-09-08");
    assert_eq!(daily_deal::day(987, 1, 2), "0987-01-02");
}

#[test]
fn practice_deals_teach_the_same_hand() {
    let fixture = load("practice");
    for entry in fixture.as_array().unwrap() {
        let rule: HouseRule = decode(&entry["rule"]);
        let deal = rule.practice();
        assert_eq!(deal.seats, usize_of(&entry["seats"]));
        assert_eq!(deal.teams(), entry["teams"].as_bool().unwrap());
        assert_same(&deal.deck, &entry["deck"], "deck");
        assert_same(&deal.moves, &entry["moves"], "moves");
        assert_same(&deal.bot_moves(), &entry["botMoves"], "bot moves");

        let players = (0..deal.seats).map(|seat| Player::new(format!("p{seat}"), format!("P{seat}"))).collect();
        let options =
            TableOptions { teams: deal.teams(), target_score: 1, house: [rule].into(), ..TableOptions::default() };
        let mut session =
            GameSession::new(GameConfiguration::new(players, options).unwrap(), 0, SeededGenerator::new(0));
        let mut batches = vec![session.start_round_with(deal.deck.clone())];
        let mut played = Vec::new();
        for mv in &deal.moves {
            played.push(deal.played(&session.state().view(0)));
            batches.push(session.play(mv.clone()).unwrap());
        }
        assert_same(&batches, &entry["batches"], "batches");
        assert_same(session.state(), &entry["final"], "final");
        assert_same(session.record(), &entry["record"], "record");
        assert_eq!(json(&played), entry["played"]);
    }
}

#[test]
fn scatouch_swaps_and_deals_ahead_the_same() {
    let fixture = load("scatouch");
    for entry in fixture["states"].as_array().unwrap() {
        let state: GameState = decode(&entry["state"]);
        assert_same(&state.upcoming_deals(), &entry["upcomingDeals"], "upcoming deals");
        for swap in entry["swaps"].as_array().unwrap() {
            let held: Card = decode(&swap["held"]);
            let wanted: Card = decode(&swap["wanted"]);
            match state.swapping(held, usize_of(&swap["seat"]), wanted) {
                Ok(next) => assert_same(&next, &swap["result"], "swap"),
                Err(error) => assert_eq!(swap["result"].as_str(), Some(error.raw_value())),
            }
        }
    }
    let scenario = &fixture["scenario"];
    let players = (0..3).map(|seat| Player::new(format!("p{seat}"), format!("P{seat}"))).collect();
    let mut session = GameSession::new(GameConfiguration::with_players(players).unwrap(), 0, SeededGenerator::new(21));
    session.start_round();
    for _ in 0..4 {
        session.play(automatic_move(session.state()).unwrap()).unwrap();
    }
    let round = session.state().round.clone().unwrap();
    let (held, wanted) = (round.hands[1][0], *round.stock.last().unwrap());
    assert_same(&held, &scenario["held"], "held");
    assert_same(&wanted, &scenario["wanted"], "wanted");
    session.swap(held, 1, wanted).unwrap();
    for _ in 0..7 {
        session.play(automatic_move(session.state()).unwrap()).unwrap();
    }
    assert_same(session.record(), &scenario["record"], "record");
    assert_same(session.state(), &scenario["final"], "final");
    assert_eq!(session.record().replay().final_state, *session.state());
}

// MARK: Positions: the bots, the search, the coach and the hand

fn note_json(note: &Note) -> Value {
    let (name, value): (&str, Option<i64>) = match note {
        Note::Sweeps => ("sweeps", None),
        Note::TakesSettebello => ("takesSettebello", None),
        Note::TakesCoins(count) => ("takesCoins", Some(*count as i64)),
        Note::TakesCards(count) => ("takesCards", Some(*count as i64)),
        Note::TakesTheLeftovers => ("takesTheLeftovers", None),
        Note::MakesFifteen => ("makesFifteen", None),
        Note::OnlyMove => ("onlyMove", None),
        Note::NothingMatches => ("nothingMatches", None),
        Note::CheapestToLose => ("cheapestToLose", None),
        Note::GivesTheSettebello => ("givesTheSettebello", None),
        Note::GivesACoin => ("givesACoin", None),
        Note::GivesAGoodCard(rank) => ("givesAGoodCard", Some(i64::from(rank.value()))),
        Note::LeavesASweep(rank) => ("leavesASweep", Some(i64::from(rank.value()))),
        Note::LeavesTheSettebello => ("leavesTheSettebello", None),
    };
    match value {
        Some(value) => json!({"note": name, "value": value}),
        None => json!({"note": name}),
    }
}

fn counsel_json(counsel: &Counsel) -> Value {
    json!({
        "card": json(&counsel.card), "captures": json(&counsel.captures), "sweeps": counsel.sweeps,
        "standing": counsel.standing.raw_value(),
        "reasons": counsel.reasons.iter().map(note_json).collect::<Vec<_>>(),
        "warnings": counsel.warnings.iter().map(note_json).collect::<Vec<_>>(),
    })
}

fn reading_json(reading: &Reading) -> Value {
    json!({
        "card": json(&reading.card), "captures": json(&reading.captures), "sweeps": reading.sweeps,
        "notes": reading.notes.iter().map(note_json).collect::<Vec<_>>(),
        "answer": reading.answer.as_ref().map(counsel_json),
    })
}

fn action_json(action: Option<Action>) -> Value {
    match action {
        None => Value::Null,
        Some(Action::Lay) => json!({"action": "lay"}),
        Some(Action::Take { cards, sweeps }) => json!({"action": "take", "cards": json(&cards), "sweeps": sweeps}),
        Some(Action::ChooseWhatToTake) => json!({"action": "chooseWhatToTake"}),
        Some(Action::NotAllowed) => json!({"action": "notAllowed"}),
    }
}

fn selection_json(selection: &HandSelection, view: &PlayerView) -> Value {
    json!({
        "card": selection.card().map(|card| json(&card)),
        "chosen": json(&selection.chosen().to_vec()),
        "action": action_json(selection.action(view)),
        "move": selection.move_in(view).map(|chosen| json(&chosen)),
    })
}

fn tap_json(tap: HandTap) -> Value {
    json!(if tap == HandTap::Play { "play" } else { "select" })
}

fn check_selections(view: &PlayerView, levels: &Value, context: &str) {
    for level in levels.as_array().unwrap() {
        let assist: AssistLevel = decode(&level["assist"]);
        let fresh = HandSelection::new(assist, view.configuration.house);
        assert_eq!(view.hand.len(), level["cards"].as_array().unwrap().len(), "{context}");
        for (card, entry) in view.hand.iter().zip(level["cards"].as_array().unwrap()) {
            let context = format!("{context}, {assist:?}, {card}");
            let mut selected = fresh;
            selected.select(*card, &view.table);
            assert_same(&selection_json(&selected, view), &entry["selected"], &format!("{context}: select"));
            assert_same(
                &selected.capturable(&view.table).to_vec(),
                &entry["capturable"],
                &format!("{context}: capturable"),
            );
            let mut tapped = selected;
            let tap = tapped.tap_in_hand(*card, view);
            assert_same(
                &json!([tap_json(tap), selection_json(&tapped, view)]),
                &entry["tapInHand"],
                &format!("{context}: tap in hand"),
            );
            let mut one_tap = fresh;
            let tap = one_tap.tap_to_play(*card, view);
            assert_same(
                &json!([tap_json(tap), selection_json(&one_tap, view)]),
                &entry["tapToPlay"],
                &format!("{context}: tap to play"),
            );
            let mut flicked = fresh;
            let tap = flicked.flick(*card, view);
            assert_same(
                &json!([tap_json(tap), selection_json(&flicked, view)]),
                &entry["flick"],
                &format!("{context}: flick"),
            );
            assert_eq!(view.table.len(), entry["toggles"].as_array().unwrap().len(), "{context}");
            let mut toggled = selected;
            for (table_card, expected) in view.table.iter().zip(entry["toggles"].as_array().unwrap()) {
                toggled.toggle(*table_card, &view.table);
                assert_same(&selection_json(&toggled, view), expected, &format!("{context}: toggle {table_card}"));
            }
            for (table_card, expected) in view.table.iter().zip(entry["completing"].as_array().unwrap()) {
                let completed = selected.completing(*table_card, view).map(|done| selection_json(&done, view));
                assert_same(&completed, expected, &format!("{context}: completing {table_card}"));
            }
            let mut reselected = selected;
            reselected.select(*card, &view.table);
            assert_same(&selection_json(&reselected, view), &entry["reselected"], &format!("{context}: reselect"));
        }
        assert_same(&fresh.plays_on_tap(view, true), &level["playsOnTap"], context);
        assert_same(&fresh.plays_on_tap(view, false), &level["playsOnSecondTap"], context);
    }
}

#[test]
fn every_position_is_weighed_searched_and_coached_the_same() {
    let fixture = load("positions");
    assert!(fixture.as_array().unwrap().len() > 100);
    for (index, position) in fixture.as_array().unwrap().iter().enumerate() {
        let context = format!("position {index}");
        let view: PlayerView = decode(&position["view"]);
        assert_same(&view, &position["view"], &context);

        let evaluated: Vec<Value> = Bot::default()
            .evaluate(&view)
            .iter()
            .map(|scored| json!({"move": json(&scored.r#move), "score": scored.score}))
            .collect();
        assert_same(&evaluated, &position["evaluate"], &format!("{context}: evaluate"));
        assert_same(&automatic_move_for_view(&view), &position["automatic"], &format!("{context}: automatic move"));

        for bot in position["bots"].as_array().unwrap() {
            let mut rng = SeededGenerator::new(u64_of(&bot["seed"]));
            let strength = strength(&bot["strength"]);
            let chosen = Bot::new(strength).choose(&view, &mut rng);
            assert_same(&chosen, &bot["move"], &format!("{context}: bot {strength:?}"));
            assert_eq!(rng.next(), u64_of(&bot["after"]), "{context}: bot {strength:?} drew differently");
        }

        if let Some(expected) = position.get("opinions") {
            let mut rng = SeededGenerator::new(1_000 + index as u64);
            let opinions = search::opinions(&view, &mut rng);
            match (opinions, expected.as_array()) {
                (None, None) => {}
                (Some(opinions), Some(expected)) => {
                    assert_eq!(opinions.len(), expected.len(), "{context}: opinions");
                    for ((chosen, value), theirs) in opinions.iter().zip(expected) {
                        assert_same(chosen, &theirs["move"], &format!("{context}: opinion"));
                        assert_eq!(
                            value.to_bits(),
                            u64_of(&theirs["value"]),
                            "{context}: {chosen:?} is worth {value}, Swift says {}",
                            bits(&theirs["value"])
                        );
                    }
                }
                (ours, theirs) => panic!("{context}: opinions {ours:?} against {theirs:?}"),
            }
            assert_eq!(rng.next(), u64_of(&position["opinionsAfter"]), "{context}: search drew differently");
            assert_eq!(search::world_count(&view), usize_of(&position["worldCount"]));
        }

        let counsels: Vec<Value> = coach::hand(&view).iter().map(counsel_json).collect();
        assert_same(&counsels, &position["coach"], &format!("{context}: coach"));
        if let Some(expected) = position.get("reading") {
            let other: PlayerView = decode(&position["other"]);
            let last = position_last(&fixture, index);
            let (card, captures, sweeps) = last;
            assert_same(
                &reading_json(&coach::reading(card, &captures, sweeps, &view)),
                expected,
                &format!("{context}: reading"),
            );
            assert_same(
                &reading_json(&coach::reading(card, &captures, sweeps, &other)),
                &position["otherReading"],
                &format!("{context}: reading from the next chair"),
            );
        }
        check_selections(&view, &position["selections"], &context);
    }
}

/// The move before a position, as Swift's reading of it records it.
fn position_last(fixture: &Value, index: usize) -> (Card, Vec<Card>, bool) {
    let reading = &fixture[index]["reading"];
    (decode(&reading["card"]), decode(&reading["captures"]), reading["sweeps"].as_bool().unwrap())
}

// MARK: Reviews

fn review_json(review: &MoveReview) -> Value {
    json!({
        "id": review.id, "round": review.round, "seat": review.seat,
        "move": json(&review.r#move), "best": json(&review.best), "gap": review.gap,
        "verdict": json(&review.verdict), "sweeps": review.sweeps(),
    })
}

fn summary_json(summary: &Summary) -> Value {
    json!({
        "accuracy": summary.accuracy,
        "counts": Verdict::ALL.iter().filter_map(|verdict| summary.counts.get(verdict).map(|count| json!([json(verdict), count]))).collect::<Vec<_>>(),
        "lessons": summary.lessons.iter().map(|review| review.id).collect::<Vec<_>>(),
        "highlights": summary.highlights.iter().map(|review| review.id).collect::<Vec<_>>(),
        "praiseCount": summary.praise_count(),
        "lessonCount": summary.lesson_count(),
    })
}

#[test]
fn reviews_read_every_game_the_same() {
    let fixture = load("reviews");
    for entry in fixture.as_array().unwrap() {
        let name = entry["name"].as_str().unwrap();
        let record: GameRecord = decode(&entry["record"]);
        assert_eq!(record.signature(), u64_of(&entry["signature"]));
        let review = review::review(&record, None, None);
        assert_eq!(review.moves.len(), entry["moves"].as_array().unwrap().len(), "{name}");
        let moves: Vec<Value> = review.moves.iter().map(review_json).collect();
        assert_same(&moves, &entry["moves"], &format!("{name}: verdicts"));
        let seat_zero = BTreeSet::from([0]);
        let mine = review::review(&record, Some(&seat_zero), None);
        assert_same(
            &mine.moves.iter().map(review_json).collect::<Vec<_>>(),
            &entry["seatZero"],
            &format!("{name}: seat 0"),
        );
        for summary in entry["summaries"].as_array().unwrap() {
            let seat = usize_of(&summary["seat"]);
            assert_same(&summary_json(&review.summary(seat, None)), &summary["whole"], &format!("{name}: seat {seat}"));
            for pair in summary["rounds"].as_array().unwrap() {
                let round = usize_of(&pair[0]);
                assert_same(
                    &summary_json(&review.summary(seat, Some(round))),
                    &pair[1],
                    &format!("{name}: seat {seat} round {round}"),
                );
            }
        }

        // Read a round at a time, the game comes out as if read once at the end: the same
        // moves, and every round kept as it was first judged. (A shorter record has another
        // signature, so its second looks are seeded differently; Swift compares no more.)
        let mut earlier: Option<GameReview> = None;
        for count in 1..=record.rounds.len() {
            let partial = GameRecord { rounds: record.rounds[..count].to_vec(), ..record.clone() };
            let next = review::review(&partial, Some(&seat_zero), earlier.as_ref());
            if let Some(earlier) = &earlier {
                assert_eq!(next.moves[..earlier.moves.len()], earlier.moves[..]);
            }
            earlier = Some(next);
        }
        let earlier = earlier.unwrap();
        let ids = |review: &GameReview| {
            review.moves.iter().map(|judged| (judged.id, judged.r#move.clone())).collect::<Vec<_>>()
        };
        assert_eq!(ids(&earlier), ids(&mine), "{name}: read round by round");
    }
}

use scopa_rules::domain::review;
