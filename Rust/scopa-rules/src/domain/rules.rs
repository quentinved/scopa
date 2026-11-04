//! Scopa's rules, classic and house, as pure functions over `GameState`.

use crate::domain::card::{Card, CardSet, Rank};
use crate::domain::cirulla;
use crate::domain::deck;
use crate::domain::game_state::{GameState, Phase, Round};
use crate::domain::house_rule::{HouseRule, HouseRules};
use crate::domain::moves::{GameEvent, Move, MoveError};
use crate::domain::player::GameConfiguration;
use crate::domain::scoring;
use crate::random::RandomNumberGenerator;

// MARK: Captures

/// Every legal set of table cards `card` may take. Empty means the card must be laid down.
/// A single card of equal rank takes priority over any sum of smaller cards; under asso
/// piglia tutto an ace takes the lot. Cirulla has rules of its own, and they govern.
pub fn capture_options(card: Card, table: &[Card], house: HouseRules) -> Vec<Vec<Card>> {
    if house.contains(HouseRule::Cirulla) {
        return cirulla::capture_options(card, table);
    }
    if house.contains(HouseRule::AssoPigliaTutto) && card.rank == Rank::Ace && !table.is_empty() {
        return vec![table.to_vec()];
    }
    let singles: Vec<Vec<Card>> =
        table.iter().filter(|other| other.rank == card.rank).map(|other| vec![*other]).collect();
    if !singles.is_empty() {
        return singles;
    }
    let smaller: Vec<Card> = table.iter().filter(|other| other.rank < card.rank).copied().collect();
    subsets(&smaller, card.rank.value())
}

/// All subsets of `cards` whose ranks add up to `target`. Depth-first, cut once the sum
/// is reached and once the remaining cards cannot reach it.
pub(crate) fn subsets(cards: &[Card], target: i32) -> Vec<Vec<Card>> {
    if cards.is_empty() || target <= 0 {
        return Vec::new();
    }
    let mut reachable = vec![0; cards.len() + 1];
    for index in (0..cards.len()).rev() {
        reachable[index] = reachable[index + 1] + cards[index].rank.value();
    }

    struct Walk<'a> {
        cards: &'a [Card],
        target: i32,
        reachable: Vec<i32>,
        current: Vec<Card>,
        result: Vec<Vec<Card>>,
    }
    impl Walk<'_> {
        fn walk(&mut self, index: usize, sum: i32) {
            // Ranks are all positive, so no superset of a finished subset can also match.
            if sum == self.target {
                self.result.push(self.current.clone());
                return;
            }
            if index >= self.cards.len() || sum >= self.target || sum + self.reachable[index] < self.target {
                return;
            }
            self.current.push(self.cards[index]);
            self.walk(index + 1, sum + self.cards[index].rank.value());
            self.current.pop();
            self.walk(index + 1, sum);
        }
    }
    let mut walk = Walk { cards, target, reachable, current: Vec::with_capacity(cards.len()), result: Vec::new() };
    walk.walk(0, 0);
    walk.result
}

// MARK: Validation

pub fn validate(mv: &Move, state: &GameState) -> Result<(), MoveError> {
    let round = match (&state.phase, &state.round) {
        (Phase::Playing, Some(round)) => round,
        _ => return Err(MoveError::NotPlaying),
    };
    if round.turn_seat != mv.seat {
        return Err(MoveError::NotYourTurn { expected_seat: round.turn_seat });
    }
    if !round.hands[mv.seat].contains(&mv.card) {
        return Err(MoveError::CardNotInHand);
    }

    let taken: CardSet = mv.captures.iter().collect();
    let table: CardSet = round.table.iter().collect();
    if taken.len() != mv.captures.len() || !taken.is_subset(table) {
        return Err(MoveError::CaptureNotOnTable);
    }

    let options = capture_options(mv.card, &round.table, state.configuration.house);
    if taken.is_empty() {
        if !options.is_empty() {
            return Err(MoveError::CaptureIsMandatory);
        }
    } else if !options.iter().any(|option| option.iter().collect::<CardSet>() == taken) {
        return Err(MoveError::InvalidCapture);
    }
    Ok(())
}

// MARK: Transitions

/// Shuffles and deals a new round.
pub fn start_round(state: &GameState, rng: &mut impl RandomNumberGenerator) -> (GameState, Vec<GameEvent>) {
    deal(&shuffled_deck(Some(&state.configuration), rng), state)
}

/// A shuffled deck, reshuffled while three or more kings would land on the table, under
/// asso piglia tutto any ace, and at Cirulla two aces.
pub fn shuffled_deck(config: Option<&GameConfiguration>, rng: &mut impl RandomNumberGenerator) -> Vec<Card> {
    let table_size = config.map_or(4, GameConfiguration::table_size);
    let house = config.map_or(HouseRules::NONE, |config| config.house);
    loop {
        let deck = deck::shuffled(rng);
        let table = &deck[deck.len() - table_size..];
        let kings = table.iter().filter(|card| card.rank == Rank::King).count();
        let ace_up = house.contains(HouseRule::AssoPigliaTutto) && table.iter().any(|card| card.rank == Rank::Ace);
        let misdeal = house.contains(HouseRule::Cirulla) && cirulla::misdeals(table);
        if kings < 3 && !ace_up && !misdeal {
            return deck;
        }
    }
}

