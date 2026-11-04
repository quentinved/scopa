//! A hand laid out to teach one house rule: the deck in dealing order and the moves that
//! play it out, so everything the rule does happens in front of the learner, the same way
//! every time. The learner sits in seat 0 and the dealer is seat 0, so seat 1 leads.
//!
//! Heads-up rules are taught on a short deck of one hand, so the round is counted as soon
//! as the lesson is over. Scopone needs the whole deck for ten cards each, so its moves
//! stop after the first sweeps and the rest of the hand is played freely.

use crate::domain::card::{Card, CardSet, Rank, Suit};
use crate::domain::deck;
use crate::domain::house_rule::HouseRule;
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;

#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct PracticeDeal {
    pub rule: HouseRule,
    pub seats: usize,
    pub deck: Vec<Card>,
    /// Every scripted move of the hand in turn order, the learner's and the bots' alike.
    pub moves: Vec<Move>,
}

impl PracticeDeal {
    pub const LEARNER: usize = 0;

    pub fn teams(&self) -> bool {
        self.seats == 4
    }

    /// What the table's bots are told to play.
    pub fn bot_moves(&self) -> Vec<Move> {
        self.moves.iter().filter(|mv| mv.seat != Self::LEARNER).cloned().collect()
    }

    /// How many cards of this deal have been played so far, read off a view of it.
    pub fn played(&self, view: &PlayerView) -> i64 {
        self.deck.len() as i64
            - view.configuration.table_size() as i64
            - view.stock_count as i64
            - view.cards_in_play() as i64
    }
}

impl HouseRule {
    pub fn practice(self) -> PracticeDeal {
        match self {
            HouseRule::Napola => napola(),
            HouseRule::AssoPigliaTutto => asso(),
            HouseRule::ReBello => re_bello(),
            HouseRule::Scopone => scopone(),
            HouseRule::Cirulla => cirulla(),
        }
    }
}

const fn c(rank: Rank, suit: Suit) -> Card {
    Card::new(rank, suit)
}

fn you(card: Card, captures: &[Card]) -> Move {
    Move::take(0, card, captures.to_vec())
}

fn seat(seat: usize, card: Card, captures: &[Card]) -> Move {
    Move::take(seat, card, captures.to_vec())
}

use Rank::*;
use Suit::*;

/// The 3 of coins takes the ace and the 2 for a napola of three, then the 4 makes it four.
fn napola() -> PracticeDeal {
    PracticeDeal {
        rule: HouseRule::Napola,
        seats: 2,
        deck: deck::stacked(
            &[c(Ace, Coins), c(Two, Coins), c(Six, Cups), c(King, Swords)],
            &[vec![
                vec![c(Three, Coins), c(Four, Cups), c(King, Cups)],
                vec![c(Four, Coins), c(Six, Clubs), c(Five, Swords)],
            ]],
        ),
        moves: vec![
            seat(1, c(Four, Coins), &[]),
            you(c(Three, Coins), &[c(Ace, Coins), c(Two, Coins)]),
            seat(1, c(Six, Clubs), &[c(Six, Cups)]),
            you(c(Four, Cups), &[c(Four, Coins)]),
            seat(1, c(Five, Swords), &[]),
            you(c(King, Cups), &[c(King, Swords)]),
        ],
    }
}

/// No ace on the table; yours takes all five cards, and no scopa. Then an ace laid on an
/// empty table, taken by the next.
fn asso() -> PracticeDeal {
    PracticeDeal {
        rule: HouseRule::AssoPigliaTutto,
        seats: 2,
        deck: deck::stacked(
            &[c(Five, Coins), c(King, Clubs), c(Three, Swords), c(Six, Cups)],
            &[vec![
                vec![c(Ace, Cups), c(Ace, Clubs), c(Seven, Swords)],
                vec![c(Two, Cups), c(Ace, Swords), c(Four, Clubs)],
            ]],
        ),
        moves: vec![
            seat(1, c(Two, Cups), &[]),
            you(c(Ace, Cups), &[c(Five, Coins), c(King, Clubs), c(Three, Swords), c(Six, Cups), c(Two, Cups)]),
            seat(1, c(Ace, Swords), &[]),
            you(c(Ace, Clubs), &[c(Ace, Swords)]),
            seat(1, c(Four, Clubs), &[]),
            you(c(Seven, Swords), &[]),
        ],
    }
}

