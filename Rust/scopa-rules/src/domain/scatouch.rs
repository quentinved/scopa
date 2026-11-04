//! Liberties a table on one phone may take with its own deal, for the quick game's god mode.
//! Local only: none of this is ever sent to another device.

use std::fmt;

use crate::domain::card::Card;
use crate::domain::game_record::GameRecord;
use crate::domain::game_state::{GameState, Phase};
use crate::domain::rules;

/// Why a card in hand could not be traded for one in the stock.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SwapError {
    NotPlaying,
    CardNotInHand,
    CardNotInStock,
}

impl SwapError {
    /// The case's name, as Swift prints it.
    pub fn raw_value(self) -> &'static str {
        match self {
            SwapError::NotPlaying => "notPlaying",
            SwapError::CardNotInHand => "cardNotInHand",
            SwapError::CardNotInStock => "cardNotInStock",
        }
    }
}

impl fmt::Display for SwapError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.raw_value())
    }
}

impl std::error::Error for SwapError {}

impl GameState {
    /// The stock as it will be dealt, hand by hand: `[deal][seat]`, the next deal first.
    pub fn upcoming_deals(&self) -> Vec<Vec<Vec<Card>>> {
        let Some(round) = &self.round else { return Vec::new() };
        let mut round = round.clone();
        let per_deal = self.configuration.seat_count() * self.configuration.hand_size();
        let mut deals = Vec::new();
        while per_deal > 0 && round.stock.len() >= per_deal {
            rules::deal_hands(&mut round, &self.configuration);
            deals.push(round.hands.clone());
        }
        deals
    }

    /// `held` out of `seat`'s hand and `wanted` out of the stock, each into the other's place.
    /// Still forty cards, and nothing else at the table moves.
    pub fn swapping(&self, held: Card, seat: usize, wanted: Card) -> Result<GameState, SwapError> {
        let round = match (&self.phase, &self.round) {
            (Phase::Playing, Some(round)) => round,
            _ => return Err(SwapError::NotPlaying),
        };
        let slot = round.hands.get(seat).and_then(|hand| hand.iter().position(|card| *card == held));
        let Some(slot) = slot else { return Err(SwapError::CardNotInHand) };
        let Some(spot) = round.stock.iter().position(|card| *card == wanted) else {
            return Err(SwapError::CardNotInStock);
        };
        let mut next = self.clone();
        let round = next.round.as_mut().expect("checked above");
        round.hands[seat][slot] = wanted;
        round.stock[spot] = held;
        Ok(next)
    }
}

impl GameRecord {
    /// The same two cards traded in the current round's deck, so the record still replays to
    /// the table a swap left behind.
    pub fn swap_in_last_deck(&mut self, one: Card, other: Card) {
        let Some(last) = self.rounds.last_mut() else { return };
        let first = last.deck.iter().position(|card| *card == one);
        let second = last.deck.iter().position(|card| *card == other);
        if let (Some(first), Some(second)) = (first, second) {
            last.deck.swap(first, second);
        }
    }
}
