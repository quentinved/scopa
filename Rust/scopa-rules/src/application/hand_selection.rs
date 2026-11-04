use crate::application::assist_level::AssistLevel;
use crate::domain::card::{Card, CardSet};
use crate::domain::house_rule::HouseRules;
use crate::domain::moves::Move;
use crate::domain::player_view::PlayerView;
use crate::domain::rules;

/// What the picked card and table cards add up to.
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub enum Action {
    /// Nothing on the table matches, so the card goes down.
    Lay,
    /// A legal take. `sweeps` means it clears the table and scores a scopa.
    Take { cards: Vec<Card>, sweeps: bool },
    /// Several ways to take, none picked yet.
    ChooseWhatToTake,
    /// The picked cards match no legal take.
    NotAllowed,
}

impl Action {
    pub fn is_playable(&self) -> bool {
        matches!(self, Action::Lay | Action::Take { .. })
    }
}

/// What tapping a card in hand should do.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum HandTap {
    /// The card is already picked and allows one move only: the tap sends it.
    Play,
    /// Anything else: pick this card up, or put the picked one back down.
    Select,
}

/// A player's part-made choice: which card to play, and which table cards to take with it.
/// Lives in the core so the rules around it are tested once, not re-derived in every UI.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct HandSelection {
    card: Option<Card>,
    chosen: CardSet,
    /// How much help to give. Changing it mid-round only affects the next pick.
    pub assist: AssistLevel,
    /// The table's house rules, which decide what a card may take.
    pub house: HouseRules,
}

impl HandSelection {
    pub fn new(assist: AssistLevel, house: HouseRules) -> HandSelection {
        HandSelection { card: None, chosen: CardSet::EMPTY, assist, house }
    }

    /// Put back together from what the screen kept: the card up and the table cards picked.
    pub fn restore(
        card: Option<Card>,
        chosen: impl IntoIterator<Item = Card>,
        assist: AssistLevel,
        house: HouseRules,
    ) -> Self {
        HandSelection { card, chosen: chosen.into_iter().collect(), assist, house }
    }

    pub fn card(&self) -> Option<Card> {
        self.card
    }

    pub fn chosen(&self) -> CardSet {
        self.chosen
    }

    pub fn is_empty(&self) -> bool {
        self.card.is_none()
    }

    pub fn clear(&mut self) {
        self.card = None;
        self.chosen = CardSet::EMPTY;
    }

    /// Picking the same card again clears. A new card pre-fills the take when there is only one way to make it.
    pub fn select(&mut self, card: Card, table: &[Card]) {
        if self.card == Some(card) {
            self.clear();
            return;
        }
        self.card = Some(card);
        let options = rules::capture_options(card, table, self.house);
        self.chosen = if self.assist.fills_single_capture() && options.len() == 1 {
            options[0].iter().collect()
        } else {
            CardSet::EMPTY
        };
    }

    /// A second tap on the picked card plays it when that card allows exactly one move: it
    /// matches nothing and must be laid, or it has a single take. At every level, because
    /// neither move can be the wrong one. Two ways to take is a choice nobody has made yet,
    /// so there the tap puts the card back down.
    pub fn tap_in_hand(&mut self, hand_card: Card, view: &PlayerView) -> HandTap {
        if self.card != Some(hand_card) || !view.is_my_turn() {
            return HandTap::Select;
        }
        let options = view.capture_options(hand_card);
        if options.len() > 1 {
            return HandTap::Select;
        }
        // Above normal the first tap already filled this in; at normal it is empty until
        // now. Anything else picked is a take the player is still building.
        let only: CardSet = options.first().map(|option| option.iter().collect()).unwrap_or_default();
        if !self.chosen.is_empty() && self.chosen != only {
            return HandTap::Select;
        }
        let mut confirmed = *self;
        confirmed.chosen = only;
        if confirmed.move_in(view).is_none() {
            return HandTap::Select;
        }
        *self = confirmed;
        HandTap::Play
    }

    /// A first tap, for a player who has asked for one tap to play: the card is sent at
    /// once when it allows one move only, exactly as a second tap would send it.
    pub fn tap_to_play(&mut self, hand_card: Card, view: &PlayerView) -> HandTap {
        if !view.is_my_turn() {
            return HandTap::Select;
        }
        let mut attempt = *self;
        if attempt.card != Some(hand_card) {
            attempt.select(hand_card, &view.table);
        }
        if attempt.tap_in_hand(hand_card, view) != HandTap::Play {
            return HandTap::Select;
        }
        *self = attempt;
        HandTap::Play
    }

