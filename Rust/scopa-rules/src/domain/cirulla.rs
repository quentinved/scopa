//! Cirulla, as Genoa plays it, on top of the classic game: what a card may take, and what
//! is declared at the deal. Scored like the classic game, plus the napola as the piccola
//! and every declaration as scope.

use serde::{Deserialize, Serialize};

use crate::domain::card::{Card, Rank, rank_sum};
use crate::domain::game_state::Round;
use crate::domain::house_rule::HouseRule;
use crate::domain::moves::GameEvent;
use crate::domain::player::GameConfiguration;
use crate::domain::rules;

/// What a seat declares at Cirulla for the scope it is worth: its hand as it is dealt, or,
/// the dealer, the four cards laid face up. The table declares for everybody, at the deal.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Declaration {
    /// A hand worth nine or less, the picture cards counting 8, 9 and 10: three scope.
    Buona,
    /// Three of a kind in hand: ten scope. Where a hand is both, only this counts.
    Decino,
    /// The four cards dealt face up add up to fifteen: the dealer takes them, a scopa.
    Quindici,
    /// Or to thirty: the dealer takes them, two scope.
    Trenta,
}

impl Declaration {
    pub const ALL: [Declaration; 4] =
        [Declaration::Buona, Declaration::Decino, Declaration::Quindici, Declaration::Trenta];

    /// What it adds to the side's scope.
    pub fn scope(self) -> i32 {
        match self {
            Declaration::Buona => 3,
            Declaration::Decino => 10,
            Declaration::Quindici => 1,
            Declaration::Trenta => 2,
        }
    }

    pub fn raw_value(self) -> &'static str {
        match self {
            Declaration::Buona => "buona",
            Declaration::Decino => "decino",
            Declaration::Quindici => "quindici",
            Declaration::Trenta => "trenta",
        }
    }
}

/// Every legal take for `card`. A card of its own rank on the table must be taken, as
/// ever; otherwise it may take a sum equal to it, or cards that make fifteen with it. An
/// ace sweeps a table with no ace on it, and on one with an ace may take that ace or make
/// fifteen.
pub(crate) fn capture_options(card: Card, table: &[Card]) -> Vec<Vec<Card>> {
    if table.is_empty() {
        return Vec::new();
    }
    let fifteens = rules::subsets(table, 15 - card.rank.value());
    let singles: Vec<Vec<Card>> =
        table.iter().filter(|other| other.rank == card.rank).map(|other| vec![*other]).collect();
    if card.rank == Rank::Ace {
        return if singles.is_empty() { vec![table.to_vec()] } else { singles.into_iter().chain(fifteens).collect() };
    }
    if !singles.is_empty() {
        return singles;
    }
    let smaller: Vec<Card> = table.iter().filter(|other| other.rank < card.rank).copied().collect();
    rules::subsets(&smaller, card.rank.value()).into_iter().chain(fifteens).collect()
}

/// Whether a take is a fifteen rather than a match or a sum: the card played and what it
/// took add up to fifteen. A match or a sum never does, a card being worth half of fifteen
/// at most.
pub fn is_fifteen(card: Card, captures: &[Card]) -> bool {
    if captures.is_empty() || card.rank.value() + rank_sum(captures) != 15 {
        return false;
    }
    // An ace that met no ace swept the table, whatever it all came to.
    card.rank != Rank::Ace || captures.iter().any(|taken| taken.rank == Rank::Ace)
}

/// What a hand of three declares, if anything. The matta counts as whatever helps.
pub fn declaration(hand: &[Card]) -> Option<Declaration> {
    if hand.len() != 3 {
        return None;
    }
    let others: Vec<Card> = hand.iter().filter(|card| **card != Card::MATTA).copied().collect();
    if others.iter().all(|card| card.rank == others[0].rank) {
        return Some(Declaration::Decino);
    }
    // The matta is at least an ace, so it adds one to the sum.
    let least = rank_sum(&others) + (hand.len() - others.len()) as i32;
    (least <= 9).then_some(Declaration::Buona)
}

/// What the four cards laid face up declare for the dealer, if anything. The matta counts
/// as whichever card from ace to king makes thirty, or else fifteen.
pub fn table_declaration(table: &[Card]) -> Option<Declaration> {
    if table.len() != 4 {
        return None;
    }
    let others: Vec<Card> = table.iter().filter(|card| **card != Card::MATTA).copied().collect();
    let sum = rank_sum(&others);
    if others.len() == table.len() {
        return match sum {
            15 => Some(Declaration::Quindici),
            30 => Some(Declaration::Trenta),
            _ => None,
        };
    }
    let card = 1..=Rank::King.value();
    if card.contains(&(30 - sum)) {
        return Some(Declaration::Trenta);
    }
    card.contains(&(15 - sum)).then_some(Declaration::Quindici)
}

// MARK: At the deal

/// What is declared as a deal lands, at a Cirulla table: the dealer's table, when `dealer`
/// opens a round, then the hands in the order they play. Nothing elsewhere.
pub(crate) fn declarations(round: &mut Round, dealer: Option<usize>, config: &GameConfiguration) -> Vec<GameEvent> {
    if !config.house.contains(HouseRule::Cirulla) {
        return Vec::new();
    }
    let mut events = dealer.map(|dealer| dealer_takes(round, dealer, config)).unwrap_or_default();
    events.extend(declare_hands(round, config));
    events
}

/// The dealer's take of a table that makes fifteen or thirty, at the start of a round.
fn dealer_takes(round: &mut Round, dealer: usize, config: &GameConfiguration) -> Vec<GameEvent> {
    let Some(call) = table_declaration(&round.table) else { return Vec::new() };
    let side = config.side_of_seat(dealer);
    let cards = std::mem::take(&mut round.table);
    round.captures[side].extend_from_slice(&cards);
    round.last_capture_side = Some(side);
    round.scope[side] += call.scope();
    vec![GameEvent::Declared { seat: dealer, call, cards }]
}

/// Every hand just dealt that declares, in the order the seats play.
fn declare_hands(round: &mut Round, config: &GameConfiguration) -> Vec<GameEvent> {
    let mut events = Vec::new();
    let mut seat = round.turn_seat;
    for _ in 0..config.seat_count() {
        if let Some(call) = declaration(&round.hands[seat]) {
            round.scope[config.side_of_seat(seat)] += call.scope();
            events.push(GameEvent::Declared { seat, call, cards: round.hands[seat].clone() });
        }
        seat = config.next_seat(seat);
    }
    events
}

/// The deck is shuffled again while two aces or more would land face up: an ace could not
/// then sweep anything until they were gone.
pub(crate) fn misdeals(table: &[Card]) -> bool {
    table.iter().filter(|card| card.rank == Rank::Ace).count() >= 2
}