/// Deals a round from a deck already in order: the table from the top, then the hands.
/// Pure, so a recorded deck deals the same round again for a replay.
pub fn deal(deck: &[Card], state: &GameState) -> (GameState, Vec<GameEvent>) {
    let mut state = state.clone();
    let config = &state.configuration;
    let split = deck.len().saturating_sub(config.table_size());
    let mut round = Round {
        stock: deck[..split].to_vec(),
        table: deck[split..].to_vec(),
        hands: vec![Vec::new(); config.seat_count()],
        captures: vec![Vec::new(); config.side_count()],
        scope: vec![0; config.side_count()],
        turn_seat: config.next_seat(state.dealer_seat),
        last_capture_side: None,
    };
    deal_hands(&mut round, config);
    let mut events = vec![GameEvent::Dealt];
    events.extend(cirulla::declarations(&mut round, Some(state.dealer_seat), config));

    state.round = Some(round);
    state.phase = Phase::Playing;
    state.round_number += 1;
    (state, events)
}

/// Each seat's next hand off the end of the stock, seat 0 first.
pub fn deal_hands(round: &mut Round, config: &GameConfiguration) {
    for seat in 0..config.seat_count() {
        let split = round.stock.len().saturating_sub(config.hand_size());
        round.hands[seat] = round.stock.split_off(split);
    }
}

/// Applies a validated move and moves the game forward: deals the next hand, ends the round, or ends the game.
pub fn apply(mv: &Move, state: &GameState) -> Result<(GameState, Vec<GameEvent>), MoveError> {
    validate(mv, state)?;
    Ok(apply_legal(mv, state))
}

/// The same without validation, for a search whose moves came from `capture_options` a
/// line earlier. Anything from a person or off the wire goes through `apply`.
pub(crate) fn apply_legal(mv: &Move, state: &GameState) -> (GameState, Vec<GameEvent>) {
    let mut state = state.clone();
    let mut round = state.round.take().expect("a move is only applied to a round in play");
    let config = state.configuration.clone();
    let is_last_card = round.is_on_last_card();
    let mut events = vec![GameEvent::Played { seat: mv.seat, card: mv.card }];

    round.hands[mv.seat].retain(|card| *card != mv.card);
    if mv.captures.is_empty() {
        round.table.push(mv.card);
    } else {
        let sweeps = !is_last_card && config.house.sweep_scores(mv.card);
        events.extend(capture(mv, &mut round, config.side_of_seat(mv.seat), sweeps));
    }
    round.turn_seat = config.next_seat(mv.seat);

    if round.hands_are_empty() {
        if round.stock.is_empty() {
            return finish_round(state, round, events);
        }
        deal_hands(&mut round, &config);
        events.push(GameEvent::Dealt);
        events.extend(cirulla::declarations(&mut round, None, &config));
    }

    state.round = Some(round);
    (state, events)
}

/// Moves the taken cards and the played card to `side`'s pile. Clearing the table
/// scores a scopa when `sweeps`: never on the last card of the round.
fn capture(mv: &Move, round: &mut Round, side: usize, sweeps: bool) -> Vec<GameEvent> {
    let taken: CardSet = mv.captures.iter().collect();
    round.table.retain(|card| !taken.contains(*card));
    round.captures[side].extend_from_slice(&mv.captures);
    round.captures[side].push(mv.card);
    round.last_capture_side = Some(side);
    let mut events = vec![GameEvent::Captured { seat: mv.seat, cards: mv.captures.clone() }];
    if round.table.is_empty() && sweeps {
        round.scope[side] += 1;
        events.push(GameEvent::Scopa { seat: mv.seat });
    }
    events
}

/// Sweeps the leftovers to whoever took last, scores the round, and ends the game when a
/// side is home.
pub fn finish_round(mut state: GameState, mut round: Round, mut events: Vec<GameEvent>) -> (GameState, Vec<GameEvent>) {
    if let Some(side) = round.last_capture_side.filter(|_| !round.table.is_empty()) {
        let leftovers = std::mem::take(&mut round.table);
        round.captures[side].extend_from_slice(&leftovers);
        events.push(GameEvent::LeftoverSwept { side, cards: leftovers });
    }

    let config = state.configuration.clone();
    let score = scoring::score(&round.captures, &round.scope, config.primiera, config.ties, config.house);
    for (side, points) in state.scores.iter_mut().enumerate() {
        *points += score.points[side];
    }
    state.round = Some(round);
    state.dealer_seat = config.next_seat(state.dealer_seat);
    events.push(GameEvent::RoundEnded(score.clone()));

    if let Some(winner) = winner(&state) {
        state.phase = Phase::Finished { winner_side: winner };
        events.push(GameEvent::GameEnded { winner_side: winner });
    } else {
        state.phase = Phase::RoundOver(score);
    }
    (state, events)
}

/// The side that reached the target with a strict lead, if any.
pub fn winner(state: &GameState) -> Option<usize> {
    if !state.scores.iter().any(|score| *score >= state.configuration.target_score) {
        return None;
    }
    scoring::unique_max(&state.scores)
}