    /// A card flicked at the table: "play it". With nothing chosen on the cloth it is sent
    /// with its one move, as a second tap would send it. Two ways to take leaves the card
    /// up to choose from. A take the player has built goes as built, and the rules answer.
    pub fn flick(&mut self, hand_card: Card, view: &PlayerView) -> HandTap {
        if !view.is_my_turn() {
            return HandTap::Select;
        }
        if self.card != Some(hand_card) {
            self.select(hand_card, &view.table);
        }
        if self.chosen.is_empty() {
            return self.tap_in_hand(hand_card, view);
        }
        if self.move_in(view).is_none() { HandTap::Select } else { HandTap::Play }
    }

    /// The cards in hand a tap would send there and then, in hand order: the picked one when
    /// a second tap plays it, and with `one_tap` every card that has one move only.
    pub fn plays_on_tap(&self, view: &PlayerView, one_tap: bool) -> Vec<Card> {
        view.hand
            .iter()
            .filter(|card| {
                let mut probe = *self;
                let tap = if one_tap { probe.tap_to_play(**card, view) } else { probe.tap_in_hand(**card, view) };
                tap == HandTap::Play
            })
            .copied()
            .collect()
    }

    /// The selection that dropping the played card onto `table_card` would finish, when that
    /// makes a take the rules accept. None while the take is unfinished.
    pub fn completing(&self, table_card: Card, view: &PlayerView) -> Option<HandSelection> {
        let card = self.card?;
        if !view.table.contains(&table_card) {
            return None;
        }
        let mut attempt = *self;
        if !attempt.chosen.contains(table_card) {
            attempt.toggle(table_card, &view.table);
        }
        let options = view.capture_options(card);
        options.iter().any(|option| option.iter().collect::<CardSet>() == attempt.chosen).then_some(attempt)
    }

    /// Adds or removes a table card. Beginners can only touch cards a legal take could
    /// include, and a card already in the take always comes back out, at every level.
    pub fn toggle(&mut self, table_card: Card, table: &[Card]) {
        if self.card.is_none() || !table.contains(&table_card) {
            return;
        }
        if self.assist.highlights_captures() && !self.capturable(table).contains(table_card) {
            return;
        }
        if !self.chosen.remove(table_card) {
            self.chosen.insert(table_card);
        }
    }

    /// Table cards to outline. Empty above beginner, so nothing is given away.
    pub fn capturable(&self, table: &[Card]) -> CardSet {
        let Some(card) = self.card.filter(|_| self.assist.highlights_captures()) else { return CardSet::EMPTY };
        rules::capture_options(card, table, self.house).iter().flatten().collect()
    }

    pub fn action(&self, view: &PlayerView) -> Option<Action> {
        let card = self.card?;
        let mut taken = self.chosen.to_vec();
        taken.sort_by_key(|card| (card.rank, card.suit.raw_value()));
        let options = view.capture_options(card);

        // Only a beginner is stopped from laying a card that has to take. Above that the
        // player is allowed the mistake and hears about it from the rules.
        if self.chosen.is_empty() {
            if !self.assist.checks_before_sending() {
                return Some(Action::Lay);
            }
            return Some(if options.is_empty() { Action::Lay } else { Action::ChooseWhatToTake });
        }

        // Above beginner, whatever is picked is sent and the rules answer.
        if self.assist.checks_before_sending()
            && !options.iter().any(|option| option.iter().collect::<CardSet>() == self.chosen)
        {
            return Some(Action::NotAllowed);
        }
        let sweeps = view.is_scopa(card, &taken);
        Some(Action::Take { cards: taken, sweeps })
    }

    /// The move to send, or None while the choice is unfinished or illegal.
    pub fn move_in(&self, view: &PlayerView) -> Option<Move> {
        let card = self.card?;
        match self.action(view)? {
            Action::Take { cards, .. } => Some(Move::take(view.seat, card, cards)),
            Action::Lay => Some(Move::lay(view.seat, card)),
            Action::ChooseWhatToTake | Action::NotAllowed => None,
        }
    }
}
