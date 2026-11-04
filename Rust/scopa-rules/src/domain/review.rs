//! Reads a record back and judges every move against what the bot would have done from
//! the same chair. It sees only what that seat saw, so it never blames a player for a card
//! they could not have known about.

use std::collections::{BTreeMap, BTreeSet};

use serde::{Deserialize, Serialize};

use crate::domain::bot::{self, Bot, ScoredMove, weight};
use crate::domain::card::{Card, same_cards};
use crate::domain::game_record::GameRecord;
use crate::domain::game_state::GameState;
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::search;
use crate::random::SeededGenerator;
use crate::swift;

/// What a review makes of one move. The praise and the lessons are named in Scopa's own
/// terms, because "blunder" tells a card player nothing and "missed scopa" tells them everything.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Verdict {
    // Praise: the best move there was, and what made it worth noticing.
    /// Swept the table.
    Scopa,
    /// Took the seven of coins.
    Settebello,
    /// The best move, by the bot's reckoning.
    Best,
    /// There was only one legal move, so there is nothing to judge.
    Forced,
    /// Within a card or two of the best, which is close enough not to matter.
    Fine,

    // Lessons, worst first.
    /// A sweep was there and something else was played.
    MissedScopa,
    /// The seven of coins was laid on the table for anybody to take.
    SettebelloGiven,
    /// The seven of coins could have been taken and was left.
    SettebelloMissed,
    /// A card was laid while another card in hand could have taken.
    MissedTake,
    /// A take was made, and a bigger pile was there for the taking.
    WeakTake,
    /// A take was made, of a pile no smaller than the best one but worth less.
    TookTheWrongCards,
    /// Nothing could be taken, and the card laid opened the table to the next player.
    ExposedTable,
    /// Nothing could be taken, the table was left no more open than it had to be, and the
    /// card put down was the wrong one to give up: a coin, or a card the primiera wanted.
    GaveAwayAGoodCard,
}

impl Verdict {
    pub const ALL: [Verdict; 13] = [
        Verdict::Scopa,
        Verdict::Settebello,
        Verdict::Best,
        Verdict::Forced,
        Verdict::Fine,
        Verdict::MissedScopa,
        Verdict::SettebelloGiven,
        Verdict::SettebelloMissed,
        Verdict::MissedTake,
        Verdict::WeakTake,
        Verdict::TookTheWrongCards,
        Verdict::ExposedTable,
        Verdict::GaveAwayAGoodCard,
    ];

    pub fn is_praise(self) -> bool {
        matches!(self, Verdict::Scopa | Verdict::Settebello | Verdict::Best)
    }

    pub fn is_lesson(self) -> bool {
        matches!(
            self,
            Verdict::MissedScopa
                | Verdict::SettebelloGiven
                | Verdict::SettebelloMissed
                | Verdict::MissedTake
                | Verdict::WeakTake
                | Verdict::TookTheWrongCards
                | Verdict::ExposedTable
                | Verdict::GaveAwayAGoodCard
        )
    }
}

/// One move, judged. `view` is what the seat could see when it played, so the judgement
/// only ever uses what the player knew.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct MoveReview {
    /// Position in the game, counting every seat's moves from zero.
    pub id: usize,
    /// Which deal of the deck, counting from one.
    pub round: usize,
    pub seat: usize,
    pub view: PlayerView,
    pub r#move: Move,
    /// The move the bot would have made. Equal to `move` when the move was the best.
    pub best: Move,
    /// How far short of the best this move fell, in the bot's units. Zero for the best.
    pub gap: i32,
    pub verdict: Verdict,
}

impl MoveReview {
    pub fn sweeps(&self) -> bool {
        self.view.is_scopa(self.r#move.card, &self.r#move.captures)
    }
}

/// Every move of a game, judged from the seat that made it.
#[derive(Clone, Debug, PartialEq, Eq, Default)]
pub struct GameReview {
    pub moves: Vec<MoveReview>,
    /// How many of the record's moves this has read, judged or skipped. Where a review of
    /// the same game a round later picks up.
    pub(crate) read: usize,
    /// The seats judged, None for all of them.
    pub(crate) seats: Option<BTreeSet<usize>>,
    /// The game's first deck, which tells this game from the next one at the same table.
    pub(crate) deal: Option<Vec<Card>>,
}

/// One seat's game, summed up.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Summary {
    /// How close, on average, the seat's moves came to the bot's, from 0 to 100. Forced
    /// moves are left out. Near misses cost a little, so a game with no lessons in it still
    /// reads under 100.
    pub accuracy: i32,
    pub counts: BTreeMap<Verdict, usize>,
    /// The moves worth going back to: every lesson, biggest first.
    pub lessons: Vec<MoveReview>,
    /// The moves worth a nod: sweeps and the seven, in the order they came.
    pub highlights: Vec<MoveReview>,
}

