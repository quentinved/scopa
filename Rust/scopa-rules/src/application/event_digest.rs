use crate::domain::card::Card;
use crate::domain::cirulla::Declaration;
use crate::domain::moves::GameEvent;
use crate::domain::scoring::RoundScore;

/// What one batch of `GameEvent`s means for the table on screen.
///
/// A batch arrives whenever a seat moves, and the screen has to decide from it what to
/// announce, what to draw flying across the cloth, and whether the round is over. That
/// reading is the same wherever the events came from, so it lives here rather than in the
/// app, and it is a value: hand it events, read the answers, nothing else happens.
#[derive(Clone, Debug, PartialEq, Eq, Default)]
pub struct EventDigest {
    pub played_seat: Option<usize>,
    pub played_card: Option<Card>,
    /// What the played card took. Empty when it was laid down.
    pub captured: Vec<Card>,
    /// The seat that cleared the table, when one did.
    pub swept_seat: Option<usize>,
    /// What Cirulla declared as the cards went out, in order: hands, or the dealer's table.
    pub declarations: Vec<(usize, Declaration, Vec<Card>)>,
    /// The round's last cards and the side that swept them up. Nobody plays these, so the
    /// screen has to carry them itself. None once a fresh deal has spent them, which is why
    /// the events are read in order rather than merely counted.
    pub leftovers: Option<(usize, Vec<Card>)>,
    /// Whether this batch has anything to say about the leftovers at all. A batch that does
    /// not leaves whatever is on the cloth alone.
    pub touches_leftovers: bool,
    pub round_score: Option<RoundScore>,
    pub winner_side: Option<usize>,
    /// A deal that follows a played card tops the hands back up inside a round. A deal
    /// without one starts a round, which is the moment worth announcing.
    pub is_refill: bool,
    was_dealt: bool,
}

impl EventDigest {
    pub fn new(events: &[GameEvent]) -> EventDigest {
        let mut digest = EventDigest::default();
        // A deal only spends the leftovers when it opens a round, so whether a card was
        // played has to be known before the events are walked.
        let refills = events.iter().any(|event| matches!(event, GameEvent::Played { .. }));
        for event in events {
            match event {
                GameEvent::Dealt => {
                    digest.was_dealt = true;
                    if !refills {
                        digest.leftovers = None;
                        digest.touches_leftovers = true;
                    }
                }
                GameEvent::Played { seat, card } => {
                    digest.played_seat = Some(*seat);
                    digest.played_card = Some(*card);
                }
                GameEvent::Captured { cards, .. } => digest.captured = cards.clone(),
                GameEvent::Scopa { seat } => digest.swept_seat = Some(*seat),
                GameEvent::Declared { seat, call, cards } => digest.declarations.push((*seat, *call, cards.clone())),
                GameEvent::LeftoverSwept { side, cards } => {
                    digest.leftovers = Some((*side, cards.clone()));
                    digest.touches_leftovers = true;
                }
                GameEvent::RoundEnded(score) => digest.round_score = Some(score.clone()),
                GameEvent::GameEnded { winner_side } => digest.winner_side = Some(*winner_side),
            }
        }
        digest.is_refill = digest.was_dealt && digest.played_card.is_some();
        digest
    }

    /// The seat that played, and the card it put down. None when no card was played, which
    /// is every deal and every end of round.
    pub fn played(&self) -> Option<(usize, Card)> {
        Some((self.played_seat?, self.played_card?))
    }

    /// Whether the table was cleared.
    pub fn sweeps(&self) -> bool {
        self.swept_seat.is_some()
    }

    /// Whether a fresh round was dealt, which spends whatever the last one left behind.
    pub fn starts_a_round(&self) -> bool {
        self.was_dealt && !self.is_refill
    }
}
