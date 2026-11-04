//! Leagues, divisions and the points that move a player between them.
//!
//! A rating is a plain integer: 100 points per division, 3 divisions per league. The
//! player only ever sees "Silver II" and a bar. A league once reached is a floor for the season.
//!
//! Gran Maestro, past Maestro I, has no divisions and no top: its points are shown as they
//! are, and its best players are placed on the season's board rather than in a league.

use std::fmt;

use serde::de::{self, Deserializer, Visitor};
use serde::{Deserialize, Serialize, Serializer};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
#[repr(u8)]
pub enum League {
    Bronze,
    Silver,
    Gold,
    Platinum,
    Diamond,
    Maestro,
    GranMaestro,
}

impl League {
    pub const ALL: [League; 7] = [
        League::Bronze,
        League::Silver,
        League::Gold,
        League::Platinum,
        League::Diamond,
        League::Maestro,
        League::GranMaestro,
    ];

    pub fn from_raw_value(raw: i64) -> Option<League> {
        usize::try_from(raw).ok().and_then(|index| League::ALL.get(index).copied())
    }

    pub fn name(self) -> &'static str {
        match self {
            League::Bronze => "Bronze",
            League::Silver => "Silver",
            League::Gold => "Gold",
            League::Platinum => "Platinum",
            League::Diamond => "Diamond",
            League::Maestro => "Maestro",
            League::GranMaestro => "Gran Maestro",
        }
    }

    /// Losses cost half in the lower leagues.
    pub fn is_forgiving(self) -> bool {
        self <= League::Silver
    }

    /// Every league but the last is climbed in three divisions of a hundred points.
    pub fn has_divisions(self) -> bool {
        self != League::GranMaestro
    }
}

/// On the wire by its Swift `rawValue`, 0 for bronze.
impl Serialize for League {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        serializer.serialize_u8(*self as u8)
    }
}

impl<'de> Deserialize<'de> for League {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        struct LeagueVisitor;
        impl Visitor<'_> for LeagueVisitor {
            type Value = League;
            fn expecting(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
                formatter.write_str("a league from 0 to 6")
            }
            fn visit_i64<E: de::Error>(self, value: i64) -> Result<League, E> {
                League::from_raw_value(value)
                    .ok_or_else(|| E::custom(format!("Cannot initialize League from invalid Int value {value}")))
            }
            fn visit_u64<E: de::Error>(self, value: u64) -> Result<League, E> {
                self.visit_i64(i64::try_from(value).unwrap_or(i64::MAX))
            }
        }
        deserializer.deserialize_i64(LeagueVisitor)
    }
}

/// Where a rating puts you, in the words the player sees.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Standing {
    pub league: League,
    /// 3 is the bottom of the league, 1 the top. Gran Maestro is all one division, 1.
    pub division: i64,
    /// Points into the division, 0 to 99. In Gran Maestro, points past its floor, with no top.
    pub progress: i64,
}

impl Standing {
    /// "Silver II", or "Gran Maestro".
    pub fn title(&self) -> String {
        if !self.league.has_divisions() {
            return self.league.name().to_string();
        }
        let numeral = ["I", "II", "III"].get((self.division - 1).clamp(0, 2) as usize).copied().unwrap_or("I");
        format!("{} {numeral}", self.league.name())
    }

    /// Divisions climbed from Bronze III. Gran Maestro is one step past Maestro I, however
    /// many points it holds.
    pub fn step(&self) -> i64 {
        if !self.league.has_divisions() {
            return GRAND_STEP;
        }
        self.league as i64 * DIVISIONS_PER_LEAGUE + (DIVISIONS_PER_LEAGUE - self.division)
    }

    /// Gran Maestro's points, None in a league with divisions.
    pub fn points(&self) -> Option<i64> {
        if self.league.has_divisions() { None } else { Some(self.progress) }
    }
}

pub const POINTS_PER_DIVISION: i64 = 100;
pub const DIVISIONS_PER_LEAGUE: i64 = 3;
/// Where Gran Maestro starts: the rating past Maestro I's last point.
pub const GRAND_FLOOR: i64 = League::GranMaestro as i64 * DIVISIONS_PER_LEAGUE * POINTS_PER_DIVISION;
/// Gran Maestro's one step, past Maestro I's seventeen.
pub const GRAND_STEP: i64 = GRAND_FLOOR / POINTS_PER_DIVISION;
/// Gran Maestro has no top. This is only a number to clamp at.
pub const TOP: i64 = GRAND_FLOOR + 999_999;

pub fn standing(rating: i64) -> Standing {
    let clamped = rating.clamp(0, TOP);
    if clamped >= GRAND_FLOOR {
        return Standing { league: League::GranMaestro, division: 1, progress: clamped - GRAND_FLOOR };
    }
    let step = clamped / POINTS_PER_DIVISION;
    let league = League::from_raw_value(step / DIVISIONS_PER_LEAGUE).unwrap_or(League::Maestro);
    Standing {
        league,
        division: DIVISIONS_PER_LEAGUE - step % DIVISIONS_PER_LEAGUE,
        progress: clamped % POINTS_PER_DIVISION,
    }
}

