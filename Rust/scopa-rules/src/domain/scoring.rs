use std::collections::BTreeMap;

use serde::ser::SerializeStruct;
use serde::{Deserialize, Deserializer, Serialize, Serializer};

use crate::domain::card::{Card, CardSet, Rank, Suit};
use crate::domain::house_rule::{HouseRule, HouseRules};
use crate::domain::table_rules::{PrimieraRule, TieRule};
use crate::wire::{Flat, FlatMap};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum ScoreCategory {
    Cards,
    Coins,
    Settebello,
    Primiera,
    /// House rules: only scored on a table that plays them.
    ReBello,
    Napola,
}

impl ScoreCategory {
    pub const ALL: [ScoreCategory; 6] = [
        ScoreCategory::Cards,
        ScoreCategory::Coins,
        ScoreCategory::Settebello,
        ScoreCategory::Primiera,
        ScoreCategory::ReBello,
        ScoreCategory::Napola,
    ];

    /// The four points every table plays for. Taking all of them is a cappotto.
    pub const CLASSIC: [ScoreCategory; 4] =
        [ScoreCategory::Cards, ScoreCategory::Coins, ScoreCategory::Settebello, ScoreCategory::Primiera];
}

/// Points earned in one round, with the side that won each category (None on a tie).
///
/// The three dictionaries go on the wire as Swift writes a dictionary keyed by an enum: a
/// flat `[key, value, key, value]` array.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct RoundScore {
    pub points: Vec<i32>,
    pub category_winners: BTreeMap<ScoreCategory, Option<usize>>,
    pub scope: Vec<i32>,
    /// What each side had in each category, indexed by side: cards, coins, 1 or 0 for the
    /// settebello, and the primiera total. For a summary that shows why a point went where it did.
    pub tallies: BTreeMap<ScoreCategory, Vec<i32>>,
    /// Each side's best card per suit, best first. Under most-sevens, its sevens.
    pub primiera_cards: Vec<Vec<Card>>,
    /// What each side took from each category, indexed by side. Under shared ties a
    /// category with no single winner still pays, so a summary reads from here.
    pub category_points: BTreeMap<ScoreCategory, Vec<i32>>,
}

impl RoundScore {
    /// A score with only what the oldest builds sent.
    pub fn new(
        points: Vec<i32>,
        category_winners: BTreeMap<ScoreCategory, Option<usize>>,
        scope: Vec<i32>,
    ) -> RoundScore {
        RoundScore {
            points,
            category_winners,
            scope,
            tallies: BTreeMap::new(),
            primiera_cards: Vec::new(),
            category_points: BTreeMap::new(),
        }
    }

    /// What `side` took for `category`.
    pub fn points_for(&self, category: ScoreCategory, side: usize) -> i32 {
        if let Some(points) = self.category_points.get(&category).and_then(|points| points.get(side)) {
            return *points;
        }
        let winner = self.category_winners.get(&category).copied().flatten();
        i32::from(winner == Some(side))
    }

    /// The winner of a category: None when it was level or not played.
    pub fn winner(&self, category: ScoreCategory) -> Option<usize> {
        self.category_winners.get(&category).copied().flatten()
    }
}

impl Serialize for RoundScore {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        let mut out = serializer.serialize_struct("RoundScore", 6)?;
        out.serialize_field("points", &self.points)?;
        out.serialize_field("categoryWinners", &Flat(&self.category_winners))?;
        out.serialize_field("scope", &self.scope)?;
        out.serialize_field("tallies", &Flat(&self.tallies))?;
        out.serialize_field("primieraCards", &self.primiera_cards)?;
        out.serialize_field("categoryPoints", &Flat(&self.category_points))?;
        out.end()
    }
}

/// By hand in Swift, so a round scored by an older build still reads back.
impl<'de> Deserialize<'de> for RoundScore {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        #[derive(Deserialize)]
        #[serde(rename_all = "camelCase")]
        struct Wire {
            points: Vec<i32>,
            category_winners: FlatMap<ScoreCategory, Option<usize>>,
            scope: Vec<i32>,
            #[serde(default)]
            tallies: Option<FlatMap<ScoreCategory, Vec<i32>>>,
            #[serde(default)]
            primiera_cards: Option<Vec<Vec<Card>>>,
            #[serde(default)]
            category_points: Option<FlatMap<ScoreCategory, Vec<i32>>>,
        }
        let wire = Wire::deserialize(deserializer)?;
        let category_winners = wire.category_winners.0;
        // Before shared ties existed a category paid at most one point, to its winner.
        let category_points = match wire.category_points {
            Some(points) => points.0,
            None => category_winners
                .iter()
                .map(|(category, winner)| {
                    let paid = (0..wire.points.len()).map(|side| i32::from(*winner == Some(side))).collect();
                    (*category, paid)
                })
                .collect(),
        };
        Ok(RoundScore {
            points: wire.points,
            category_winners,
            scope: wire.scope,
            tallies: wire.tallies.map(|tallies| tallies.0).unwrap_or_default(),
            primiera_cards: wire.primiera_cards.unwrap_or_default(),
            category_points,
        })
    }
}

/// Card values used for the primiera: 7 is best, then 6, ace, 5, 4, 3, 2, and face cards last.
pub fn primiera_value(rank: Rank) -> i32 {
    match rank {
        Rank::Seven => 21,
        Rank::Six => 18,
        Rank::Ace => 16,
        Rank::Five => 15,
        Rank::Four => 14,
        Rank::Three => 13,
        Rank::Two => 12,
        Rank::Knave | Rank::Knight | Rank::King => 10,
    }
}

