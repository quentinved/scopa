use std::fmt;

use serde::de::{self, Deserializer, SeqAccess, Visitor};
use serde::ser::SerializeSeq;
use serde::{Deserialize, Serialize, Serializer};

use crate::domain::card::{Card, Rank};

/// A regional rule a table may play on top of classic Scopa. Any mix may be on at once;
/// none of them is the rulebook game.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum HouseRule {
    /// Four in two teams, ten cards each and nothing on the table: the whole deck is dealt at once.
    Scopone,
    /// The king of coins is a point of its own, like the settebello.
    ReBello,
    /// Ace, two and three of coins score three, and one more for every coin that runs on from them.
    Napola,
    /// An ace takes everything on the table. Taking it all that way is not a scopa.
    AssoPigliaTutto,
    /// Genoa's game: a card also takes whatever makes fifteen with it, an ace sweeps a table
    /// with no ace on it, and a weak hand or three of a kind is declared for scope. The
    /// napola is counted too, as the piccola. See `cirulla`.
    Cirulla,
}

impl HouseRule {
    pub const ALL: [HouseRule; 5] =
        [HouseRule::Scopone, HouseRule::ReBello, HouseRule::Napola, HouseRule::AssoPigliaTutto, HouseRule::Cirulla];

    /// The rules every build has played since house rules came in. A player whose build
    /// never said what it plays is taken to play these and nothing newer.
    pub const ORIGINAL: HouseRules = HouseRules(0b1111);

    /// Rules that cannot share a table with this one, so picking it takes them off. Cirulla
    /// deals three and has its own ace; the napola it already counts, as the piccola.
    pub fn clashes(self) -> HouseRules {
        match self {
            HouseRule::Cirulla => [HouseRule::Scopone, HouseRule::AssoPigliaTutto, HouseRule::Napola].into(),
            HouseRule::Scopone | HouseRule::AssoPigliaTutto => [HouseRule::Cirulla].into(),
            HouseRule::ReBello | HouseRule::Napola => HouseRules::NONE,
        }
    }

    /// Rules this one plays already, under another name.
    pub fn includes(self) -> HouseRules {
        if self == HouseRule::Cirulla { [HouseRule::Napola].into() } else { HouseRules::NONE }
    }

    /// The score a table playing this rule is played to, where it is not the classic 11:
    /// Genoa plays Cirulla to 51, a round of it being worth about four classic ones.
    pub fn played_to(self) -> Option<i32> {
        (self == HouseRule::Cirulla).then_some(51)
    }

    pub fn raw_value(self) -> &'static str {
        match self {
            HouseRule::Scopone => "scopone",
            HouseRule::ReBello => "reBello",
            HouseRule::Napola => "napola",
            HouseRule::AssoPigliaTutto => "assoPigliaTutto",
            HouseRule::Cirulla => "cirulla",
        }
    }

    pub fn from_raw_value(raw: &str) -> Option<HouseRule> {
        HouseRule::ALL.into_iter().find(|rule| rule.raw_value() == raw)
    }
}

/// Swift's `Set<HouseRule>`. On the wire it is the rules' names sorted, and a name this
/// build does not know is dropped rather than failing the whole table.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct HouseRules(u8);

impl HouseRules {
    pub const NONE: HouseRules = HouseRules(0);

    pub fn contains(self, rule: HouseRule) -> bool {
        self.0 & (1 << rule as u8) != 0
    }

    pub fn insert(&mut self, rule: HouseRule) {
        self.0 |= 1 << rule as u8;
    }

    pub fn remove(&mut self, rule: HouseRule) {
        self.0 &= !(1 << rule as u8);
    }

    pub fn is_empty(&self) -> bool {
        self.0 == 0
    }

    /// In declaration order.
    pub fn iter(self) -> impl Iterator<Item = HouseRule> {
        HouseRule::ALL.into_iter().filter(move |rule| self.contains(*rule))
    }

    /// The names as the wire carries them: sorted.
    pub fn raw_values(self) -> Vec<&'static str> {
        let mut names: Vec<_> = self.iter().map(HouseRule::raw_value).collect();
        names.sort_unstable();
        names
    }

    /// Whether playing `card` and clearing the table that way scores a scopa. An ace that
    /// takes everything because it may is not a sweep anyone earned, except at Cirulla,
    /// whose ace only sweeps a table with no ace on it, and whose ace governs where both are on.
    pub fn sweep_scores(self, card: Card) -> bool {
        card.rank != Rank::Ace || self.contains(HouseRule::Cirulla) || !self.contains(HouseRule::AssoPigliaTutto)
    }

    /// Whether the napola is counted: on its own, or as Cirulla's piccola. Once either way.
    pub fn scores_napola(self) -> bool {
        self.contains(HouseRule::Napola) || self.contains(HouseRule::Cirulla)
    }

    /// Whether every rule here is also in `other`.
    pub fn is_subset(self, other: HouseRules) -> bool {
        self.0 & !other.0 == 0
    }

    /// The table's rules with `rule` turned on, and whatever clashes with it turned off.
    pub fn picking(self, rule: HouseRule) -> HouseRules {
        let mut rules = HouseRules(self.0 & !rule.clashes().0);
        rules.insert(rule);
        rules
    }
}

impl FromIterator<HouseRule> for HouseRules {
    fn from_iter<I: IntoIterator<Item = HouseRule>>(iter: I) -> Self {
        let mut rules = HouseRules::NONE;
        for rule in iter {
            rules.insert(rule);
        }
        rules
    }
}

impl<const N: usize> From<[HouseRule; N]> for HouseRules {
    fn from(rules: [HouseRule; N]) -> Self {
        rules.into_iter().collect()
    }
}

impl Serialize for HouseRules {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        let names = self.raw_values();
        let mut seq = serializer.serialize_seq(Some(names.len()))?;
        for name in names {
            seq.serialize_element(name)?;
        }
        seq.end()
    }
}

impl<'de> Deserialize<'de> for HouseRules {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        struct RulesVisitor;
        impl<'de> Visitor<'de> for RulesVisitor {
            type Value = HouseRules;
            fn expecting(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
                formatter.write_str("a list of house rule names")
            }
            fn visit_seq<A: SeqAccess<'de>>(self, mut seq: A) -> Result<HouseRules, A::Error> {
                let mut rules = HouseRules::NONE;
                while let Some(name) = seq.next_element::<String>()? {
                    if let Some(rule) = HouseRule::from_raw_value(&name) {
                        rules.insert(rule);
                    }
                }
                Ok(rules)
            }
        }
        deserializer.deserialize_seq(RulesVisitor).map_err(de::Error::custom)
    }
}
