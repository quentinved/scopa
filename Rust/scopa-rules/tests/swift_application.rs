//! The Swift package's tests of the hand selection, one-tap play, flicks and the event
//! digest, ported one for one.

mod common;

use Rank::*;
use Suit::*;
use common::*;
use scopa_rules::domain::rules;
use scopa_rules::*;

fn tap_view(hand: Vec<Card>, table: Vec<Card>, turn: usize) -> PlayerView {
    playing(two(), round(vec![cl(King); 10], table, vec![hand, vec![c(Two, Swords)]], turn)).view(0)
}

#[test]
fn a_lone_take_goes_at_the_first_tap_or_flick() {
    let three = c(Three, Coins);
    let view = tap_view(vec![c(Three, Cups)], vec![three, cl(King)], 0);
    for level in AssistLevel::ALL {
        for flick in [false, true] {
            let mut selection = HandSelection::new(level, HouseRules::NONE);
            let tap = if flick {
                selection.flick(c(Three, Cups), &view)
            } else {
                selection.tap_to_play(c(Three, Cups), &view)
            };
            assert_eq!(tap, HandTap::Play, "{level:?}");
            assert_eq!(selection.move_in(&view), Some(Move::take(0, c(Three, Cups), vec![three])), "{level:?}");
        }
    }
}

#[test]
fn a_card_that_matches_nothing_is_laid_at_the_first_tap() {
    let view = tap_view(vec![c(Two, Cups)], vec![cl(King), cl(Knight)], 0);
    for level in AssistLevel::ALL {
        for flick in [false, true] {
            let mut selection = HandSelection::new(level, HouseRules::NONE);
            let tap =
                if flick { selection.flick(c(Two, Cups), &view) } else { selection.tap_to_play(c(Two, Cups), &view) };
            assert_eq!(tap, HandTap::Play);
            assert_eq!(selection.move_in(&view), Some(Move::lay(0, c(Two, Cups))));
        }
    }
}

#[test]
fn a_choice_is_left_to_the_player() {
    let table = vec![cl(Ace), cl(Four), cl(Two), cl(Three)];
    let view = tap_view(vec![cl(Five)], table, 0);
    for level in AssistLevel::ALL {
        let mut selection = HandSelection::new(level, HouseRules::NONE);
        assert_eq!(selection.tap_to_play(cl(Five), &view), HandTap::Select);
        assert!(selection.is_empty());
        let mut flicked = HandSelection::new(level, HouseRules::NONE);
        assert_eq!(flicked.flick(cl(Five), &view), HandTap::Select);
        assert_eq!(flicked.card(), Some(cl(Five)));
    }
}

#[test]
fn nothing_goes_out_of_turn() {
    let view = tap_view(vec![c(Two, Cups)], vec![cl(King)], 1);
    let mut selection = HandSelection::new(AssistLevel::Beginner, HouseRules::NONE);
    assert_eq!(selection.tap_to_play(c(Two, Cups), &view), HandTap::Select);
    assert_eq!(selection.flick(c(Two, Cups), &view), HandTap::Select);
    assert!(selection.is_empty());
}

#[test]
fn the_card_tapped_is_the_one_that_goes() {
    let table = vec![cl(Ace), cl(Four), cl(Two), cl(Three)];
    let view = tap_view(vec![cl(Five), c(King, Cups)], table.clone(), 0);
    let mut selection = HandSelection::new(AssistLevel::Normal, HouseRules::NONE);
    selection.select(cl(Five), &table);
    assert_eq!(selection.tap_to_play(c(King, Cups), &view), HandTap::Play);
    assert_eq!(selection.move_in(&view).unwrap().card, c(King, Cups));
    assert_eq!(selection.chosen(), table.iter().collect());
}

