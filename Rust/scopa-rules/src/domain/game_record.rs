use std::sync::Arc;

use serde::{Deserialize, Serialize};

use crate::domain::card::Card;
use crate::domain::game_state::GameState;
use crate::domain::moves::Move;
use crate::domain::player::GameConfiguration;
use crate::domain::rules;

/// One round as played: the deck exactly as `Rules::deal` was given it, and every move.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct RecordedRound {
    pub deck: Vec<Card>,
    pub moves: Vec<Move>,
}

impl RecordedRound {
    pub fn new(deck: Vec<Card>) -> RecordedRound {
        RecordedRound { deck, moves: Vec::new() }
    }
}

/// A whole game as played: each round's shuffled deck and every move in order. The rules
/// are pure, so this replays exactly.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GameRecord {
    pub configuration: Arc<GameConfiguration>,
    /// Who dealt the first round.
    pub dealer_seat: usize,
    pub rounds: Vec<RecordedRound>,
}

/// A record played back: every move with the state it was made in, then the final state.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Replay {
    pub steps: Vec<(GameState, Move)>,
    pub final_state: GameState,
}

impl GameRecord {
    pub fn new(configuration: impl Into<Arc<GameConfiguration>>, dealer_seat: usize) -> GameRecord {
        GameRecord { configuration: configuration.into(), dealer_seat, rounds: Vec::new() }
    }

    /// Whether at least one card was played.
    pub fn has_moves(&self) -> bool {
        self.rounds.iter().any(|round| !round.moves.is_empty())
    }

    /// A stable hash of the decks, used to seed anything that must make the same random
    /// choice about this game every time: FNV-1a over each card's rank × 8 + suit.
    pub fn signature(&self) -> u64 {
        let mut value: u64 = 0xcbf2_9ce4_8422_2325;
        for round in &self.rounds {
            for card in &round.deck {
                let index = (card.rank.value() as u64).wrapping_mul(8).wrapping_add(card.suit.index() as u64);
                value = (value ^ index).wrapping_mul(0x0000_0100_0000_01b3);
            }
        }
        value
    }

    /// Every move with the state it was made in, then the final state. Stops at the first
    /// move the rules refuse, which a record written by the rules never contains.
    pub fn replay(&self) -> Replay {
        let mut state = GameState::new(self.configuration.clone(), self.dealer_seat);
        let mut steps = Vec::new();
        for round in &self.rounds {
            state = rules::deal(&round.deck, &state).0;
            for mv in &round.moves {
                let Ok((next, _)) = rules::apply(mv, &state) else {
                    return Replay { steps, final_state: state };
                };
                steps.push((state, mv.clone()));
                state = next;
            }
        }
        Replay { steps, final_state: state }
    }
}
