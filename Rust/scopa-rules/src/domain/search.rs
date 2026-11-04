//! The hard bot's engine. The other hands are hidden, so it samples ways of dealing the
//! unseen cards (worlds), plays each to the end of the round with every seat maximising
//! its own points, and picks the move that averages best. In the last hand of a round for
//! two there is one world, and the search is exact. Face up, only the stock is guessed.
//!
//! Swift adds its values up in `SIMD4<Double>`, lane by lane; `[f64; 4]` here, in the same
//! order, so the averages come out to the same bits.

use crate::domain::card::{Card, CardSet, Rank, Suit};
use crate::domain::deck;
use crate::domain::game_state::{GameState, Phase, Round};
use crate::domain::house_rule::{HouseRule, HouseRules};
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::rules;
use crate::domain::scoring;
use crate::domain::table_rules::PrimieraRule;
use crate::random::RandomNumberGenerator;
use crate::swift::{max_f64, min_f64};

type Lanes = [f64; 4];

fn add(a: Lanes, b: Lanes) -> Lanes {
    [a[0] + b[0], a[1] + b[1], a[2] + b[2], a[3] + b[3]]
}

/// How much thinking one move gets. Sized for a phone answering inside the bot's pause.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Effort {
    /// How many cards deep each world is played.
    pub depth: i64,
    /// A hard stop on nodes. Past it the rest of the line is estimated.
    pub nodes: i64,
}

// MARK: Choosing

/// The move to play, or None when the caller should fall back to weighing the table.
pub fn choose(view: &PlayerView, rng: &mut impl RandomNumberGenerator) -> Option<Move> {
    if !view.is_my_turn() || view.hand.is_empty() {
        return None;
    }
    let opinions = opinions(view, rng)?;
    if opinions.len() <= 1 {
        return opinions.into_iter().next().map(|(chosen, _)| chosen);
    }
    // Worlds are sampled, so moves within a rounding error are treated as level and chosen between at random.
    let best = crate::swift::max_by(opinions.iter().map(|(_, value)| *value), |a, b| a < b)?;
    let level: Vec<&(Move, f64)> = opinions.iter().filter(|(_, value)| *value > best - 1e-9).collect();
    rng.random_element(&level).map(|(chosen, _)| chosen.clone())
}

/// What every legal move is worth to this seat, in points, averaged over the sampled
/// worlds. None when the deck cannot be counted from this view (a view from a build
/// that did not carry the piles).
pub fn opinions(view: &PlayerView, rng: &mut impl RandomNumberGenerator) -> Option<Vec<(Move, f64)>> {
    let candidates = moves(view.seat, &view.hand, &view.table, view.configuration.house);
    if candidates.is_empty() {
        return None;
    }
    if candidates.len() == 1 {
        return Some(vec![(candidates[0].clone(), 0.0)]);
    }
    let worlds = worlds(view, rng);
    if worlds.is_empty() {
        return None;
    }

    let effort = effort(view, worlds.len(), candidates.len());
    let side = view.my_side();
    let sides = view.configuration.side_count();
    let mut totals = vec![0.0; candidates.len()];
    for world in &worlds {
        for (index, candidate) in candidates.iter().enumerate() {
            let mut budget = effort.nodes;
            let (next, _) = rules::apply_legal(candidate, world);
            let value = value(&next, effort.depth - 1, &mut budget);
            totals[index] += margin(value, side, sides);
        }
    }
    let count = worlds.len() as f64;
    Some(candidates.into_iter().zip(totals).map(|(candidate, total)| (candidate, total / count)).collect())
}

/// Deeper the less is left to guess about, which is where the round is decided and
/// where the tree is small. Tuned so the worst case stays inside the bot's pause.
pub fn effort(view: &PlayerView, worlds: usize, candidates: usize) -> Effort {
    let left = (view.stock_count + view.cards_in_play()) as i64;
    // One world means nothing is guessed: play every remaining card.
    if worlds == 1 {
        return Effort { depth: left, nodes: 30_000 };
    }
    if left <= 6 {
        return Effort { depth: left, nodes: 3_000 };
    }
    // Ten cards in hand is ten times the moves to weigh: the same thinking in all, spread thinner.
    if view.configuration.hand_size() > 3 {
        let share = SCOPONE_NODES / ((worlds * candidates) as i64).max(1);
        return Effort { depth: 4, nodes: share.max(100) };
    }
    if view.configuration.seat_count() <= 2 {
        return Effort { depth: 6, nodes: 2_000 };
    }
    Effort { depth: 5, nodes: 1_500 }
}

/// What one scopone move may cost in all, about what a classic table for four spends.
const SCOPONE_NODES: i64 = 40_000;

// MARK: Worlds

