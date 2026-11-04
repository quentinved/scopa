use std::sync::Arc;

use serde::{Deserialize, Deserializer, Serialize};

use crate::domain::card::{Card, Rank, Suit};
use crate::domain::cirulla;
use crate::domain::deck;
use crate::domain::game_state::{GameState, Phase};
use crate::domain::house_rule::HouseRule;
use crate::domain::player::{GameConfiguration, Player};
use crate::domain::rules;

/// Another seat, as this one sees it.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Opponent {
    pub seat: usize,
    pub player: Player,
    pub cards_in_hand: usize,
    /// The cards themselves, at a table dealt with every hand face up. None wherever hands
    /// are hidden, and then left off the wire.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub hand: Option<Vec<Card>>,
}

/// What one seat is allowed to see. Other hands are reduced to counts.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlayerView {
    pub seat: usize,
    pub hand: Vec<Card>,
    pub table: Vec<Card>,
    pub opponents: Vec<Opponent>,
    pub stock_count: usize,
    pub capture_counts: Vec<usize>,
    /// This seat's own pile. Captures happen face up, so this is public information.
    pub captures: Vec<Card>,
    /// Every side's pile, indexed by side. Also public, and what lets a bot count the deck.
    pub captured_by_side: Vec<Vec<Card>>,
    /// Who took the last cards, and so sweeps whatever is left at the end of the round.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub last_capture_side: Option<usize>,
    pub scope: Vec<i32>,
    pub scores: Vec<i32>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub turn_seat: Option<usize>,
    pub phase: Phase,
    /// Which deal of the deck this is, counting from one.
    pub round_number: usize,
    pub configuration: Arc<GameConfiguration>,
}

/// Decoded by hand in Swift: a view from a build that did not carry the piles still reads,
/// with empty ones.
impl<'de> Deserialize<'de> for PlayerView {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        #[derive(Deserialize)]
        #[serde(rename_all = "camelCase")]
        struct Wire {
            seat: usize,
            hand: Vec<Card>,
            table: Vec<Card>,
            opponents: Vec<Opponent>,
            stock_count: usize,
            capture_counts: Vec<usize>,
            #[serde(default, deserialize_with = "crate::wire::null_default")]
            captures: Vec<Card>,
            #[serde(default, deserialize_with = "crate::wire::null_default")]
            captured_by_side: Vec<Vec<Card>>,
            #[serde(default)]
            last_capture_side: Option<usize>,
            scope: Vec<i32>,
            scores: Vec<i32>,
            #[serde(default)]
            turn_seat: Option<usize>,
            phase: Phase,
            round_number: usize,
            configuration: Arc<GameConfiguration>,
        }
        let wire = Wire::deserialize(deserializer)?;
        Ok(PlayerView {
            seat: wire.seat,
            hand: wire.hand,
            table: wire.table,
            opponents: wire.opponents,
            stock_count: wire.stock_count,
            capture_counts: wire.capture_counts,
            captures: wire.captures,
            captured_by_side: wire.captured_by_side,
            last_capture_side: wire.last_capture_side,
            scope: wire.scope,
            scores: wire.scores,
            turn_seat: wire.turn_seat,
            phase: wire.phase,
            round_number: wire.round_number,
            configuration: wire.configuration,
        })
    }
}

impl PlayerView {
    pub fn is_my_turn(&self) -> bool {
        self.turn_seat == Some(self.seat)
    }

    pub fn is_finished(&self) -> bool {
        matches!(self.phase, Phase::Finished { .. })
    }

    pub fn my_side(&self) -> usize {
        self.configuration.side_of_seat(self.seat)
    }

    /// Cards still held by everyone, including this seat.
    pub fn cards_in_play(&self) -> usize {
        self.hand.len() + self.opponents.iter().map(|opponent| opponent.cards_in_hand).sum::<usize>()
    }

    /// The card about to be played is the last of the round, so clearing the table scores no scopa.
    pub fn is_on_last_card(&self) -> bool {
        self.stock_count == 0 && self.cards_in_play() == 1
    }

