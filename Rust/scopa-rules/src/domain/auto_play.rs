//! The move the table makes when someone runs out of time: the best capture available,
//! otherwise the least useful card laid down.

use crate::domain::card::{Card, Suit};
use crate::domain::game_state::{GameState, Phase};
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::rules;
use crate::swift;

pub fn automatic_move(state: &GameState) -> Option<Move> {
    let round = match (&state.phase, &state.round) {
        (Phase::Playing, Some(round)) => round,
        _ => return None,
    };
    let seat = round.turn_seat;
    let hand = &round.hands[seat];
    if hand.is_empty() {
        return None;
    }
    let house = state.configuration.house;
    let captures = hand.iter().flat_map(|card| {
        rules::capture_options(*card, &round.table, house).into_iter().map(move |option| {
            let sweeps = house.sweep_scores(*card) && option.len() == round.table.len() && !round.is_on_last_card();
            let value = capture_value(*card, &option, sweeps);
            (Move::take(seat, *card, option), value)
        })
    });
    if let Some((best, _)) = swift::max_by(captures, |a, b| a.1 < b.1) {
        return Some(best);
    }
    swift::min_by(hand.iter(), |a, b| lay_value(**a) < lay_value(**b)).map(|card| Move::lay(seat, *card))
}

/// The same choice from a single seat's view, for a device that does not hold the game state.
pub fn automatic_move_for_view(view: &PlayerView) -> Option<Move> {
    if !view.is_my_turn() || view.hand.is_empty() {
        return None;
    }
    let captures = view.hand.iter().flat_map(|card| {
        view.capture_options(*card).into_iter().map(move |option| {
            let value = capture_value(*card, &option, view.is_scopa(*card, &option));
            (Move::take(view.seat, *card, option), value)
        })
    });
    if let Some((best, _)) = swift::max_by(captures, |a, b| a.1 < b.1) {
        return Some(best);
    }
    swift::min_by(view.hand.iter(), |a, b| lay_value(**a) < lay_value(**b)).map(|card| Move::lay(view.seat, *card))
}

/// Ranked highest first: a sweep, then the settebello, then coins, then card count.
fn capture_value(card: Card, option: &[Card], sweeps: bool) -> [i32; 4] {
    let taken = option.iter().chain(std::iter::once(&card));
    [
        i32::from(sweeps),
        i32::from(taken.clone().any(|card| *card == Card::SETTEBELLO)),
        taken.clone().filter(|card| card.suit == Suit::Coins).count() as i32,
        option.len() as i32 + 1,
    ]
}

/// Ranked lowest first, so the settebello and coins stay in hand and small cards go down.
fn lay_value(card: Card) -> [i32; 3] {
    [i32::from(card == Card::SETTEBELLO), i32::from(card.suit == Suit::Coins), card.rank.value()]
}
