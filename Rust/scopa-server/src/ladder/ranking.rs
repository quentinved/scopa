//! The league maths as the ladder routes use them. The numbers are `scopa_rules::ranking`,
//! the same code the phones run, so there is no mirror to keep in step any more; what is
//! added here is only how the Worker told them: a standing with its step and title, and the
//! cap at Maestro I for builds that do not know Gran Maestro.

use scopa_rules::ranking::{self as rules, League};
use scopa_wire::ladder::Standing;

pub use rules::{
    CAMPIONE_POINTS, CAMPIONI, DIVISIONS_PER_LEAGUE, GRAND_FLOOR, GRAND_HOUSE_LOSS, GRAND_HOUSE_WIN, GRAND_STEP,
    HOUSE_GAMES_PER_DAY, HOUSE_LOSS, HOUSE_WIN, POINTS_PER_DIVISION, STREAK_CAP, STREAK_STEP, TABLE_CAP, TOP,
    house_change, house_stakes, is_campione, points, streak_after, streak_bonus,
};

/// Maestro I's last point, where the ladder stopped before Gran Maestro.
pub const LEGACY_TOP: i64 = GRAND_FLOOR - 1;
/// The shortest run a loss leaves to be kept for an ad, once per run.
pub const KEEPABLE_RUN: i64 = 2;
/// Gran Maestro's league number on the wire.
pub const GRAN_MAESTRO: u8 = League::GranMaestro as u8;

/// Where a rating stands. Without `grand` it is told as a build from before Gran Maestro
/// reads it: capped at Maestro I, since those builds know only six leagues.
pub fn standing(rating: i64, grand: bool) -> Standing {
    let capped = rating.clamp(0, if grand { TOP } else { LEGACY_TOP });
    let standing = rules::standing(capped);
    Standing {
        league: standing.league as u8,
        division: standing.division,
        progress: standing.progress,
        step: standing.step(),
        title: standing.title(),
    }
}

/// The rating a league starts at, by its number.
pub fn floor_of(league: u8) -> i64 {
    League::from_raw_value(league as i64).map(rules::floor).unwrap_or(0)
}

/// A winner collects from each loser, capped, and the run is paid on top. `streak` is the
/// run standing before this game.
pub fn change(rating: i64, others: &[i64], won: bool, winner: Option<i64>, streak: i64) -> i64 {
    rules::change(rating, others, won, winner, streak)
}

/// A rating after a change, kept to the floor and the top; the floor rises with the league.
pub fn apply(delta: i64, rating: i64, floor: i64) -> (i64, i64) {
    rules::apply(delta, rating, floor)
}

/// Where a season leaves a player: the bottom of the league they finished in, with that
/// league as the floor. Leagues are kept, divisions are given back.
pub fn reset_for_season(rating: i64) -> (i64, i64) {
    let at = rules::floor(rules::standing(rating).league);
    (at, at)
}
