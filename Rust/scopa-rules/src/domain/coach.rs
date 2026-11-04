//! The voice at your shoulder while the game is on: what each card in your hand would do,
//! and what the player before you just did to the table.
//!
//! It weighs moves with the same `Bot` the review judges a finished game with, so the coach
//! mid-game and the reading afterwards never say different things about the same move.
//! Everything it knows comes out of a `PlayerView`, so it can be handed to a player without
//! showing them a card they are not allowed to see.
//!
//! It names things rather than writing them. The words belong to the interface, in whatever
//! language it is speaking. What belongs here is which thing is worth saying, and in what
//! order.

use crate::domain::bot::{Bot, ScoredMove};
use crate::domain::card::{Card, CardSet, Rank, Suit};
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::review::FINE_GAP;
use crate::domain::rules;
use crate::domain::scoring;
use crate::swift;

/// How a move stands against the best one in the hand.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Standing {
    /// Nothing else in the hand does better.
    Best,
    /// Within a card or two of the best, which is not a mistake.
    Sound,
    /// Costs something worth having.
    Costly,
}

impl Standing {
    pub fn raw_value(self) -> &'static str {
        match self {
            Standing::Best => "best",
            Standing::Sound => "sound",
            Standing::Costly => "costly",
        }
    }
}

/// One thing worth knowing about a move, either for it or against it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Note {
    // What a take is worth.
    /// Clears the table: a point, there and then.
    Sweeps,
    /// Cirulla: the card and what it takes add up to fifteen.
    MakesFifteen,
    TakesSettebello,
    /// Coins coming over, the settebello counted among them.
    TakesCoins(usize),
    /// Cards coming over, the card played counted among them. Only said when the pile
    /// is big enough to matter.
    TakesCards(usize),
    /// The last card of the round takes whatever is still lying there as well.
    TakesTheLeftovers,
    /// The rules left no choice, so there is nothing to weigh.
    OnlyMove,

    // What laying costs.
    /// Nothing on the table matches it and nothing adds up to it.
    NothingMatches,
    /// Of the cards that cannot take, this is the one worth the least to give up.
    CheapestToLose,
    GivesTheSettebello,
    GivesACoin,
    /// A seven, a six or an ace: the cards the primiera is counted from.
    GivesAGoodCard(Rank),

    // What the table is left offering, whichever way the move went.
    /// Anyone holding this rank sweeps what is left behind.
    LeavesASweep(Rank),
    /// The seven of coins stays on the cloth for whoever can reach it.
    LeavesTheSettebello,
}

/// One card in the hand, and what playing it would do. `captures` empty is a lay.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct Counsel {
    pub card: Card,
    pub captures: Vec<Card>,
    pub sweeps: bool,
    pub standing: Standing,
    /// Why the move is worth making, best reason first.
    pub reasons: Vec<Note>,
    /// What it costs or leaves behind, worst first. A card with nothing against it has none.
    pub warnings: Vec<Note>,
}

impl Counsel {
    pub fn takes(&self) -> bool {
        !self.captures.is_empty()
    }
}

/// Somebody else's move, told back from your chair: what they played, what it took,
/// and what the table they left is worth to you.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct Reading {
    pub card: Card,
    pub captures: Vec<Card>,
    pub sweeps: bool,
    /// What the move did, in the order worth hearing.
    pub notes: Vec<Note>,
    /// Your best answer to the table they left, when it is your turn to make one.
    pub answer: Option<Counsel>,
}

impl Reading {
    pub fn takes(&self) -> bool {
        !self.captures.is_empty()
    }
}

// MARK: Your hand

