use std::fmt;

use serde::{Deserialize, Serialize};

use crate::domain::card::Card;
use crate::domain::cirulla::Declaration;
use crate::domain::scoring::RoundScore;
use crate::wire::Empty;

/// A card played from `seat`. `captures` lists the table cards taken; empty means the card is laid on the table.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Move {
    pub seat: usize,
    pub card: Card,
    pub captures: Vec<Card>,
}

impl Move {
    pub fn lay(seat: usize, card: Card) -> Move {
        Move { seat, card, captures: Vec::new() }
    }

    pub fn take(seat: usize, card: Card, captures: Vec<Card>) -> Move {
        Move { seat, card, captures }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(from = "MoveErrorWire", into = "MoveErrorWire")]
pub enum MoveError {
    NotPlaying,
    NotYourTurn { expected_seat: usize },
    CardNotInHand,
    CaptureNotOnTable,
    CaptureIsMandatory,
    InvalidCapture,
}

impl fmt::Display for MoveError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            MoveError::NotPlaying => f.write_str("no round is being played"),
            MoveError::NotYourTurn { expected_seat } => write!(f, "it is seat {expected_seat}'s turn"),
            MoveError::CardNotInHand => f.write_str("that card is not in the hand"),
            MoveError::CaptureNotOnTable => f.write_str("a card taken is not on the table"),
            MoveError::CaptureIsMandatory => f.write_str("the card can take, so it must"),
            MoveError::InvalidCapture => f.write_str("the card cannot take those cards"),
        }
    }
}

impl std::error::Error for MoveError {}

#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
enum MoveErrorWire {
    NotPlaying(Empty),
    #[serde(rename_all = "camelCase")]
    NotYourTurn {
        expected_seat: usize,
    },
    CardNotInHand(Empty),
    CaptureNotOnTable(Empty),
    CaptureIsMandatory(Empty),
    InvalidCapture(Empty),
}

impl From<MoveErrorWire> for MoveError {
    fn from(wire: MoveErrorWire) -> Self {
        match wire {
            MoveErrorWire::NotPlaying(_) => MoveError::NotPlaying,
            MoveErrorWire::NotYourTurn { expected_seat } => MoveError::NotYourTurn { expected_seat },
            MoveErrorWire::CardNotInHand(_) => MoveError::CardNotInHand,
            MoveErrorWire::CaptureNotOnTable(_) => MoveError::CaptureNotOnTable,
            MoveErrorWire::CaptureIsMandatory(_) => MoveError::CaptureIsMandatory,
            MoveErrorWire::InvalidCapture(_) => MoveError::InvalidCapture,
        }
    }
}

impl From<MoveError> for MoveErrorWire {
    fn from(error: MoveError) -> Self {
        match error {
            MoveError::NotPlaying => MoveErrorWire::NotPlaying(Empty {}),
            MoveError::NotYourTurn { expected_seat } => MoveErrorWire::NotYourTurn { expected_seat },
            MoveError::CardNotInHand => MoveErrorWire::CardNotInHand(Empty {}),
            MoveError::CaptureNotOnTable => MoveErrorWire::CaptureNotOnTable(Empty {}),
            MoveError::CaptureIsMandatory => MoveErrorWire::CaptureIsMandatory(Empty {}),
            MoveError::InvalidCapture => MoveErrorWire::InvalidCapture(Empty {}),
        }
    }
}

/// What happened as a result of applying a move or advancing the game. `Declared` is
/// Cirulla's: a seat's hand, or the dealer's table, declared for the scope it is worth, only
/// ever sent at a Cirulla table, which no build that cannot read it sits at.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(from = "GameEventWire", into = "GameEventWire")]
pub enum GameEvent {
    Dealt,
    Played { seat: usize, card: Card },
    Captured { seat: usize, cards: Vec<Card> },
    Scopa { seat: usize },
    Declared { seat: usize, call: Declaration, cards: Vec<Card> },
    LeftoverSwept { side: usize, cards: Vec<Card> },
    RoundEnded(RoundScore),
    GameEnded { winner_side: usize },
}

#[derive(Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
enum GameEventWire {
    Dealt(Empty),
    Played {
        seat: usize,
        card: Card,
    },
    Captured {
        seat: usize,
        cards: Vec<Card>,
    },
    Scopa {
        seat: usize,
    },
    Declared {
        seat: usize,
        call: Declaration,
        cards: Vec<Card>,
    },
    LeftoverSwept {
        side: usize,
        cards: Vec<Card>,
    },
    RoundEnded {
        #[serde(rename = "_0")]
        score: RoundScore,
    },
    #[serde(rename_all = "camelCase")]
    GameEnded {
        winner_side: usize,
    },
}

impl From<GameEventWire> for GameEvent {
    fn from(wire: GameEventWire) -> Self {
        match wire {
            GameEventWire::Dealt(_) => GameEvent::Dealt,
            GameEventWire::Played { seat, card } => GameEvent::Played { seat, card },
            GameEventWire::Captured { seat, cards } => GameEvent::Captured { seat, cards },
            GameEventWire::Scopa { seat } => GameEvent::Scopa { seat },
            GameEventWire::Declared { seat, call, cards } => GameEvent::Declared { seat, call, cards },
            GameEventWire::LeftoverSwept { side, cards } => GameEvent::LeftoverSwept { side, cards },
            GameEventWire::RoundEnded { score } => GameEvent::RoundEnded(score),
            GameEventWire::GameEnded { winner_side } => GameEvent::GameEnded { winner_side },
        }
    }
}

impl From<GameEvent> for GameEventWire {
    fn from(event: GameEvent) -> Self {
        match event {
            GameEvent::Dealt => GameEventWire::Dealt(Empty {}),
            GameEvent::Played { seat, card } => GameEventWire::Played { seat, card },
            GameEvent::Captured { seat, cards } => GameEventWire::Captured { seat, cards },
            GameEvent::Scopa { seat } => GameEventWire::Scopa { seat },
            GameEvent::Declared { seat, call, cards } => GameEventWire::Declared { seat, call, cards },
            GameEvent::LeftoverSwept { side, cards } => GameEventWire::LeftoverSwept { side, cards },
            GameEvent::RoundEnded(score) => GameEventWire::RoundEnded { score },
            GameEvent::GameEnded { winner_side } => GameEventWire::GameEnded { winner_side },
        }
    }
}
