use std::sync::Arc;

use crate::domain::card::Card;
use crate::domain::game_record::{GameRecord, RecordedRound};
use crate::domain::game_state::{GameState, Phase};
use crate::domain::moves::{GameEvent, Move, MoveError};
use crate::domain::player::{GameConfiguration, PlayerId};
use crate::domain::player_view::PlayerView;
use crate::domain::rules;
use crate::domain::scatouch::SwapError;
use crate::random::{RandomNumberGenerator, SeededGenerator};

/// The single source of truth for a game: the state, the record written as it is played,
/// and the generator that shuffles. Swift's is an actor; this is a plain value, and whoever
/// holds it decides how it is shared.
#[derive(Clone, Debug)]
pub struct GameSession<R: RandomNumberGenerator = SeededGenerator> {
    state: GameState,
    record: GameRecord,
    rng: R,
}

impl<R: RandomNumberGenerator> GameSession<R> {
    pub fn new(configuration: impl Into<Arc<GameConfiguration>>, dealer_seat: usize, rng: R) -> Self {
        let configuration = configuration.into();
        let state = GameState::new(configuration.clone(), dealer_seat);
        let record = GameRecord::new(configuration, state.dealer_seat);
        GameSession { state, record, rng }
    }

    /// Picks a game up where it was left: the state as it stood and the record so far.
    pub fn restore(state: GameState, record: GameRecord, rng: R) -> Self {
        GameSession { state, record, rng }
    }

    pub fn state(&self) -> &GameState {
        &self.state
    }

    /// The game so far, written down as it is played. Complete once the game has ended.
    pub fn record(&self) -> &GameRecord {
        &self.record
    }

    /// Deals the next round. Nothing while a round is in progress or after the game ended.
    pub fn start_round(&mut self) -> Vec<GameEvent> {
        match self.state.phase {
            Phase::AwaitingDeal | Phase::RoundOver(_) => {
                let deck = rules::shuffled_deck(Some(&self.state.configuration), &mut self.rng);
                self.deal(deck)
            }
            Phase::Playing | Phase::Finished { .. } => Vec::new(),
        }
    }

    /// Deals the next round from a deck already in order, for a practice table laid out to
    /// teach. See `deck::stacked`. Nothing whenever `start_round` would do nothing.
    pub fn start_round_with(&mut self, deck: Vec<Card>) -> Vec<GameEvent> {
        match self.state.phase {
            Phase::AwaitingDeal | Phase::RoundOver(_) => self.deal(deck),
            Phase::Playing | Phase::Finished { .. } => Vec::new(),
        }
    }

    fn deal(&mut self, deck: Vec<Card>) -> Vec<GameEvent> {
        let (next, events) = rules::deal(&deck, &self.state);
        self.state = next;
        self.record.rounds.push(RecordedRound::new(deck));
        events
    }

    /// Validates and applies a move, then deals or ends the round when needed.
    pub fn play(&mut self, mv: Move) -> Result<Vec<GameEvent>, MoveError> {
        let (next, events) = rules::apply(&mv, &self.state)?;
        self.state = next;
        // Only a move the rules took is written down, so the record replays clean.
        if let Some(round) = self.record.rounds.last_mut() {
            round.moves.push(mv);
        }
        Ok(events)
    }

    /// Trades a card in hand for one in the stock. See `GameState::swapping`. Local only.
    pub fn swap(&mut self, held: Card, seat: usize, wanted: Card) -> Result<(), SwapError> {
        self.state = self.state.swapping(held, seat, wanted)?;
        self.record.swap_in_last_deck(held, wanted);
        Ok(())
    }

    pub fn play_card(
        &mut self,
        card: Card,
        captures: Vec<Card>,
        player: &PlayerId,
    ) -> Result<Vec<GameEvent>, MoveError> {
        let seat = self.state.configuration.seat_of(player).ok_or(MoveError::NotPlaying)?;
        self.play(Move::take(seat, card, captures))
    }

    pub fn view_for(&self, player: &PlayerId) -> Option<PlayerView> {
        self.state.configuration.seat_of(player).map(|seat| self.state.view(seat))
    }
}