/// Every card in hand, weighed, in the order they are held. A card with more than one
/// way to take is counselled on its best one, which is the take the interface fills in
/// for a beginner, so the advice and the tap agree.
pub fn hand(view: &PlayerView) -> Vec<Counsel> {
    let scored = Bot::default().evaluate(view);
    let Some(top) = scored.iter().map(|scored| scored.score).max() else { return Vec::new() };
    // What laying costs is only worth mentioning against the other cards that have to
    // be laid: "the cheapest to give up" means nothing when it is the only lay going.
    let lays: Vec<&ScoredMove> = scored.iter().filter(|scored| scored.r#move.captures.is_empty()).collect();
    let cheapest = if lays.len() > 1 {
        swift::max_by(lays.iter(), |a, b| a.score < b.score).map(|lay| lay.r#move.card)
    } else {
        None
    };

    view.hand
        .iter()
        .filter_map(|card| {
            let for_card = scored.iter().filter(|scored| scored.r#move.card == *card);
            let pick = swift::max_by(for_card, |a, b| is_weaker(a, b, view))?;
            let gap = top - pick.score;
            let standing = if gap == 0 {
                Standing::Best
            } else if gap <= FINE_GAP {
                Standing::Sound
            } else {
                Standing::Costly
            };
            Some(Counsel {
                card: *card,
                captures: pick.r#move.captures.clone(),
                sweeps: view.is_scopa(pick.r#move.card, &pick.r#move.captures),
                standing,
                reasons: reasons(&pick.r#move, view, scored.len() == 1, cheapest),
                warnings: warnings(&pick.r#move, view),
            })
        })
        .collect()
}

/// The counsel for one card, or None when it is not in hand.
pub fn counsel(card: Card, view: &PlayerView) -> Option<Counsel> {
    hand(view).into_iter().find(|counsel| counsel.card == card)
}

/// Ties are common, two cards taking the same pile, and showing the smaller of two
/// equal takes looks careless. Sweeps first, then the bigger pile, then more coins.
fn is_weaker(lhs: &ScoredMove, rhs: &ScoredMove, view: &PlayerView) -> bool {
    if lhs.score != rhs.score {
        return lhs.score < rhs.score;
    }
    let sweeps =
        (view.is_scopa(lhs.r#move.card, &lhs.r#move.captures), view.is_scopa(rhs.r#move.card, &rhs.r#move.captures));
    if sweeps.0 != sweeps.1 {
        return !sweeps.0;
    }
    if lhs.r#move.captures.len() != rhs.r#move.captures.len() {
        return lhs.r#move.captures.len() < rhs.r#move.captures.len();
    }
    coins(&lhs.r#move.captures) < coins(&rhs.r#move.captures)
}

fn coins(cards: &[Card]) -> usize {
    cards.iter().filter(|card| card.suit == Suit::Coins).count()
}

// MARK: Somebody else's move

/// The move just played, read from this seat. `view` is the table as it stands now, with
/// the captured cards already gone, so what it took is passed in rather than worked out.
pub fn reading(card: Card, captures: &[Card], sweeps: bool, view: &PlayerView) -> Reading {
    let mut notes = Vec::new();
    if sweeps {
        notes.push(Note::Sweeps);
    }
    if view.makes_fifteen(card, captures) {
        notes.push(Note::MakesFifteen);
    }
    let mut taken = captures.to_vec();
    taken.push(card);
    if taken.contains(&Card::SETTEBELLO) && !captures.is_empty() {
        notes.push(Note::TakesSettebello);
    }
    if captures.is_empty() {
        notes.push(Note::NothingMatches);
        if card == Card::SETTEBELLO {
            notes.push(Note::GivesTheSettebello);
        } else if card.suit == Suit::Coins {
            notes.push(Note::GivesACoin);
        }
    } else {
        let coins = coins(&taken);
        if coins > 0 {
            notes.push(Note::TakesCoins(coins));
        }
        if captures.len() + 1 >= 3 {
            notes.push(Note::TakesCards(captures.len() + 1));
        }
    }
    if !sweeps && view.table.contains(&Card::SETTEBELLO) {
        notes.push(Note::LeavesTheSettebello);
    }

    // The answer is what your own hand makes of what they left, which is only advice
    // while it is actually your move: at a table for three or four the next chair is
    // somebody else's, and telling you what you would play from there teaches nothing.
    let answer = if view.is_my_turn() { swift::max_by(hand(view), |a, b| rank(a) < rank(b)) } else { None };
    Reading { card, captures: captures.to_vec(), sweeps, notes, answer }
}

fn rank(counsel: &Counsel) -> i32 {
    (if counsel.standing == Standing::Best { 2 } else { 0 })
        + (if counsel.sweeps { 4 } else { 0 })
        + i32::from(counsel.takes())
}

// MARK: Reasons

fn reasons(mv: &Move, view: &PlayerView, alone: bool, cheapest: Option<Card>) -> Vec<Note> {
    // Said first and then talked through anyway: "your only move" is the answer to
    // "which card?", and what it does is still worth knowing.
    let mut notes = if alone { vec![Note::OnlyMove] } else { Vec::new() };
    if mv.captures.is_empty() {
        notes.push(Note::NothingMatches);
        if Some(mv.card) == cheapest {
            notes.push(Note::CheapestToLose);
        }
        return notes;
    }
    let mut taken = mv.captures.clone();
    taken.push(mv.card);
    if view.is_scopa(mv.card, &mv.captures) {
        notes.push(Note::Sweeps);
    }
    if view.makes_fifteen(mv.card, &mv.captures) {
        notes.push(Note::MakesFifteen);
    }
    if taken.contains(&Card::SETTEBELLO) {
        notes.push(Note::TakesSettebello);
    }
    if view.is_on_last_card() && view.table.len() > mv.captures.len() {
        notes.push(Note::TakesTheLeftovers);
    }
    let coins = coins(&taken);
    if coins > 0 {
        notes.push(Note::TakesCoins(coins));
    }
    if taken.len() >= 3 {
        notes.push(Note::TakesCards(taken.len()));
    }
    notes
}

/// What the move hands over: the card it gives up, and the table it leaves behind.
fn warnings(mv: &Move, view: &PlayerView) -> Vec<Note> {
    let mut notes = Vec::new();
    if mv.captures.is_empty() {
        if mv.card == Card::SETTEBELLO {
            notes.push(Note::GivesTheSettebello);
        } else if mv.card.suit == Suit::Coins {
            notes.push(Note::GivesACoin);
        } else if scoring::primiera_value(mv.card.rank) >= scoring::primiera_value(Rank::Ace) {
            notes.push(Note::GivesAGoodCard(mv.card.rank));
        }
    }
    let taken: CardSet = mv.captures.iter().collect();
    let mut left: Vec<Card> = view.table.iter().filter(|card| !taken.contains(**card)).copied().collect();
    if mv.captures.is_empty() {
        left.push(mv.card);
    }
    // Nothing is left to answer with once the last card of the round is down, and a
    // table cleared to nothing offers nobody anything.
    if left.is_empty() || view.cards_in_play() <= 1 || view.is_on_last_card() {
        return notes;
    }
    if let Some(rank) = sweeping_rank(&left, view) {
        notes.push(Note::LeavesASweep(rank));
    } else if left.contains(&Card::SETTEBELLO) {
        notes.push(Note::LeavesTheSettebello);
    }
    notes
}

/// The rank that would sweep `table`, if anybody could still be holding one. The lowest
/// such rank, because a table a 2 sweeps is in far more hands than one only a king does.
pub fn sweeping_rank(table: &[Card], view: &PlayerView) -> Option<Rank> {
    Rank::ALL.into_iter().find(|rank| {
        if view.unseen(*rank) == 0 {
            return false;
        }
        let answer = Card::new(*rank, Suit::Cups);
        if !view.configuration.house.sweep_scores(answer) {
            return false;
        }
        rules::capture_options(answer, table, view.configuration.house).iter().any(|option| option.len() == table.len())
    })
}