#[test]
fn a_half_built_take_is_not_sent_and_a_built_one_is_flicked_as_built() {
    let table = vec![cl(Ace), cl(Two), cl(King)];
    let view = tap_view(vec![c(Three, Cups)], table.clone(), 0);
    let mut selection = HandSelection::new(AssistLevel::Normal, HouseRules::NONE);
    selection.select(c(Three, Cups), &table);
    selection.toggle(cl(Ace), &table);
    assert_eq!(selection.tap_to_play(c(Three, Cups), &view), HandTap::Select);
    assert_eq!(selection.chosen().to_vec(), vec![cl(Ace)]);

    let view = tap_view(vec![cl(Five)], vec![cl(Ace), cl(Four), cl(Two), cl(Three)], 0);
    let mut selection = HandSelection::new(AssistLevel::Normal, HouseRules::NONE);
    selection.select(cl(Five), &view.table);
    selection.toggle(cl(Ace), &view.table);
    selection.toggle(cl(Four), &view.table);
    assert_eq!(selection.flick(cl(Five), &view), HandTap::Play);
    assert_eq!(selection.move_in(&view), Some(Move::take(0, cl(Five), vec![cl(Ace), cl(Four)])));
}

#[test]
fn the_hint_knows_which_cards_go_at_once() {
    let table = vec![cl(Ace), cl(Four), cl(Two), cl(Three)];
    let view = tap_view(vec![cl(Five), c(King, Cups), c(Ace, Cups)], table.clone(), 0);
    let mut selection = HandSelection::new(AssistLevel::Beginner, HouseRules::NONE);
    assert_eq!(selection.plays_on_tap(&view, true), vec![c(King, Cups), c(Ace, Cups)]);
    assert!(selection.plays_on_tap(&view, false).is_empty());
    selection.select(c(King, Cups), &table);
    assert_eq!(selection.plays_on_tap(&view, false), vec![c(King, Cups)]);
}

#[test]
fn a_beginner_is_never_offered_a_move_the_rules_refuse() {
    for count in 2..=4 {
        let config = table(count, TableOptions { teams: count == 4, ..TableOptions::default() });
        let mut session = GameSession::new(config, 0, SeededGenerator::new(2024));
        let mut rng = SeededGenerator::new(11);
        while !session.state().is_finished() {
            session.start_round();
            while session.state().phase == Phase::Playing {
                let state = session.state().clone();
                let round = state.round.as_ref().unwrap();
                let view = state.view(round.turn_seat);
                for card in &round.hands[round.turn_seat] {
                    let mut selection = HandSelection::new(AssistLevel::Beginner, HouseRules::NONE);
                    selection.select(*card, &round.table);
                    let Some(action) = selection.action(&view).filter(Action::is_playable) else { continue };
                    let chosen = selection.move_in(&view).unwrap_or_else(|| panic!("offered {action:?} with no move"));
                    assert_eq!(rules::validate(&chosen, &state), Ok(()));
                }
                let card = *rng.random_element(&round.hands[round.turn_seat]).unwrap();
                let options = rules::capture_options(card, &round.table, HouseRules::NONE);
                let capture = rng.random_element(&options).cloned().unwrap_or_default();
                session.play(Move::take(round.turn_seat, card, capture)).unwrap();
            }
        }
    }
}

// MARK: Event digest

const SEVEN: Card = Card::SETTEBELLO;
const THREE: Card = Card::new(Three, Cups);
const FOUR: Card = Card::new(Four, Swords);

fn score(points: Vec<i32>, scope: Vec<i32>) -> RoundScore {
    RoundScore::new(points, Default::default(), scope)
}

