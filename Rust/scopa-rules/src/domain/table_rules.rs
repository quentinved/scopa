//! The small choices a host makes about a table: the tie rule, the primiera rule, the clock
//! and how well the bots play. One Swift file each; together here.

use serde::{Deserialize, Serialize};

/// What a category the sides end level on is worth: nothing (the rulebook) or a point each.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum TieRule {
    #[default]
    Classic,
    Shared,
}

impl TieRule {
    pub const ALL: [TieRule; 2] = [TieRule::Classic, TieRule::Shared];

    pub fn title(self) -> &'static str {
        match self {
            TieRule::Classic => "Regular",
            TieRule::Shared => "Tim",
        }
    }

    pub fn detail(self) -> &'static str {
        match self {
            TieRule::Classic => "A category you end level on is nobody's point",
            TieRule::Shared => "A category you end level on is a point each",
        }
    }
}

/// How the primiera point is settled: the classic sum of each side's best card per suit,
/// or a plain count of sevens as many home tables play it.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum PrimieraRule {
    Classic,
    #[default]
    MostSevens,
}

impl PrimieraRule {
    pub const ALL: [PrimieraRule; 2] = [PrimieraRule::Classic, PrimieraRule::MostSevens];

    pub fn title(self) -> &'static str {
        match self {
            PrimieraRule::Classic => "Classic",
            PrimieraRule::MostSevens => "Most sevens",
        }
    }

    pub fn detail(self) -> &'static str {
        match self {
            PrimieraRule::Classic => "Your best card in each suit, added up: 7 is best, then 6, then the ace",
            PrimieraRule::MostSevens => "Whoever took more sevens. Level is nobody's point",
        }
    }
}

/// How long a player gets before the table plays for them. Chosen by the host.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum TurnClock {
    #[default]
    Off,
    Relaxed,
    Brisk,
}

impl TurnClock {
    pub const ALL: [TurnClock; 3] = [TurnClock::Off, TurnClock::Relaxed, TurnClock::Brisk];

    pub fn seconds(self) -> Option<u32> {
        match self {
            TurnClock::Off => None,
            TurnClock::Relaxed => Some(30),
            TurnClock::Brisk => Some(15),
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            TurnClock::Off => "No clock",
            TurnClock::Relaxed => "30 seconds",
            TurnClock::Brisk => "15 seconds",
        }
    }

    pub fn detail(self) -> &'static str {
        match self {
            TurnClock::Off => "Take as long as you like",
            TurnClock::Relaxed => "Enough time to count, but the game keeps moving",
            TurnClock::Brisk => "Think fast",
        }
    }
}

/// How well the machine plays. Every level sees only what a player in that seat sees.
/// What changes is how much it thinks and how often it follows its own advice.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum BotLevel {
    /// Takes the obvious capture and sometimes a worse move on purpose.
    Easy,
    /// Weighs the table one move ahead.
    #[default]
    Normal,
    /// Plays the rest of the round out over the possible hidden hands.
    Hard,
}

impl BotLevel {
    pub const ALL: [BotLevel; 3] = [BotLevel::Easy, BotLevel::Normal, BotLevel::Hard];

    pub fn title(self) -> &'static str {
        match self {
            BotLevel::Easy => "Easy",
            BotLevel::Normal => "Normal",
            BotLevel::Hard => "Hard",
        }
    }

    pub fn detail(self) -> &'static str {
        match self {
            BotLevel::Easy => "Takes what it sees and misses the rest",
            BotLevel::Normal => "Weighs the table and what a move leaves behind",
            BotLevel::Hard => "Counts the deck and plays the round out before it moves",
        }
    }
}
