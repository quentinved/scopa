//! The Swift package's Cirulla tests, ported one for one.

mod common;

use Rank::*;
use Suit::*;
use common::*;
use scopa_rules::domain::{cirulla, coach, deck, rules, scoring};
use scopa_rules::*;

fn genova() -> HouseRules {
    [HouseRule::Cirulla].into()
}

fn options(card: Card, table: &[Card]) -> Vec<CardSet> {
    rules::capture_options(card, table, genova()).iter().map(|option| option.iter().collect()).collect()
}

fn set(cards: &[Card]) -> CardSet {
    cards.iter().collect()
}

fn cirulla_state(hand: Vec<Card>, cards: Vec<Card>) -> GameState {
    playing(
        table(2, TableOptions { house: genova(), ..TableOptions::default() }),
        round(vec![c(King, Swords); 6], cards, vec![hand, vec![c(King, Cups)]], 0),
    )
}

#[test]
fn a_card_takes_what_makes_fifteen_with_it() {
    let table = [c(King, Swords), cl(Four), c(Six, Cups)];
    assert_eq!(options(c(Five, Coins), &table), vec![set(&[c(King, Swords)]), set(&[cl(Four), c(Six, Cups)])]);
    let table = [cl(Three), c(Four, Cups), c(Knave, Swords)];
    assert_eq!(options(c(Seven, Coins), &table), vec![set(&[cl(Three), c(Four, Cups)]), set(&[c(Knave, Swords)])]);
    assert!(rules::capture_options(c(Five, Coins), &[c(King, Swords)], HouseRules::NONE).is_empty());
}

#[test]
fn a_card_of_its_own_rank_must_still_be_taken() {
    let table = [c(King, Swords), cl(Five), c(Five, Cups)];
    assert_eq!(options(c(King, Coins), &table), vec![set(&[c(King, Swords)])]);
}

#[test]
fn the_ace_sweeps_a_table_with_no_ace_and_meets_an_ace_otherwise() {
    let table = vec![cl(Five), c(Knave, Cups), c(Three, Swords)];
    assert_eq!(rules::capture_options(cl(Ace), &table, genova()), vec![table.clone()]);
    assert!(rules::capture_options(cl(Ace), &[], genova()).is_empty());
    let table = [c(Ace, Swords), cl(King), c(Four, Cups), cl(Two)];
    assert_eq!(options(c(Ace, Cups), &table), vec![set(&[c(Ace, Swords)]), set(&[cl(King), c(Four, Cups)])]);
    // Cirulla's ace governs where asso piglia tutto is on too.
    let both: HouseRules = [HouseRule::Cirulla, HouseRule::AssoPigliaTutto].into();
    assert_eq!(rules::capture_options(cl(Ace), &[c(Ace, Swords), cl(King)], both), vec![vec![c(Ace, Swords)]]);
    assert!(both.sweep_scores(cl(Ace)));
}

#[test]
fn fifteens_are_told_from_sums_and_sweeps() {
    assert!(cirulla::is_fifteen(cl(Five), &[cl(King)]));
    assert!(!cirulla::is_fifteen(cl(Seven), &[cl(Three), cl(Four)]));
    assert!(!cirulla::is_fifteen(cl(Ace), &[cl(King), cl(Four)]));
    assert!(cirulla::is_fifteen(cl(Ace), &[c(Ace, Cups), cl(King), cl(Three)]));
}

#[test]
fn the_aces_sweep_is_a_scopa() {
    let table = vec![cl(Five), c(King, Cups)];
    let before = cirulla_state(vec![cl(Ace), cl(Two)], table.clone());
    let (after, events) = rules::apply(&Move::take(0, cl(Ace), table), &before).unwrap();
    assert_eq!(after.round.unwrap().scope, vec![1, 0]);
    assert!(events.contains(&GameEvent::Scopa { seat: 0 }));
}

#[test]
fn hands_and_the_dealers_table_are_declared() {
    assert_eq!(cirulla::declaration(&[cl(Two), c(Three, Cups), cl(Four)]), Some(Declaration::Buona));
    assert_eq!(cirulla::declaration(&[cl(Two), c(Three, Cups), cl(Five)]), None);
    assert_eq!(cirulla::declaration(&[cl(Two), c(Two, Cups), c(Two, Swords)]), Some(Declaration::Decino));
    assert_eq!(cirulla::declaration(&[Card::MATTA, cl(Knight), c(Knight, Coins)]), Some(Declaration::Decino));
    assert_eq!(cirulla::declaration(&[Card::MATTA, cl(Three), c(Five, Coins)]), Some(Declaration::Buona));
    assert_eq!(cirulla::declaration(&[Card::MATTA, cl(Four), c(Five, Coins)]), None);
    assert_eq!(cirulla::declaration(&[Card::SETTEBELLO, cl(Two), c(Ace, Coins)]), None);
    assert_eq!(cirulla::table_declaration(&[cl(Two), cl(Three), cl(Four), cl(Six)]), Some(Declaration::Quindici));
    assert_eq!(
        cirulla::table_declaration(&[cl(King), c(King, Cups), cl(Five), c(Five, Cups)]),
        Some(Declaration::Trenta)
    );
    assert_eq!(cirulla::table_declaration(&[Card::MATTA, cl(Two), cl(Three), cl(Four)]), Some(Declaration::Quindici));
    assert_eq!(
        cirulla::table_declaration(&[Card::MATTA, cl(King), c(King, Cups), cl(Three)]),
        Some(Declaration::Trenta)
    );
    assert_eq!(cirulla::table_declaration(&[Card::MATTA, cl(King), c(King, Cups), c(King, Swords)]), None);
}