#[test]
fn event_digests() {
    let digest = EventDigest::new(&[]);
    assert!(digest.played().is_none() && digest.captured.is_empty() && !digest.sweeps());
    assert!(!digest.is_refill && !digest.starts_a_round() && digest.round_score.is_none());

    let digest = EventDigest::new(&[GameEvent::Played { seat: 2, card: THREE }]);
    assert_eq!(digest.played(), Some((2, THREE)));
    assert!(digest.captured.is_empty() && !digest.sweeps() && !digest.touches_leftovers);

    let digest = EventDigest::new(&[
        GameEvent::Played { seat: 0, card: SEVEN },
        GameEvent::Captured { seat: 0, cards: vec![THREE, FOUR] },
    ]);
    assert_eq!(digest.captured, vec![THREE, FOUR]);

    let digest = EventDigest::new(&[
        GameEvent::Played { seat: 3, card: SEVEN },
        GameEvent::Captured { seat: 3, cards: vec![THREE] },
        GameEvent::Scopa { seat: 3 },
    ]);
    assert!(digest.sweeps() && digest.swept_seat == Some(3));

    let digest = EventDigest::new(&[
        GameEvent::Played { seat: 1, card: THREE },
        GameEvent::Captured { seat: 1, cards: vec![] },
        GameEvent::Dealt,
    ]);
    assert!(digest.is_refill && !digest.starts_a_round());
    let digest = EventDigest::new(&[GameEvent::Dealt]);
    assert!(!digest.is_refill && digest.starts_a_round() && digest.played().is_none());

    let digest = EventDigest::new(&[
        GameEvent::LeftoverSwept { side: 1, cards: vec![THREE, FOUR] },
        GameEvent::RoundEnded(score(vec![3, 4], vec![0, 1])),
    ]);
    assert_eq!(digest.leftovers.as_ref().map(|(side, cards)| (*side, cards.len())), Some((1, 2)));
    assert!(digest.touches_leftovers);
    assert_eq!(digest.round_score.unwrap().points, vec![3, 4]);

    let swept = EventDigest::new(&[GameEvent::LeftoverSwept { side: 0, cards: vec![THREE] }, GameEvent::Dealt]);
    assert!(swept.touches_leftovers && swept.leftovers.is_none());
    let refill = EventDigest::new(&[
        GameEvent::LeftoverSwept { side: 1, cards: vec![FOUR] },
        GameEvent::Played { seat: 0, card: THREE },
        GameEvent::Dealt,
    ]);
    assert!(refill.is_refill && refill.leftovers.as_ref().unwrap().0 == 1);

    let digest = EventDigest::new(&[
        GameEvent::RoundEnded(score(vec![11, 6], vec![2, 0])),
        GameEvent::GameEnded { winner_side: 0 },
    ]);
    assert_eq!(digest.winner_side, Some(0));
    assert_eq!(digest.round_score.unwrap().scope, vec![2, 0]);

    let digest = EventDigest::new(&[
        GameEvent::Played { seat: 0, card: THREE },
        GameEvent::Captured { seat: 0, cards: vec![FOUR] },
        GameEvent::Played { seat: 1, card: SEVEN },
        GameEvent::Captured { seat: 1, cards: vec![THREE] },
    ]);
    assert_eq!(digest.played(), Some((1, SEVEN)));
    assert_eq!(digest.captured, vec![THREE]);
}

#[test]
fn every_batch_a_game_produces_can_be_read() {
    let mut session = GameSession::new(two(), 0, SeededGenerator::new(7));
    let (mut played, mut rounds) = (0, 0);
    session.start_round();
    while session.state().phase == Phase::Playing {
        let chosen = automatic_move(session.state()).unwrap();
        let digest = EventDigest::new(&session.play(chosen).unwrap());
        if digest.played().is_some() {
            played += 1;
        } else {
            assert!(digest.captured.is_empty());
        }
        if digest.round_score.is_some() {
            rounds += 1;
        }
    }
    assert!(played > 0 && rounds > 0);
}

#[test]
fn local_seats_make_a_table() {
    let (players, bots) = LocalSeat::table(&[
        LocalSeat::Person { name: "Ada".into() },
        LocalSeat::Bot { name: "Hugo".into() },
        LocalSeat::Bot { name: "Lucas".into() },
    ]);
    assert_eq!(
        players.iter().map(|player| player.id.0.as_str()).collect::<Vec<_>>(),
        vec!["seat-0", "seat-1", "seat-2"]
    );
    assert_eq!(players[1].name, "Hugo");
    assert!(!players[0].is_bot && players[2].is_bot);
    assert_eq!(bots, vec![1, 2]);
}
