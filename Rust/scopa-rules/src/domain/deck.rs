use crate::domain::card::{Card, Rank, Suit};
use crate::random::RandomNumberGenerator;

/// All 40 cards in a fixed order: coins ace to king, then cups, swords and clubs.
pub const STANDARD: [Card; 40] = standard_deck();

const fn standard_deck() -> [Card; 40] {
    let suits = [Suit::Coins, Suit::Cups, Suit::Swords, Suit::Clubs];
    let ranks = [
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
    let mut deck = [Card::new(Rank::Ace, Suit::Coins); 40];
    let mut index = 0;
    while index < 40 {
        deck[index] = Card::new(ranks[index % 10], suits[index / 10]);
        index += 1;
    }
    deck
}

/// `Deck.shuffled(using:)`.
pub fn shuffled(rng: &mut impl RandomNumberGenerator) -> Vec<Card> {
    rng.shuffled(&STANDARD)
}

/// A deck in the order `Rules::deal` reads it, so `table` goes face up and `deals[0][seat]`
/// is that seat's first hand, `deals[1][seat]` its second, and so on. Shorter than forty
/// cards when the round should be that short.
pub fn stacked(table: &[Card], deals: &[Vec<Vec<Card>>]) -> Vec<Card> {
    // Dealt from the end: the table first, then seat 0, seat 1 and on, deal by deal.
    let mut deck: Vec<Card> =
        deals.iter().rev().flat_map(|hands| hands.iter().rev().flat_map(|hand| hand.iter().copied())).collect();
    deck.extend_from_slice(table);
    deck
}