/// Any king takes the king of coins, then the settebello beside it: a point each.
fn re_bello() -> PracticeDeal {
    PracticeDeal {
        rule: HouseRule::ReBello,
        seats: 2,
        deck: deck::stacked(
            &[Card::RE_BELLO, c(Three, Cups), c(Five, Swords), c(Two, Clubs)],
            &[vec![
                vec![c(King, Cups), Card::SETTEBELLO, c(Two, Swords)],
                vec![c(Five, Clubs), c(Four, Swords), c(Knave, Clubs)],
            ]],
        ),
        moves: vec![
            seat(1, c(Five, Clubs), &[c(Five, Swords)]),
            you(c(King, Cups), &[Card::RE_BELLO]),
            seat(1, c(Four, Swords), &[]),
            you(Card::SETTEBELLO, &[c(Three, Cups), c(Four, Swords)]),
            seat(1, c(Knave, Clubs), &[]),
            you(c(Two, Swords), &[c(Two, Clubs)]),
        ],
    }
}

/// Your hand of nine is declared at the deal; your ace sweeps a table with no ace on it,
/// your 5 makes fifteen with the king laid on the empty table, and your 3 takes the last.
fn cirulla() -> PracticeDeal {
    PracticeDeal {
        rule: HouseRule::Cirulla,
        seats: 2,
        deck: deck::stacked(
            &[c(King, Swords), c(Six, Coins), c(Two, Clubs), c(Knave, Clubs)],
            &[vec![
                vec![c(Ace, Cups), c(Three, Swords), c(Five, Clubs)],
                vec![c(Four, Swords), c(King, Clubs), c(Three, Coins)],
            ]],
        ),
        moves: vec![
            seat(1, c(Four, Swords), &[]),
            you(c(Ace, Cups), &[c(King, Swords), c(Six, Coins), c(Two, Clubs), c(Knave, Clubs), c(Four, Swords)]),
            seat(1, c(King, Clubs), &[]),
            you(c(Five, Clubs), &[c(King, Clubs)]),
            seat(1, c(Three, Coins), &[]),
            you(c(Three, Swords), &[c(Three, Coins)]),
        ],
    }
}

/// An empty table, so the lead is laid; your partner sweeps it, and so do you.
fn scopone() -> PracticeDeal {
    let opening =
        vec![vec![c(Three, Coins)], vec![c(Five, Cups), c(Knight, Cups)], vec![c(Five, Swords)], vec![c(Three, Clubs)]];
    PracticeDeal {
        rule: HouseRule::Scopone,
        seats: 4,
        deck: deck::stacked(&[], &[ten_each(opening)]),
        moves: vec![
            seat(1, c(Five, Cups), &[]),
            seat(2, c(Five, Swords), &[c(Five, Cups)]),
            seat(3, c(Three, Clubs), &[]),
            you(c(Three, Coins), &[c(Three, Clubs)]),
            seat(1, c(Knight, Cups), &[]),
        ],
    }
}

/// Four hands of ten: the cards each seat must hold, then the rest of the deck dealt
/// round the table one at a time.
fn ten_each(opening: Vec<Vec<Card>>) -> Vec<Vec<Card>> {
    let held: CardSet = opening.iter().flatten().collect();
    let mut hands = opening;
    let mut seat = 0;
    for card in deck::STANDARD.iter().filter(|card| !held.contains(**card)) {
        while hands[seat].len() == 10 {
            seat = (seat + 1) % hands.len();
        }
        hands[seat].push(*card);
        seat = (seat + 1) % hands.len();
    }
    hands
}