/// How many ways of dealing the unseen cards to try.
pub fn world_count(view: &PlayerView) -> usize {
    let hidden = view.opponents.iter().filter(|opponent| opponent.cards_in_hand > 0 && opponent.hand.is_none()).count();
    // Empty stock and one hidden hand: that hand is the unseen cards, so one world is exact.
    // Face up there is none, and only the stock's order is ever guessed.
    if view.stock_count == 0 && hidden <= 1 {
        return 1;
    }
    if view.configuration.hand_size() > 3 {
        return 8;
    }
    if view.configuration.seat_count() <= 2 { 16 } else { 12 }
}

/// The unseen cards dealt out, `world_count` ways, as full game states. Empty when the
/// view's piles do not account for the deck.
pub fn worlds(view: &PlayerView, rng: &mut impl RandomNumberGenerator) -> Vec<GameState> {
    let Some(hidden) = hidden_cards(view) else { return Vec::new() };
    (0..world_count(view)).map(|_| world(view, rng.shuffled(&hidden.pool), &hidden)).collect()
}

struct Hidden {
    pool: Vec<Card>,
    hand_counts: Vec<usize>,
    /// Indexed by seat: the hands dealt face up.
    shown: Vec<Option<Vec<Card>>>,
}

/// The cards this seat cannot see, how many each hidden hand holds, and the hands dealt
/// face up, or None when the counts do not add up.
fn hidden_cards(view: &PlayerView) -> Option<Hidden> {
    let config = &view.configuration;
    if view.captured_by_side.len() != config.side_count() {
        return None;
    }
    let mut seen: CardSet = view.hand.iter().collect();
    seen.extend(view.table.iter().copied());
    for pile in &view.captured_by_side {
        seen.extend(pile.iter().copied());
    }
    let mut shown: Vec<Option<Vec<Card>>> = vec![None; config.seat_count()];
    for opponent in view.opponents.iter().filter(|opponent| opponent.seat < config.seat_count()) {
        let Some(hand) = &opponent.hand else { continue };
        shown[opponent.seat] = Some(hand.clone());
        seen.extend(hand.iter().copied());
    }
    let pool: Vec<Card> = deck::STANDARD.iter().filter(|card| !seen.contains(**card)).copied().collect();

    let mut hand_counts = vec![0; config.seat_count()];
    hand_counts[view.seat] = view.hand.len();
    for opponent in view.opponents.iter().filter(|opponent| opponent.seat < config.seat_count()) {
        if shown[opponent.seat].is_none() {
            hand_counts[opponent.seat] = opponent.cards_in_hand;
        }
    }
    let dealt: usize =
        hand_counts.iter().enumerate().filter(|(seat, _)| *seat != view.seat).map(|(_, count)| count).sum();
    if pool.len() != dealt + view.stock_count {
        return None;
    }
    Some(Hidden { pool, hand_counts, shown })
}

/// One game consistent with the view: `cards` dealt into the hidden hands, the rest as
/// stock, and any hand already face up as it is.
fn world(view: &PlayerView, mut cards: Vec<Card>, hidden: &Hidden) -> GameState {
    let config = &view.configuration;
    let mut hands = vec![Vec::new(); config.seat_count()];
    hands[view.seat] = view.hand.clone();
    for seat in (0..config.seat_count()).filter(|seat| *seat != view.seat) {
        if let Some(hand) = &hidden.shown[seat] {
            hands[seat] = hand.clone();
            continue;
        }
        let split = cards.len().saturating_sub(hidden.hand_counts[seat]);
        hands[seat] = cards.split_off(split);
    }
    let mut state = GameState::new(config.clone(), 0);
    state.scores = view.scores.clone();
    state.round_number = view.round_number;
    state.phase = Phase::Playing;
    state.round = Some(Round {
        stock: cards,
        table: view.table.clone(),
        hands,
        captures: view.captured_by_side.clone(),
        scope: view.scope.clone(),
        turn_seat: view.seat,
        last_capture_side: view.last_capture_side,
    });
    state
}

// MARK: The tree

/// What the game is worth to each side from here, in points. Every seat plays for
/// itself against the best of the others, which is minimax for two and each-for-itself for four.
pub(crate) fn value(state: &GameState, depth: i64, budget: &mut i64) -> Lanes {
    let round = match (&state.phase, &state.round) {
        (Phase::Playing, Some(round)) => round,
        _ => return settled(state),
    };
    if depth <= 0 || *budget <= 0 {
        return estimate(state, round);
    }
    *budget -= 1;

    let seat = round.turn_seat;
    let side = state.configuration.side_of_seat(seat);
    let sides = state.configuration.side_count();
    let mut best: Option<Lanes> = None;
    let mut best_margin = f64::NEG_INFINITY;
    for candidate in moves(seat, &round.hands[seat], &round.table, state.configuration.house) {
        let (next, _) = rules::apply_legal(&candidate, state);
        let value = value(&next, depth - 1, budget);
        let margin = margin(value, side, sides);
        if margin > best_margin {
            best_margin = margin;
            best = Some(value);
        }
    }
    best.unwrap_or_else(|| estimate(state, round))
}

