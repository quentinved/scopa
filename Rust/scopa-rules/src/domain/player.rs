use std::fmt;

use serde::{Deserialize, Serialize};

use crate::domain::house_rule::{HouseRule, HouseRules};
use crate::domain::table_rules::{PrimieraRule, TieRule, TurnClock};

/// On the wire a plain string, as Swift's `RawRepresentable` writes it.
#[derive(Clone, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(transparent)]
pub struct PlayerId(pub String);

impl PlayerId {
    pub fn new(raw: impl Into<String>) -> PlayerId {
        PlayerId(raw.into())
    }
}

/// Written by hand in Swift so a player sent by an older build, with no `isBot`, still
/// decodes: `isBot` is left out when false and read as false when missing.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Player {
    pub id: PlayerId,
    pub name: String,
    /// Played by the machine rather than a person.
    #[serde(default, deserialize_with = "crate::wire::null_default", skip_serializing_if = "std::ops::Not::not")]
    pub is_bot: bool,
    /// The mark on their seat, seen by everyone. The app names it, the core only carries it. None is the first letter of the name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub mark: Option<String>,
    /// The id of the friend who invited them to a duo. The host seats partners opposite each other.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub partner: Option<String>,
    /// The week whose challenge they finished, while they are still entitled to wear it. Carried like `mark`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub honour: Option<String>,
    /// What is drawn around their seat mark. Carried like `mark`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub cornice: Option<String>,
    /// The animal sitting by their hand. Carried like `mark`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub companion: Option<String>,
    /// The colour their seat mark is struck in. Carried like `mark`; None is the colour of
    /// whichever chair the table sat them in.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub livery: Option<String>,
    /// What the table does when they sweep it. Carried like `mark`; None is the plain band.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub flourish: Option<String>,
    /// The house rules their build can play, said by every build from Cirulla on so a host
    /// never seats them at a table they would misread. None is an older build, which plays
    /// `HouseRule::ORIGINAL`, or a seat this phone made up and plays itself.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub plays: Option<HouseRules>,
}

impl Player {
    pub fn new(id: impl Into<String>, name: impl Into<String>) -> Player {
        Player {
            id: PlayerId::new(id),
            name: name.into(),
            is_bot: false,
            mark: None,
            partner: None,
            honour: None,
            cornice: None,
            companion: None,
            livery: None,
            flourish: None,
            plays: None,
        }
    }

    pub fn bot(id: impl Into<String>, name: impl Into<String>) -> Player {
        Player { is_bot: true, ..Player::new(id, name) }
    }

    /// Whether their build can sit at a table playing `house`. A bot is played by the host.
    pub fn can_play(&self, house: HouseRules) -> bool {
        self.is_bot || house.is_subset(self.plays.unwrap_or(HouseRule::ORIGINAL))
    }
}

/// Everything about a table but its players, each with the default Swift gives it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct TableOptions {
    pub teams: bool,
    pub target_score: i32,
    pub turn_clock: TurnClock,
    pub primiera: PrimieraRule,
    pub ties: TieRule,
    pub house: HouseRules,
    pub head_start: Vec<i32>,
    pub open_hands: bool,
}

impl Default for TableOptions {
    fn default() -> Self {
        TableOptions {
            teams: false,
            target_score: 11,
            turn_clock: TurnClock::default(),
            primiera: PrimieraRule::default(),
            ties: TieRule::default(),
            house: HouseRules::NONE,
            head_start: Vec::new(),
            open_hands: false,
        }
    }
}

/// Fixed setup for one game. Seats are the order of `players`; play proceeds seat by seat.
///
/// `new` checks it the way Swift's initialiser does. Decoding does not, as in Swift.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GameConfiguration {
    pub players: Vec<Player>,
    /// With four players, partners sit opposite each other and score as one side.
    pub teams: bool,
    pub target_score: i32,
    #[serde(default, deserialize_with = "crate::wire::null_default")]
    pub turn_clock: TurnClock,
    #[serde(default, deserialize_with = "crate::wire::null_default")]
    pub primiera: PrimieraRule,
    #[serde(default, deserialize_with = "crate::wire::null_default")]
    pub ties: TieRule,
    /// Regional rules on top of the classic game. Empty is the rulebook, and left off the wire.
    #[serde(default, deserialize_with = "crate::wire::null_default", skip_serializing_if = "HouseRules::is_empty")]
    pub house: HouseRules,
    /// The points each side starts the game on, indexed by side, for a comeback to play.
    /// Empty is a level start, which is every table but the campaign's rimonta.
    #[serde(default, deserialize_with = "crate::wire::null_default", skip_serializing_if = "Vec::is_empty")]
    pub head_start: Vec<i32>,
    /// Every hand dealt face up, so each seat's view holds the others' cards too.
    #[serde(default, deserialize_with = "crate::wire::null_default", skip_serializing_if = "std::ops::Not::not")]
    pub open_hands: bool,
}