impl Summary {
    pub fn praise_count(&self) -> usize {
        self.counts.iter().filter(|(verdict, _)| verdict.is_praise()).map(|(_, count)| count).sum()
    }

    pub fn lesson_count(&self) -> usize {
        self.counts.iter().filter(|(verdict, _)| verdict.is_lesson()).map(|(_, count)| count).sum()
    }
}

impl GameReview {
    pub fn moves_for_seat(&self, seat: usize) -> Vec<&MoveReview> {
        self.moves.iter().filter(|review| review.seat == seat).collect()
    }

    /// How many of the record's moves this has read.
    pub fn read(&self) -> usize {
        self.read
    }

    /// Whether this is the review of an earlier point in the same game, from the same seats.
    /// A campaign retry deals the same deck, so the moves are compared as well.
    fn leads_into(
        &self,
        steps: &[(GameState, Move)],
        seats: &Option<BTreeSet<usize>>,
        deal: &Option<Vec<Card>>,
    ) -> bool {
        &self.seats == seats
            && &self.deal == deal
            && self.read <= steps.len()
            && self.moves.iter().all(|review| steps.get(review.id).is_some_and(|step| step.1 == review.r#move))
    }

    /// One seat's game summed up, or one round of it when `round` is given.
    ///
    /// Which one is asked for matters. A whole game averages a mistake across fifty-odd
    /// judged moves and the number stops moving; a single round spreads the same play back
    /// out, so a panel headed "Round 3" should ask for round 3.
    pub fn summary(&self, seat: usize, round: Option<usize>) -> Summary {
        let mine: Vec<&MoveReview> = self
            .moves_for_seat(seat)
            .into_iter()
            .filter(|review| round.is_none_or(|round| review.round == round))
            .collect();
        let judged: Vec<&&MoveReview> = mine.iter().filter(|review| review.verdict != Verdict::Forced).collect();
        let accuracy = if judged.is_empty() {
            100
        } else {
            let total = judged
                .iter()
                .fold(0.0, |total, review| total + swift::max_f64(0.0, 1.0 - f64::from(review.gap) / ACCURACY_SCALE));
            (total / judged.len() as f64 * 100.0).round() as i32
        };
        let mut counts = BTreeMap::new();
        for review in &mine {
            *counts.entry(review.verdict).or_insert(0) += 1;
        }
        let mut lessons: Vec<MoveReview> =
            mine.iter().filter(|review| review.verdict.is_lesson()).map(|review| (*review).clone()).collect();
        lessons.sort_by_key(|review| std::cmp::Reverse(review.gap));
        let highlights = mine
            .iter()
            .filter(|review| matches!(review.verdict, Verdict::Scopa | Verdict::Settebello))
            .map(|review| (*review).clone())
            .collect();
        Summary { accuracy, counts, lessons, highlights }
    }
}

/// A gap this small is the difference between two cards of the same suit, not a mistake.
pub(crate) const FINE_GAP: i32 = 12;
/// A missed scopa costs at least this much, and counts as an accuracy of zero for the move.
const ACCURACY_SCALE: f64 = weight::SCOPA as f64;
/// A lesson the search reckons cost less than this much of a point is not a lesson: half
/// of one of the four points on offer.
const FORGIVEN: f64 = 0.5;

/// Judges the moves of `seats`, or of every seat when None. Given the review of an earlier
/// round of the same game, keeps what it judged and reads on from there.
pub fn review(record: &GameRecord, seats: Option<&BTreeSet<usize>>, earlier: Option<&GameReview>) -> GameReview {
    review_until(record, seats, earlier, &|| false)
}

/// The same, stopping as soon as `cancelled` says so, with the part read so far: Swift's
/// `Task.isCancelled`.
pub fn review_until(
    record: &GameRecord,
    seats: Option<&BTreeSet<usize>>,
    earlier: Option<&GameReview>,
    cancelled: &dyn Fn() -> bool,
) -> GameReview {
    let bot = Bot::default();
    let steps = record.replay().steps;
    let deal = record.rounds.first().map(|round| round.deck.clone());
    let seats = seats.cloned();
    let kept = earlier.filter(|earlier| earlier.leads_into(&steps, &seats, &deal));
    let mut moves = kept.map(|kept| kept.moves.clone()).unwrap_or_default();
    let mut read = kept.map_or(0, |kept| kept.read);
    let signature = record.signature();
    while read < steps.len() && !cancelled() {
        let (state, mv) = &steps[read];
        if seats.as_ref().is_none_or(|seats| seats.contains(&mv.seat)) {
            let view = state.view(mv.seat);
            let judged = judge(mv, view, read, state.round_number, &bot);
            moves.push(second_look(judged, signature));
        }
        read += 1;
    }
    GameReview { moves, read, seats, deal }
}

/// Every telling-off, put to the hard bot before it is shown to anybody.
///
/// The verdicts come from the normal bot's one-move weighing, which a search that plays
/// the round out beats three games in four. So a move it calls a mistake is priced again
/// by the search, and a move that costs next to nothing in points keeps its place. Seeded
/// from the game itself, so the same game reviewed twice reads the same way.
fn second_look(review: MoveReview, signature: u64) -> MoveReview {
    if !review.verdict.is_lesson() {
        return review;
    }
    let mut rng = SeededGenerator::new(signature.wrapping_add(review.id as u64));
    let Some(opinions) = search::opinions(&review.view, &mut rng) else { return review };
    let Some(best) = swift::max_by(opinions.iter().map(|(_, value)| *value), |a, b| a < b) else { return review };
    let played = opinions
        .iter()
        .find(|(candidate, _)| {
            candidate.card == review.r#move.card && same_cards(&candidate.captures, &review.r#move.captures)
        })
        .map(|(_, value)| *value);
    let Some(played) = played.filter(|played| best - played < FORGIVEN) else { return review };
    // Not the best move, not a mistake either, which is what `fine` is for. The gap is
    // priced from the search's own answer: a move level with the best costs nothing.
    let priced = ((best - played) / FORGIVEN * f64::from(FINE_GAP)).round() as i32;
    MoveReview { best: review.r#move.clone(), gap: priced.clamp(0, FINE_GAP), verdict: Verdict::Fine, ..review }
}

/// One move judged against `bot` from the seat's own view, before any second look.
pub fn judge(mv: &Move, view: PlayerView, ordinal: usize, round: usize, bot: &Bot) -> MoveReview {
    let options = bot.evaluate(&view);
    // The same take in a different order is the same move.
    let chosen = options
        .iter()
        .find(|option| option.r#move.card == mv.card && same_cards(&option.r#move.captures, &mv.captures))
        .map(|option| option.score)
        .or_else(|| options.iter().map(|option| option.score).min())
        .unwrap_or(0);
    let top = swift::max_by(options.iter(), |a, b| a.score < b.score);
    // Among equals the bot picks at random, so the player's own move stands for all of them.
    let best = match top {
        Some(top) if top.score != chosen => top.r#move.clone(),
        _ => mv.clone(),
    };
    let gap = (top.map_or(chosen, |top| top.score) - chosen).max(0);
    let verdict = verdict(mv, &best, gap, &options, &view);
    MoveReview { id: ordinal, round, seat: mv.seat, view, r#move: mv.clone(), best, gap, verdict }
}

fn verdict(mv: &Move, best: &Move, gap: i32, options: &[ScoredMove], view: &PlayerView) -> Verdict {
    if options.len() <= 1 {
        return Verdict::Forced;
    }
    if gap == 0 {
        if view.is_scopa(mv.card, &mv.captures) {
            return Verdict::Scopa;
        }
        if (mv.card == Card::SETTEBELLO || mv.captures.contains(&Card::SETTEBELLO)) && !mv.captures.is_empty() {
            return Verdict::Settebello;
        }
        return Verdict::Best;
    }
    if gap <= FINE_GAP {
        return Verdict::Fine;
    }

    let could_sweep = options.iter().any(|option| view.is_scopa(option.r#move.card, &option.r#move.captures));
    if could_sweep && !view.is_scopa(mv.card, &mv.captures) {
        return Verdict::MissedScopa;
    }
    if mv.captures.is_empty() && mv.card == Card::SETTEBELLO {
        return Verdict::SettebelloGiven;
    }
    let could_take_seven = options.iter().any(|option| option.r#move.captures.contains(&Card::SETTEBELLO));
    if could_take_seven && !mv.captures.contains(&Card::SETTEBELLO) {
        return Verdict::SettebelloMissed;
    }
    if mv.captures.is_empty() && !best.captures.is_empty() {
        return Verdict::MissedTake;
    }
    // A take, but not the best one. Which lesson it is turns on what the two piles actually
    // differ in: "you took the smaller pile" is nonsense when both piles were two cards.
    if !mv.captures.is_empty() {
        return if best.captures.len() > mv.captures.len() { Verdict::WeakTake } else { Verdict::TookTheWrongCards };
    }
    // Both were lays, and laying costs two separate things: what the table is left
    // offering, and the card handed over. Whichever was the bigger part is the lesson.
    let mine = bot::lay_cost(mv.card, view);
    let better = bot::lay_cost(best.card, view);
    if mine.exposure - better.exposure >= mine.card - better.card {
        Verdict::ExposedTable
    } else {
        Verdict::GaveAwayAGoodCard
    }
}
