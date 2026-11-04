use std::sync::Arc;

use serde::{Deserialize, Serialize};

use crate::domain::card::Card;
use crate::domain::player::GameConfiguration;
use crate::domain::scoring::RoundScore;
use crate::wire::Empty;

/// One deal of the deck, from the first hand to the last card played.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Round {
    pub stock: Vec<Card>,
    pub table: Vec<Card>,
    /// Indexed by seat.
    pub hands: Vec<Vec<Card>>,
    /// Indexed by side.
    pub captures: Vec<Vec<Card>>,
    /// Scope scored so far, indexed by side.
    pub scope: Vec<i32>,
    pub turn_seat: usize,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub last_capture_side: Option<usize>,
}

impl Round {
    pub fn hands_are_empty(&self) -> bool {
        self.hands.iter().all(Vec::is_empty)
    }

    /// True when the card about to be played is the very last of the round.
    pub fn is_on_last_card(&self) -> bool {
        self.stock.is_empty() && self.hands.iter().map(Vec::len).sum::<usize>() == 1
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(from = "PhaseWire", into = "PhaseWire")]
pub enum Phase {
    AwaitingDeal,
    Playing,
    RoundOver(RoundScore),
    Finished { winner_side: usize },
}

#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
enum PhaseWire {
    AwaitingDeal(Empty),
    Playing(Empty),
    RoundOver {
        #[serde(rename = "_0")]
        score: RoundScore,
    },
    #[serde(rename_all = "camelCase")]
    Finished {
        winner_side: usize,
    },
}

impl From<PhaseWire> for Phase {
    fn from(wire: PhaseWire) -> Self {
        match wire {
            PhaseWire::AwaitingDeal(_) => Phase::AwaitingDeal,
            PhaseWire::Playing(_) => Phase::Playing,
            PhaseWire::RoundOver { score } => Phase::RoundOver(score),
            PhaseWire::Finished { winner_side } => Phase::Finished { winner_side },
        }
    }
}

impl From<Phase> for PhaseWire {
    fn from(phase: Phase) -> Self {
        match phase {
            Phase::AwaitingDeal => PhaseWire::AwaitingDeal(Empty {}),
            Phase::Playing => PhaseWire::Playing(Empty {}),
            Phase::RoundOver(score) => PhaseWire::RoundOver { score },
            Phase::Finished { winner_side } => PhaseWire::Finished { winner_side },
        }
    }
}

/// The whole game as it stands. The configuration is shared, so the search can copy a
/// state thousands of times a move without copying the players' names.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GameState {
    pub configuration: Arc<GameConfiguration>,
    /// Cumulative points, indexed by side.
    pub scores: Vec<i32>,
    /// Which deal of the deck this is, counting from one. Informational only.
    pub round_number: usize,
    pub dealer_seat: usize,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub round: Option<Round>,
    pub phase: Phase,
}

impl GameState {
    pub fn new(configuration: impl Into<Arc<GameConfiguration>>, dealer_seat: usize) -> GameState {
        let configuration = configuration.into();
        // A head start the sides do not add up to, off the wire, is a level start instead.
        let start = &configuration.head_start;
        let scores =
            if start.len() == configuration.side_count() { start.clone() } else { vec![0; configuration.side_count()] };
        GameState { configuration, scores, round_number: 0, dealer_seat, round: None, phase: Phase::AwaitingDeal }
    }

    pub fn is_finished(&self) -> bool {
        matches!(self.phase, Phase::Finished { .. })
    }

    /// The side that won, once the game is over.
    pub fn winner_side(&self) -> Option<usize> {
        match self.phase {
            Phase::Finished { winner_side } => Some(winner_side),
            _ => None,
        }
    }
}