impl GameConfiguration {
    pub const PLAYER_RANGE: std::ops::RangeInclusive<usize> = 2..=4;
    /// What the host may set the winning score to. Eleven is the classic game.
    pub const TARGET_RANGE: std::ops::RangeInclusive<i32> = 5..=51;

    pub fn new(players: Vec<Player>, options: TableOptions) -> Result<GameConfiguration, ConfigurationError> {
        let TableOptions { teams, target_score, turn_clock, primiera, ties, house, head_start, open_hands } = options;
        if !Self::PLAYER_RANGE.contains(&players.len()) {
            return Err(ConfigurationError::PlayerCount(players.len()));
        }
        if teams && players.len() != 4 {
            return Err(ConfigurationError::TeamsRequireFourPlayers);
        }
        if house.contains(HouseRule::Scopone) && !teams {
            return Err(ConfigurationError::ScoponeRequiresTeams);
        }
        if target_score <= 0 {
            return Err(ConfigurationError::InvalidTargetScore);
        }
        // One number per side, and nobody already home before a card is dealt.
        let sides = if teams { 2 } else { players.len() };
        if !head_start.is_empty()
            && (head_start.len() != sides || !head_start.iter().all(|points| (0..target_score).contains(points)))
        {
            return Err(ConfigurationError::InvalidHeadStart);
        }
        Ok(GameConfiguration {
            players,
            teams,
            target_score,
            turn_clock,
            primiera,
            ties,
            house,
            head_start,
            open_hands,
        })
    }

    /// The classic table for these players.
    pub fn with_players(players: Vec<Player>) -> Result<GameConfiguration, ConfigurationError> {
        Self::new(players, TableOptions::default())
    }

    /// Cards dealt to each seat at a time: the whole deck at once in scopone.
    pub fn hand_size(&self) -> usize {
        if self.house.contains(HouseRule::Scopone) { 10 } else { 3 }
    }

    /// Cards laid face up at the start of a round.
    pub fn table_size(&self) -> usize {
        if self.house.contains(HouseRule::Scopone) { 0 } else { 4 }
    }

    pub fn seat_count(&self) -> usize {
        self.players.len()
    }

    pub fn side_count(&self) -> usize {
        if self.teams { 2 } else { self.players.len() }
    }

    /// The scoring side a seat belongs to.
    pub fn side_of_seat(&self, seat: usize) -> usize {
        if self.teams { seat % 2 } else { seat }
    }

    /// The first seat on a side other than `seat`'s: who a game is reported won by when that
    /// seat walks out of it. Never the seat's own partner.
    pub fn seat_across(&self, seat: usize) -> Option<usize> {
        (0..self.players.len()).find(|other| self.side_of_seat(*other) != self.side_of_seat(seat))
    }

    pub fn seat_of(&self, player: &PlayerId) -> Option<usize> {
        self.players.iter().position(|seated| &seated.id == player)
    }

    pub fn next_seat(&self, seat: usize) -> usize {
        (seat + 1) % self.seat_count()
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum ConfigurationError {
    PlayerCount(usize),
    TeamsRequireFourPlayers,
    ScoponeRequiresTeams,
    InvalidTargetScore,
    InvalidHeadStart,
}

impl fmt::Display for ConfigurationError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            ConfigurationError::PlayerCount(count) => write!(f, "a table seats 2 to 4, not {count}"),
            ConfigurationError::TeamsRequireFourPlayers => f.write_str("teams need four players"),
            ConfigurationError::ScoponeRequiresTeams => f.write_str("scopone is played in teams"),
            ConfigurationError::InvalidTargetScore => f.write_str("the target score must be above nought"),
            ConfigurationError::InvalidHeadStart => {
                f.write_str("a head start needs one score per side, under the target")
            }
        }
    }
}

impl std::error::Error for ConfigurationError {}