/// A round played out and scored.
fn settled(state: &GameState) -> Lanes {
    let mut value = [0.0; 4];
    for (side, score) in state.scores.iter().enumerate().take(4) {
        value[side] = f64::from(*score);
    }
    value
}

/// A round stopped part-way: the score so far, plus the odds of each of the four points from the piles.
pub(crate) fn estimate(state: &GameState, round: &Round) -> Lanes {
    let config = &state.configuration;
    let sides = config.side_count();
    let mut value = settled(state);
    for (lane, scope) in value.iter_mut().zip(&round.scope).take(sides.min(4)) {
        *lane += f64::from(*scope);
    }

    // What is left to win in a category is the whole of it less what is already in a pile.
    let piles = &round.captures;
    let cards: Vec<i64> = piles.iter().map(|pile| pile.len() as i64).collect();
    value = add(value, odds(&cards, deck::STANDARD.len() as i64 - cards.iter().sum::<i64>(), sides));
    let coins: Vec<i64> =
        piles.iter().map(|pile| pile.iter().filter(|card| card.suit == Suit::Coins).count() as i64).collect();
    value = add(value, odds(&coins, Rank::ALL.len() as i64 - coins.iter().sum::<i64>(), sides));
    value = add(value, holder_odds(Card::SETTEBELLO, piles, sides));
    value = add(value, primiera_odds(piles, config.primiera, sides));
    if config.house.contains(HouseRule::ReBello) {
        value = add(value, holder_odds(Card::RE_BELLO, piles, sides));
    }
    // A napola already in a pile is as good as scored; one still to be made is not guessed at.
    if config.house.contains(HouseRule::Napola) {
        for side in 0..sides.min(4) {
            value[side] += f64::from(scoring::napola(&piles[side]));
        }
    }
    value
}

/// A one-card point, the settebello or the re bello: whole to whoever holds it, otherwise split evenly.
fn holder_odds(card: Card, piles: &[Vec<Card>], sides: usize) -> Lanes {
    let mut out = [0.0; 4];
    match piles.iter().position(|pile| pile.contains(&card)) {
        Some(holder) if holder < 4 => out[holder] = 1.0,
        _ => {
            for lane in out.iter_mut().take(sides.min(4)) {
                *lane = 1.0 / sides as f64;
            }
        }
    }
    out
}

fn primiera_odds(piles: &[Vec<Card>], rule: PrimieraRule, sides: usize) -> Lanes {
    match rule {
        PrimieraRule::MostSevens => {
            let sevens: Vec<i64> =
                piles.iter().map(|pile| pile.iter().filter(|card| card.rank == Rank::Seven).count() as i64).collect();
            odds(&sevens, Suit::ALL.len() as i64 - sevens.iter().sum::<i64>(), sides)
        }
        PrimieraRule::Classic => {
            // A seven is worth 21, so a lead of one seven's worth is treated as settled.
            let totals: Vec<i64> = piles.iter().map(|pile| i64::from(scoring::primiera(pile))).collect();
            odds(&totals, i64::from(scoring::primiera_value(Rank::Seven)), sides)
        }
    }
}

/// How likely each side is to end up ahead in one category: 0.5 when level, certain
/// once the lead exceeds everything still to be won.
fn odds(values: &[i64], left: i64, sides: usize) -> Lanes {
    let mut out = [0.0; 4];
    for side in 0..sides.min(4) {
        let best_other = (0..values.len()).filter(|other| *other != side).map(|other| values[other]).max().unwrap_or(0);
        let lead = (values[side] - best_other) as f64 / left.max(1) as f64;
        out[side] = min_f64(max_f64(0.5 + lead / 2.0, 0.0), 1.0);
    }
    out
}

/// One side's points against the best anybody else has.
fn margin(value: Lanes, side: usize, sides: usize) -> f64 {
    let mut best_other = f64::NEG_INFINITY;
    for (other, lane) in value.iter().enumerate().take(sides.min(4)) {
        if other != side {
            best_other = max_f64(best_other, *lane);
        }
    }
    value[side] - if best_other.is_finite() { best_other } else { 0.0 }
}

// MARK: Moves

/// Every legal move from one hand over one table. A card that can take must take.
pub fn moves(seat: usize, hand: &[Card], table: &[Card], house: HouseRules) -> Vec<Move> {
    let mut out = Vec::new();
    for card in hand {
        let options = rules::capture_options(*card, table, house);
        if options.is_empty() {
            out.push(Move::lay(seat, *card));
        } else {
            out.extend(options.into_iter().map(|option| Move::take(seat, *card, option)));
        }
    }
    out
}
