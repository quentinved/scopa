use crate::domain::ranking::{self, League};
use crate::domain::table_rules::BotLevel;

/// How hard a bot plays, as two dials. `BotLevel` names three points on them; the house at
/// a ranked table mixes its own from the division it sits in. Neither dial ever shows the
/// bot more than its seat can see.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BotStrength {
    /// Whether it plays the round out over the possible hidden hands, or only weighs the table one move ahead.
    pub searches: bool,
    /// How often it plays the move it thinks is best, 0 to 1. Below one it sometimes takes
    /// the next one down, which is how a beginner plays: nearly right.
    pub follows: f64,
}

impl BotStrength {
    pub fn new(searches: bool, follows: f64) -> BotStrength {
        BotStrength { searches, follows: crate::swift::min_f64(crate::swift::max_f64(follows, 0.0), 1.0) }
    }

    pub fn is_exact(&self) -> bool {
        self.follows >= 1.0
    }

    /// How often the house follows its own advice at the bottom of Bronze.
    const HOUSE_FOLLOWS_FLOOR: f64 = 0.50;
    /// The line the lower ladder is drawn on, from Bronze III to where it once reached at
    /// Maestro I. Kept as it was so nothing below Diamond moved when the top was retuned.
    const HOUSE_LINE_CEILING: f64 = 0.95;
    const HOUSE_LINE_SPAN: i64 = 17;

    /// Divisions from Bronze III to Gran Maestro, as `Standing::step` counts them.
    pub const TOP_STEP: i64 = ranking::GRAND_STEP;

    /// Gold III, where the ramp bends: below it the house hardens as it always has, and from
    /// there to Diamond I more gently, so Diamond plays about the way Platinum used to.
    pub const HOUSE_BENDS_AT: i64 = 6;
    /// Diamond I, the last division of the bend.
    pub const HOUSE_BENDS_UNTIL: i64 = 14;
    /// How often the house follows its own advice at Diamond I.
    const HOUSE_FOLLOWS_BELOW_MAESTRO: f64 = 0.80;

    /// Maestro III to I, then Gran Maestro: two points of `follows` a division. The house
    /// never searches: a house that solves the last hand outright read at the table as one
    /// dealt the cards it needed. The hard setting keeps the search for anyone who wants it.
    const HOUSE_FOLLOWS_AT_TOP: [f64; 4] = [0.82, 0.84, 0.86, 0.88];

    /// How much sloppier the house plays for each ranked game in a row lost to it, and how
    /// many of those it counts. A bad run gets a kinder table, and a win puts it back.
    const RELIEF_PER_LOSS: f64 = 0.05;
    pub const RELIEF_LOSSES: i64 = 3;

    /// What the house plays like at a ranked table, `step` divisions above Bronze III, for a
    /// player who has lost `losses` ranked games in a row to it. Only ranked uses this.
    pub fn house(step: i64, losses: i64) -> BotStrength {
        let step = step.clamp(0, Self::TOP_STEP);
        let relief = losses.clamp(0, Self::RELIEF_LOSSES) as f64 * Self::RELIEF_PER_LOSS;
        BotStrength::new(false, Self::house_follows(step) - relief)
    }

    fn house_follows(step: i64) -> f64 {
        if step > Self::HOUSE_BENDS_UNTIL {
            let index = (step - Self::HOUSE_BENDS_UNTIL - 1).min(Self::HOUSE_FOLLOWS_AT_TOP.len() as i64 - 1);
            return Self::HOUSE_FOLLOWS_AT_TOP[index as usize];
        }
        let line = ramp(Self::HOUSE_FOLLOWS_FLOOR, Self::HOUSE_LINE_CEILING, step, Self::HOUSE_LINE_SPAN);
        if step < Self::HOUSE_BENDS_AT {
            return line;
        }
        let bend =
            ramp(Self::HOUSE_FOLLOWS_FLOOR, Self::HOUSE_LINE_CEILING, Self::HOUSE_BENDS_AT, Self::HOUSE_LINE_SPAN);
        let span = Self::HOUSE_BENDS_UNTIL - Self::HOUSE_BENDS_AT;
        bend + (Self::HOUSE_FOLLOWS_BELOW_MAESTRO - bend) * (step - Self::HOUSE_BENDS_AT) as f64 / span as f64
    }

    /// The house in the middle division of a league, for copy that describes it. Gran
    /// Maestro has only the one.
    pub fn house_in(league: League) -> BotStrength {
        if !league.has_divisions() {
            return Self::house(ranking::GRAND_STEP, 0);
        }
        Self::house(league as i64 * ranking::DIVISIONS_PER_LEAGUE + 1, 0)
    }
}

fn ramp(low: f64, high: f64, step: i64, span: i64) -> f64 {
    if span <= 0 {
        return high;
    }
    low + (high - low) * step as f64 / span as f64
}

impl BotLevel {
    pub fn strength(self) -> BotStrength {
        match self {
            BotLevel::Easy => BotStrength::new(false, 0.62),
            BotLevel::Normal => BotStrength::new(false, 1.0),
            BotLevel::Hard => BotStrength::new(true, 1.0),
        }
    }
}