#[test]
fn the_dealer_takes_a_table_of_fifteen_and_hands_declare_in_turn() {
    let config = table(2, TableOptions { house: genova(), ..TableOptions::default() });
    let table_cards = vec![cl(Two), cl(Three), cl(Four), cl(Six)];
    let mine = vec![cl(Ace), c(Two, Cups), cl(Five)];
    let theirs = vec![cl(Seven), c(Seven, Swords), c(Seven, Coins)];
    let stacked = deck::stacked(&table_cards, &[vec![mine.clone(), theirs.clone()]]);
    let (state, events) = rules::deal(&stacked, &GameState::new(config, 0));
    let round = state.round.unwrap();
    assert!(round.table.is_empty());
    assert_eq!(round.captures[0], table_cards);
    assert_eq!(round.scope, vec![1 + 3, 10]);
    assert_eq!(
        events,
        vec![
            GameEvent::Dealt,
            GameEvent::Declared { seat: 0, call: Declaration::Quindici, cards: table_cards },
            GameEvent::Declared { seat: 1, call: Declaration::Decino, cards: theirs },
            GameEvent::Declared { seat: 0, call: Declaration::Buona, cards: mine },
        ]
    );
}

#[test]
fn no_two_aces_are_dealt_face_up() {
    let config = table(2, TableOptions { house: genova(), ..TableOptions::default() });
    for seed in 1..=200 {
        let deck = rules::shuffled_deck(Some(&config), &mut SeededGenerator::new(seed));
        assert!(deck[deck.len() - 4..].iter().filter(|card| card.rank == Ace).count() < 2);
    }
}

#[test]
fn the_piccola_is_the_napola_counted_once() {
    let run = vec![c(Ace, Coins), c(Two, Coins), c(Three, Coins), c(Four, Coins)];
    let score = |house: HouseRules| {
        scoring::score(&[run.clone(), vec![cl(Two)]], &[0, 0], PrimieraRule::Classic, TieRule::Classic, house)
    };
    assert_eq!(score(genova()).points_for(ScoreCategory::Napola, 0), 4);
    assert_eq!(score(genova()).points, score([HouseRule::Cirulla, HouseRule::Napola].into()).points);
}

#[test]
fn picking_cirulla_takes_off_what_clashes() {
    let rules: HouseRules =
        [HouseRule::Scopone, HouseRule::Napola, HouseRule::AssoPigliaTutto, HouseRule::ReBello].into();
    assert_eq!(rules.picking(HouseRule::Cirulla), [HouseRule::Cirulla, HouseRule::ReBello].into());
    let genova_bello: HouseRules = [HouseRule::Cirulla, HouseRule::ReBello].into();
    assert_eq!(genova_bello.picking(HouseRule::Scopone), [HouseRule::Scopone, HouseRule::ReBello].into());
    assert_eq!(HouseRule::Cirulla.includes(), [HouseRule::Napola].into());
}

#[test]
fn a_player_says_what_their_build_plays() {
    let old: Player = serde_json::from_str(r#"{"id":"a","name":"A"}"#).unwrap();
    assert!(old.plays.is_none() && old.can_play(HouseRule::ORIGINAL) && !old.can_play(genova()));
    assert!(Player::bot("b", "B").can_play(genova()));
    let later: Player = serde_json::from_str(r#"{"id":"a","name":"A","plays":["cirulla","briscola"]}"#).unwrap();
    assert_eq!(later.plays, Some(genova()));
    assert!(later.can_play(genova()));
    assert!(!serde_json::to_string(&old).unwrap().contains("plays"));
}

#[test]
fn the_coach_names_a_fifteen() {
    let view = cirulla_state(vec![cl(Five), c(Two, Cups)], vec![c(King, Cups), c(Three, Swords)]).view(0);
    let five = coach::counsel(cl(Five), &view).unwrap();
    assert_eq!(five.captures, vec![c(King, Cups)]);
    assert!(five.reasons.contains(&Note::MakesFifteen));
}