/// Best card per suit, summed. A missing suit contributes nothing.
pub fn primiera(cards: &[Card]) -> i32 {
    primiera_cards(cards).iter().map(|card| primiera_value(card.rank)).sum()
}

/// The best card in each suit, best first. Of equals, the first in the pile.
pub fn primiera_cards(cards: &[Card]) -> Vec<Card> {
    let mut best: Vec<Card> = Suit::ALL
        .iter()
        .filter_map(|suit| {
            crate::swift::max_by(cards.iter().filter(|card| card.suit == *suit).copied(), |a, b| {
                primiera_value(a.rank) < primiera_value(b.rank)
            })
        })
        .collect();
    best.sort_by_key(|card| std::cmp::Reverse(primiera_value(card.rank)));
    best
}

/// The napola in a pile: ace, two and three of coins, and how far the coins run on from
/// them. Zero without all three.
pub fn napola(cards: &[Card]) -> i32 {
    let coins: CardSet = cards.iter().filter(|card| card.suit == Suit::Coins).collect();
    let run = Rank::ALL.iter().take_while(|rank| coins.contains(Card::new(**rank, Suit::Coins))).count() as i32;
    if run >= 3 { run } else { 0 }
}

/// Scores a round. `Rules` passes the table's own rules; the rulebook is
/// `PrimieraRule::Classic`, `TieRule::Classic` and no house rules.
pub fn score(
    captures: &[Vec<Card>],
    scope: &[i32],
    rule: PrimieraRule,
    ties: TieRule,
    house: HouseRules,
) -> RoundScore {
    let mut sheet = Sheet {
        points: scope.to_vec(),
        ties,
        winners: BTreeMap::new(),
        tallies: BTreeMap::new(),
        awarded: BTreeMap::new(),
    };
    let count = |pile: &Vec<Card>, test: &dyn Fn(&Card) -> bool| pile.iter().filter(|card| test(card)).count() as i32;
    sheet.award(ScoreCategory::Cards, captures.iter().map(|pile| pile.len() as i32).collect());
    sheet.award(
        ScoreCategory::Coins,
        captures.iter().map(|pile| count(pile, &|card| card.suit == Suit::Coins)).collect(),
    );
    sheet.award(
        ScoreCategory::Settebello,
        captures.iter().map(|pile| i32::from(pile.contains(&Card::SETTEBELLO))).collect(),
    );
    let primiera_cards: Vec<Vec<Card>> = match rule {
        PrimieraRule::Classic => {
            sheet.award(ScoreCategory::Primiera, captures.iter().map(|pile| primiera(pile)).collect());
            captures.iter().map(|pile| self::primiera_cards(pile)).collect()
        }
        PrimieraRule::MostSevens => {
            let sevens: Vec<Vec<Card>> = captures
                .iter()
                .map(|pile| pile.iter().filter(|card| card.rank == Rank::Seven).copied().collect())
                .collect();
            sheet.award(ScoreCategory::Primiera, sevens.iter().map(|pile| pile.len() as i32).collect());
            sevens
        }
    };
    // Only on a table that plays them, so a classic round's score reads as it always did.
    if house.contains(HouseRule::ReBello) {
        sheet.award(
            ScoreCategory::ReBello,
            captures.iter().map(|pile| i32::from(pile.contains(&Card::RE_BELLO))).collect(),
        );
    }
    if house.contains(HouseRule::Napola) {
        sheet.add(ScoreCategory::Napola, captures.iter().map(|pile| napola(pile)).collect());
    }
    RoundScore {
        points: sheet.points,
        category_winners: sheet.winners,
        scope: scope.to_vec(),
        tallies: sheet.tallies,
        primiera_cards,
        category_points: sheet.awarded,
    }
}

/// The running bookkeeping while a round is scored, one category at a time.
struct Sheet {
    points: Vec<i32>,
    ties: TieRule,
    winners: BTreeMap<ScoreCategory, Option<usize>>,
    tallies: BTreeMap<ScoreCategory, Vec<i32>>,
    awarded: BTreeMap<ScoreCategory, Vec<i32>>,
}

impl Sheet {
    fn award(&mut self, category: ScoreCategory, values: Vec<i32>) {
        let top = leaders(&values);
        self.winners.insert(category, if top.len() == 1 { Some(top[0]) } else { None });
        // One clear winner takes the point. Several level at the top take one each only under shared ties.
        let mut take = vec![0; values.len()];
        if top.len() == 1 || self.ties == TieRule::Shared {
            for side in top {
                take[side] = 1;
                self.points[side] += 1;
            }
        }
        self.tallies.insert(category, values);
        self.awarded.insert(category, take);
    }

    /// A category that pays its tally straight out rather than a point to the leader.
    /// Only one pile can hold the ace of coins, so at most one side scores a napola.
    fn add(&mut self, category: ScoreCategory, values: Vec<i32>) {
        for (side, value) in values.iter().enumerate() {
            self.points[side] += value;
        }
        self.winners.insert(category, unique_max(&values));
        self.tallies.insert(category, values.clone());
        self.awarded.insert(category, values);
    }
}

/// Index of the strictly largest value, or None when the top is shared or all zero.
pub fn unique_max(values: &[i32]) -> Option<usize> {
    let top = leaders(values);
    if top.len() == 1 { Some(top[0]) } else { None }
}

/// Every side holding the largest value. Empty when nobody scored at all.
pub fn leaders(values: &[i32]) -> Vec<usize> {
    match values.iter().max() {
        Some(&best) if best > 0 => (0..values.len()).filter(|index| values[*index] == best).collect(),
        _ => Vec::new(),
    }
}
