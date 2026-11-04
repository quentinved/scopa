use std::fmt;

use serde::de::{self, Deserializer, Visitor};
use serde::{Deserialize, Serialize, Serializer};

/// The four suits of the 40-card Italian deck.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Suit {
    Coins,
    Cups,
    Swords,
    Clubs,
}

impl Suit {
    pub const ALL: [Suit; 4] = [Suit::Coins, Suit::Cups, Suit::Swords, Suit::Clubs];

    /// One letter per suit, from the Italian names: denari, coppe, spade, bastoni.
    pub fn initial(self) -> char {
        match self {
            Suit::Coins => 'd',
            Suit::Cups => 'c',
            Suit::Swords => 's',
            Suit::Clubs => 'b',
        }
    }

    /// The name on the wire.
    pub fn raw_value(self) -> &'static str {
        match self {
            Suit::Coins => "coins",
            Suit::Cups => "cups",
            Suit::Swords => "swords",
            Suit::Clubs => "clubs",
        }
    }

    /// Position in `Suit::ALL`.
    pub fn index(self) -> usize {
        self as usize
    }
}

/// Ranks 1 to 10. `value` is the capture value used when summing table cards.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
#[repr(u8)]
pub enum Rank {
    Ace = 1,
    Two,
    Three,
    Four,
    Five,
    Six,
    Seven,
    Knave,
    Knight,
    King,
}

impl Rank {
    pub const ALL: [Rank; 10] = [
        Rank::Ace,
        Rank::Two,
        Rank::Three,
        Rank::Four,
        Rank::Five,
        Rank::Six,
        Rank::Seven,
        Rank::Knave,
        Rank::Knight,
        Rank::King,
    ];

    /// Swift's `rawValue`: 1 for the ace up to 10 for the king.
    pub fn value(self) -> i32 {
        self as i32
    }

    pub fn from_value(value: i64) -> Option<Rank> {
        (1..=10).contains(&value).then(|| Rank::ALL[(value - 1) as usize])
    }

    pub fn is_face(self) -> bool {
        self >= Rank::Knave
    }
}

impl Serialize for Rank {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        serializer.serialize_u8(*self as u8)
    }
}

impl<'de> Deserialize<'de> for Rank {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        struct RankVisitor;
        impl Visitor<'_> for RankVisitor {
            type Value = Rank;
            fn expecting(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
                formatter.write_str("a rank from 1 to 10")
            }
            fn visit_i64<E: de::Error>(self, value: i64) -> Result<Rank, E> {
                Rank::from_value(value)
                    .ok_or_else(|| E::custom(format!("Cannot initialize Rank from invalid Int value {value}")))
            }
            fn visit_u64<E: de::Error>(self, value: u64) -> Result<Rank, E> {
                self.visit_i64(i64::try_from(value).unwrap_or(i64::MAX))
            }
        }
        deserializer.deserialize_i64(RankVisitor)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Card {
    pub suit: Suit,
    pub rank: Rank,
}

impl Card {
    pub const fn new(rank: Rank, suit: Suit) -> Card {
        Card { suit, rank }
    }

    /// The 7 of coins, worth one point on its own.
    pub const SETTEBELLO: Card = Card::new(Rank::Seven, Suit::Coins);
    /// The king of coins, a point of its own where re bello is played.
    pub const RE_BELLO: Card = Card::new(Rank::King, Suit::Coins);
    /// The seven of cups, Cirulla's wild card: whatever helps in a declaration, a plain
    /// seven everywhere else.
    pub const MATTA: Card = Card::new(Rank::Seven, Suit::Cups);

    /// Position in `Deck::STANDARD`, 0 to 39.
    pub fn index(self) -> usize {
        self.suit.index() * 10 + self.rank as usize - 1
    }

    pub fn from_index(index: usize) -> Card {
        Card::new(Rank::ALL[index % 10], Suit::ALL[index / 10])
    }
}

/// "7d" for the seven of coins. Italian initials, because three English suit names start with c.
impl fmt::Display for Card {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}{}", self.rank.value(), self.suit.initial())
    }
}

/// Swift's `rankSum` on a sequence of cards.
pub fn rank_sum(cards: &[Card]) -> i32 {
    cards.iter().map(|card| card.rank.value()).sum()
}

/// A set of cards as forty bits, in deck order. Swift uses `Set<Card>` wherever only
/// membership matters; none of those places ever depended on the set's order.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct CardSet(u64);

impl CardSet {
    pub const EMPTY: CardSet = CardSet(0);

    pub fn contains(self, card: Card) -> bool {
        self.0 & (1 << card.index()) != 0
    }

    pub fn insert(&mut self, card: Card) -> bool {
        let fresh = !self.contains(card);
        self.0 |= 1 << card.index();
        fresh
    }

    pub fn remove(&mut self, card: Card) -> bool {
        let held = self.contains(card);
        self.0 &= !(1 << card.index());
        held
    }

    pub fn len(self) -> usize {
        self.0.count_ones() as usize
    }

    pub fn is_empty(self) -> bool {
        self.0 == 0
    }

    pub fn is_subset(self, other: CardSet) -> bool {
        self.0 & !other.0 == 0
    }

    pub fn union(self, other: CardSet) -> CardSet {
        CardSet(self.0 | other.0)
    }

    /// The cards in deck order.
    pub fn iter(self) -> impl Iterator<Item = Card> {
        (0..40).filter(move |index| self.0 & (1 << index) != 0).map(Card::from_index)
    }

    pub fn to_vec(self) -> Vec<Card> {
        self.iter().collect()
    }
}

impl FromIterator<Card> for CardSet {
    fn from_iter<I: IntoIterator<Item = Card>>(iter: I) -> Self {
        let mut set = CardSet::EMPTY;
        set.extend(iter);
        set
    }
}

impl<'a> FromIterator<&'a Card> for CardSet {
    fn from_iter<I: IntoIterator<Item = &'a Card>>(iter: I) -> Self {
        iter.into_iter().copied().collect()
    }
}

impl Extend<Card> for CardSet {
    fn extend<I: IntoIterator<Item = Card>>(&mut self, iter: I) {
        for card in iter {
            self.insert(card);
        }
    }
}

/// Whether two lists hold the same cards, whatever the order: Swift's `Set(a) == Set(b)`.
pub(crate) fn same_cards(a: &[Card], b: &[Card]) -> bool {
    a.iter().collect::<CardSet>() == b.iter().collect::<CardSet>()
}
