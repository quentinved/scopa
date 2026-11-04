use crate::domain::bot_strength::BotStrength;
use crate::domain::card::{Card, CardSet, Rank, Suit};
use crate::domain::house_rule::HouseRule;
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::rules;
use crate::domain::scoring;
use crate::domain::search;
use crate::domain::table_rules::BotLevel;
use crate::random::RandomNumberGenerator;

/// Chooses a move for a seat nobody is sitting in. It sees only a `PlayerView`, so it is
/// never shown the deck. `strength` decides whether it hands the position to the search
/// or weighs the table one move ahead, and how often it follows its own advice.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Bot {
    pub strength: BotStrength,
}

/// One legal move and what the bot thinks it is worth.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct ScoredMove {
    pub r#move: Move,
    pub score: i32,
}

impl Default for Bot {
    fn default() -> Self {
        Bot::with_level(BotLevel::default())
    }
}

impl Bot {
    pub fn new(strength: BotStrength) -> Bot {
        Bot { strength }
    }

    pub fn with_level(level: BotLevel) -> Bot {
        Bot { strength: level.strength() }
    }

    pub fn choose(&self, view: &PlayerView, rng: &mut impl RandomNumberGenerator) -> Option<Move> {
        if !view.is_my_turn() || view.hand.is_empty() {
            return None;
        }
        // The search declines a view whose piles it cannot count. The weighing below answers instead.
        if self.strength.searches {
            if self.strength.is_exact() {
                if let Some(searched) = search::choose(view, rng) {
                    return Some(searched);
                }
            } else if let Some(opinions) = search::opinions(view, rng) {
                return self.chosen(opinions, rng);
            }
        }

        let moves = self.evaluate(view);
        if moves.is_empty() {
            return None;
        }
        if self.strength.is_exact() {
            // Ties are common, and breaking them at random stops two bots replaying the same game.
            let best = moves.iter().map(|scored| scored.score).max()?;
            let level: Vec<&ScoredMove> = moves.iter().filter(|scored| scored.score == best).collect();
            return rng.random_element(&level).map(|scored| scored.r#move.clone());
        }
        self.chosen(moves.into_iter().map(|scored| (scored.r#move, f64::from(scored.score))).collect(), rng)
    }

    /// Usually the best move, otherwise the next one down, and so on. Only reached below
    /// `is_exact`, so an exact bot never draws on the generator here.
    fn chosen(&self, mut moves: Vec<(Move, f64)>, rng: &mut impl RandomNumberGenerator) -> Option<Move> {
        moves.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal));
        if moves.is_empty() {
            return None;
        }
        let mut index = 0;
        while index < moves.len() - 1 && rng.unit_double() > self.strength.follows {
            index += 1;
        }
        // Sampled values land a hair apart, so equal means within a rounding error.
        let value = moves[index].1;
        let level: Vec<&(Move, f64)> = moves.iter().filter(|(_, other)| (other - value).abs() < 1e-9).collect();
        rng.random_element(&level).map(|(chosen, _)| chosen.clone())
    }

    // MARK: Candidates

    /// Every legal move from `view`, scored, whether or not it is this seat's turn. A card
    /// with no take may always be laid, even while another card could capture.
    pub fn evaluate(&self, view: &PlayerView) -> Vec<ScoredMove> {
        let mut scored = Vec::new();
        for card in &view.hand {
            let options = view.capture_options(*card);
            if options.is_empty() {
                scored.push(ScoredMove { r#move: Move::lay(view.seat, *card), score: lay_score(*card, view) });
                continue;
            }
            for option in options {
                let score = capture_score(*card, &option, view);
                scored.push(ScoredMove { r#move: Move::take(view.seat, *card, option), score });
            }
        }
        scored
    }
}

fn count(cards: &[Card], test: impl Fn(&Card) -> bool) -> i32 {
    cards.iter().filter(|card| test(card)).count() as i32
}

fn capture_score(card: Card, option: &[Card], view: &PlayerView) -> i32 {
    let mut taken = option.to_vec();
    taken.push(card);
    let mut score = weight::TAKE;
    if view.is_scopa(card, option) {
        score += weight::SCOPA;
    }
    if taken.contains(&Card::SETTEBELLO) {
        score += weight::SETTEBELLO;
    }
    score += count(&taken, |card| card.suit == Suit::Coins) * weight::COIN;
    score += taken.len() as i32 * weight::CARD;
    score += taken.iter().map(|card| scoring::primiera_value(card.rank)).sum::<i32>() / 2;
    score += house_value(&taken, view);

    let chosen: CardSet = option.iter().collect();
    let left: Vec<Card> = view.table.iter().filter(|card| !chosen.contains(**card)).copied().collect();
    // The last capture of a round also sweeps up whatever is still on the table.
    if view.is_on_last_card() {
        score += left.len() as i32 * weight::CARD + count(&left, |card| card.suit == Suit::Coins) * weight::COIN;
        if left.contains(&Card::SETTEBELLO) {
            score += weight::SETTEBELLO;
        }
        score += house_value(&left, view);
    }
    score - exposure(&left, view)
}

/// Laying costs whatever the card was worth to keep, plus whatever it offers the table.
fn lay_score(card: Card, view: &PlayerView) -> i32 {
    let cost = lay_cost(card, view);
    -(cost.card + cost.exposure)
}

/// The two halves of what laying a card costs, kept apart because a review names them
/// as different lessons.
pub(crate) struct LayCost {
    pub card: i32,
    pub exposure: i32,
}

pub(crate) fn lay_cost(card: Card, view: &PlayerView) -> LayCost {
    let mut value = 0;
    if card == Card::SETTEBELLO {
        value += weight::SETTEBELLO;
    }
    if card.suit == Suit::Coins {
        value += weight::COIN * 2;
    }
    // Sevens, sixes and aces are what the primiera pays for.
    value += scoring::primiera_value(card.rank) / 2;
    value += house_value(&[card], view);
    let mut table = view.table.clone();
    table.push(card);
    LayCost { card: value, exposure: exposure(&table, view) }
}

/// What the table left behind is worth to whoever plays next: every rank they could
/// hold is tried against it, the best pile priced, and the total averaged. Face up,
/// their hand is known, and what it can take is the threat itself.
pub(crate) fn exposure(table: &[Card], view: &PlayerView) -> i32 {
    // Nothing is left to answer with once the last card of the round is down.
    if table.is_empty() || view.is_on_last_card() {
        return 0;
    }
    if let Some(hand) = view.next_hand() {
        return hand.iter().map(|card| answer(*card, table, view)).max().unwrap_or(0);
    }
    let total: i32 = Rank::ALL.iter().map(|rank| answer(Card::new(*rank, Suit::Cups), table, view)).sum();
    total / weight::UNSEEN_HAND
}

/// The best pile `card` could take off `table`, priced. Nought when it takes nothing.
fn answer(card: Card, table: &[Card], view: &PlayerView) -> i32 {
    let sweep_scores = !(view.stock_count == 0 && view.cards_in_play() <= 2);
    let house = view.configuration.house;
    rules::capture_options(card, table, house)
        .iter()
        .map(|option| {
            let mut value = option.len() as i32 * weight::CARD;
            value += count(option, |card| card.suit == Suit::Coins) * weight::COIN;
            if option.contains(&Card::SETTEBELLO) {
                value += weight::SETTEBELLO;
            }
            value += house_value(option, view);
            if sweep_scores && option.len() == table.len() && house.sweep_scores(card) {
                value += weight::SCOPA;
            }
            value
        })
        .max()
        .unwrap_or(0)
}

/// What the table's house rules add to a pile: the re bello is priced like the
/// settebello, and the low coins a napola (or Cirulla's piccola) is built from count twice.
pub(crate) fn house_value(cards: &[Card], view: &PlayerView) -> i32 {
    let house = view.configuration.house;
    let mut value = 0;
    if house.contains(HouseRule::ReBello) && cards.contains(&Card::RE_BELLO) {
        value += weight::SETTEBELLO;
    }
    if house.scores_napola() {
        value += count(cards, |card| card.suit == Suit::Coins && card.rank <= Rank::Three) * weight::COIN;
    }
    value
}

/// Tuned so that any take beats any lay, and a scopa beats every other take.
pub(crate) mod weight {
    pub const TAKE: i32 = 40;
    pub const SCOPA: i32 = 120;
    pub const SETTEBELLO: i32 = 60;
    pub const COIN: i32 = 10;
    pub const CARD: i32 = 4;
    /// Ten ranks could answer and a hand holds three, so a threat priced against every rank is divided by something between.
    pub const UNSEEN_HAND: i32 = 6;
}
