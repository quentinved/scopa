use serde::{Deserialize, Serialize};

/// A run of games played one after another, each against somebody new, where a loss sends
/// the run back to the first game. Only how far it has got is kept here: who sits down at
/// each game is the caller's to say.
///
/// Not `Codable` in Swift, where the app stores only `won`; the serde shape here is
/// `{"games":3,"won":1}`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(from = "TorneoWire")]
pub struct Torneo {
    games: usize,
    /// Games won so far in this run, always fewer than `games`.
    won: usize,
}

/// Read back through `Torneo::new`, so a stored count is clamped like any other.
#[derive(Deserialize)]
struct TorneoWire {
    games: i64,
    won: i64,
}

impl From<TorneoWire> for Torneo {
    fn from(wire: TorneoWire) -> Self {
        Torneo::new(wire.games, wire.won)
    }
}

/// What one finished game did to the run.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum TorneoStep {
    /// Won, and the next game is up.
    Next,
    /// The last game won. The run is over, and a new one starts from the first.
    Champion,
    /// Lost, and back to the first.
    Lost,
}

impl Torneo {
    /// A count read back from storage is clamped, so a run never points past its last game.
    pub fn new(games: i64, won: i64) -> Torneo {
        let games = games.max(1);
        let won = won.clamp(0, games - 1);
        Torneo { games: games as usize, won: won as usize }
    }

    pub fn games(&self) -> usize {
        self.games
    }

    pub fn won(&self) -> usize {
        self.won
    }

    /// The game about to be played, counted from nought.
    pub fn game(&self) -> usize {
        self.won
    }

    pub fn is_last_game(&self) -> bool {
        self.won == self.games - 1
    }

    pub fn record(&mut self, won: bool) -> TorneoStep {
        if !won {
            self.won = 0;
            return TorneoStep::Lost;
        }
        if self.is_last_game() {
            self.won = 0;
            return TorneoStep::Champion;
        }
        self.won += 1;
        TorneoStep::Next
    }
}