// MARK: Gran Maestro's board

/// The Gran Maestri placed this high on the season's board are its Campioni.
pub const CAMPIONI: i64 = 10;
/// And only once they hold this many points, so an empty top tier early in a season does
/// not hand the title to whoever arrived first.
pub const CAMPIONE_POINTS: i64 = 300;

/// Whether a place on Gran Maestro's board, with these points, is a Campione's.
pub fn is_campione(place: Option<i64>, points: i64) -> bool {
    place.is_some_and(|place| place <= CAMPIONI && points >= CAMPIONE_POINTS)
}

/// The rating a league starts at.
pub fn floor(league: League) -> i64 {
    league as i64 * DIVISIONS_PER_LEAGUE * POINTS_PER_DIVISION
}

/// What one result against one opponent is worth, by how many divisions above
/// (positive) or below (negative) you they stand. An even table pays 20, which sets the
/// pace of the whole ladder: a division is five wins, a league fifteen.
pub fn points(won: bool, steps_above: i64, league: League) -> i64 {
    if won {
        return match steps_above {
            1.. => 30,
            0 => 20,
            -1 => 12,
            _ => 5,
        };
    }
    let loss = match steps_above {
        1.. => -5,
        0 => -12,
        _ => -20,
    };
    if league.is_forgiving() { loss / 2 } else { loss }
}

/// The most one table of any size pays, before the run on top of it.
pub const TABLE_CAP: i64 = 40;

/// The change for one player of a finished game. A winner collects from each loser,
/// capped at 40, and the run they are on is paid on top of that cap. A loser pays only
/// against the winner, and their run ends. `streak` is the run standing *before* this game.
pub fn change(rating: i64, others: &[i64], won: bool, winner: Option<i64>, streak: i64) -> i64 {
    let mine = standing(rating);
    if won {
        let gained: i64 =
            others.iter().map(|other| points(true, standing(*other).step() - mine.step(), mine.league)).sum();
        return gained.min(TABLE_CAP) + streak_bonus(streak);
    }
    let Some(winner) = winner else { return 0 };
    points(false, standing(winner).step() - mine.step(), mine.league)
}

// MARK: Runs

/// Every win in a row past the first adds this much.
pub const STREAK_STEP: i64 = 2;
/// Where a run stops paying more, so a long one is a bonus and not a ladder of its own.
pub const STREAK_CAP: i64 = 10;

/// What a win is worth over the table itself, given the wins already standing in a row
/// behind it. Nothing for the first win of a run, 10 from the sixth on.
pub fn streak_bonus(wins: i64) -> i64 {
    (wins.max(0) * STREAK_STEP).min(STREAK_CAP)
}

/// The run after one result: a win lengthens it, a loss ends it.
pub fn streak_after(won: bool, streak: i64) -> i64 {
    if won { streak.max(0) + 1 } else { 0 }
}

// MARK: The house

/// A ranked game against the house pays a win in full and prices the loss at a fifth of it.
pub const HOUSE_WIN: i64 = 25;
pub const HOUSE_LOSS: i64 = -5;
/// In Gran Maestro the house is a measure rather than a climb: a win pays less and a loss
/// costs more, so its points say how often a player beats the house.
pub const GRAND_HOUSE_WIN: i64 = 15;
pub const GRAND_HOUSE_LOSS: i64 = -10;

/// What a house game is worth to a player at this rating: (win, loss).
pub fn house_stakes(rating: i64) -> (i64, i64) {
    if rating >= GRAND_FLOOR { (GRAND_HOUSE_WIN, GRAND_HOUSE_LOSS) } else { (HOUSE_WIN, HOUSE_LOSS) }
}

/// House games per day the ladder counts. Past this they move nothing, the run included.
pub const HOUSE_GAMES_PER_DAY: i64 = 15;

/// The division the house plays at a table: the strongest real player's there, so a pair
/// cannot meet an easier house by letting the weaker friend lead. Bronze III when nobody
/// at the table has a rank.
pub fn house_step(steps: &[i64]) -> i64 {
    steps.iter().copied().max().unwrap_or(0).clamp(0, GRAND_STEP)
}

/// A rating for a house chair to wear: `jitter` points into the division it plays at, so
/// two house chairs read as two players and both read as the league they play at.
pub fn house_rating(step: i64, jitter: i64) -> i64 {
    let step = step.clamp(0, GRAND_STEP);
    step * POINTS_PER_DIVISION + (jitter % POINTS_PER_DIVISION + POINTS_PER_DIVISION) % POINTS_PER_DIVISION
}

/// What one house game does to a rating, before the floor is applied.
pub fn house_change(won: bool, streak: i64, rating: i64) -> i64 {
    let (win, loss) = house_stakes(rating);
    if won { win + streak_bonus(streak) } else { loss }
}

/// A rating after a change, clamped to the season floor and the top. The floor rises
/// to the start of any league the new rating reaches: (rating, floor).
pub fn apply(change: i64, rating: i64, season_floor: i64) -> (i64, i64) {
    let next = (rating + change).max(season_floor).min(TOP);
    (next, season_floor.max(floor(standing(next).league)))
}