    /// Which deal of this round we are on, counting from one. Derived from the stock, so
    /// nothing extra crosses the wire.
    pub fn hand_number(&self) -> usize {
        let per_deal = self.configuration.seat_count() * self.configuration.hand_size();
        if per_deal == 0 {
            return 1;
        }
        let dealt = deck::STANDARD.len() as i64 - self.configuration.table_size() as i64 - self.stock_count as i64;
        let deals = (dealt as f64 / per_deal as f64).ceil() as i64;
        deals.max(1) as usize
    }

    /// Whether playing `card` and taking `captures` would sweep the table and score a scopa.
    pub fn is_scopa(&self, card: Card, captures: &[Card]) -> bool {
        !captures.is_empty()
            && captures.len() == self.table.len()
            && !self.is_on_last_card()
            && self.configuration.house.sweep_scores(card)
    }

    /// Whether taking `captures` with `card` is one of Cirulla's fifteens, at a table that plays them.
    pub fn makes_fifteen(&self, card: Card, captures: &[Card]) -> bool {
        self.configuration.house.contains(HouseRule::Cirulla) && cirulla::is_fifteen(card, captures)
    }

    /// Every set of table cards `card` may take here, under this table's rules.
    pub fn capture_options(&self, card: Card) -> Vec<Vec<Card>> {
        rules::capture_options(card, &self.table, self.configuration.house)
    }

    /// The hand of whoever plays next, when the table is played face up and it holds any
    /// cards. None when it is hidden, or empty until the next deal.
    pub fn next_hand(&self) -> Option<&[Card]> {
        let next = self.configuration.next_seat(self.seat);
        let hand = self.opponents.iter().find(|opponent| opponent.seat == next)?.hand.as_deref()?;
        (!hand.is_empty()).then_some(hand)
    }

    /// How many cards of a rank nobody has seen: not in this hand, not on the table, not in
    /// anybody's pile. Captures happen face up, so this is counting rather than peeking.
    pub fn unseen(&self, rank: Rank) -> usize {
        let count = |cards: &[Card]| cards.iter().filter(|card| card.rank == rank).count();
        let seen = count(&self.hand)
            + count(&self.table)
            + self.captured_by_side.iter().map(|pile| count(pile)).sum::<usize>();
        Suit::ALL.len().saturating_sub(seen)
    }
}

impl GameState {
    pub fn view(&self, seat: usize) -> PlayerView {
        let round = self.round.as_ref();
        let config = &self.configuration;
        let opponents = config
            .players
            .iter()
            .enumerate()
            .filter(|(index, _)| *index != seat)
            .map(|(index, player)| Opponent {
                seat: index,
                player: player.clone(),
                cards_in_hand: round.map_or(0, |round| round.hands[index].len()),
                hand: if config.open_hands { round.map(|round| round.hands[index].clone()) } else { None },
            })
            .collect();
        let sides = config.side_count();
        PlayerView {
            seat,
            hand: round.map(|round| round.hands[seat].clone()).unwrap_or_default(),
            table: round.map(|round| round.table.clone()).unwrap_or_default(),
            opponents,
            stock_count: round.map_or(0, |round| round.stock.len()),
            capture_counts: round.map_or_else(|| vec![0; sides], |round| round.captures.iter().map(Vec::len).collect()),
            captures: round
                .and_then(|round| round.captures.get(config.side_of_seat(seat)).cloned())
                .unwrap_or_default(),
            captured_by_side: round.map_or_else(|| vec![Vec::new(); sides], |round| round.captures.clone()),
            last_capture_side: round.and_then(|round| round.last_capture_side),
            scope: round.map_or_else(|| vec![0; sides], |round| round.scope.clone()),
            scores: self.scores.clone(),
            turn_seat: if self.phase == Phase::Playing { round.map(|round| round.turn_seat) } else { None },
            phase: self.phase.clone(),
            round_number: self.round_number,
            configuration: config.clone(),
        }
    }
}
