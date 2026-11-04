use serde::{Deserialize, Serialize};

use crate::domain::scoring;

/// The score of a game played with a real deck, kept on the phone instead of on paper.
///
/// Nobody counts cards into it. After each hand the table says who took each of the four
/// points and how many scope each side swept, and the pad adds them up.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct ScorePad {
    /// One name per side. A team is one side with both names on it.
    pub sides: Vec<String>,
    pub target: i64,
    hands: Vec<ScorePadHand>,
}

/// What one hand was worth. A point left None is one the sides ended level on.
#[derive(Clone, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct ScorePadHand {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub cards: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub coins: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub settebello: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub primiera: Option<i64>,
    pub scope: Vec<i64>,
}

impl ScorePadHand {
    pub fn new(sides: usize) -> ScorePadHand {
        ScorePadHand { scope: vec![0; sides], ..ScorePadHand::default() }
    }

    pub fn points(&self, sides: usize) -> Vec<i64> {
        let mut points = vec![0; sides];
        for side in [self.cards, self.coins, self.settebello, self.primiera].into_iter().flatten() {
            if let Some(points) = usize::try_from(side).ok().and_then(|side| points.get_mut(side)) {
                *points += 1;
            }
        }
        for (side, scope) in self.scope.iter().enumerate() {
            if let Some(points) = points.get_mut(side) {
                *points += scope;
            }
        }
        points
    }
}

impl ScorePad {
    pub const SIDE_RANGE: std::ops::RangeInclusive<usize> = 2..=4;

    pub fn new(sides: Vec<String>, target: i64) -> ScorePad {
        ScorePad { sides, target, hands: Vec::new() }
    }

    pub fn hands(&self) -> &[ScorePadHand] {
        &self.hands
    }

    pub fn totals(&self) -> Vec<i64> {
        let mut totals = vec![0; self.sides.len()];
        for hand in &self.hands {
            for (side, points) in hand.points(self.sides.len()).into_iter().enumerate() {
                totals[side] += points;
            }
        }
        totals
    }

    /// The side that reached the target with a strict lead, as on the app's own tables.
    pub fn winner(&self) -> Option<usize> {
        let totals = self.totals();
        if !totals.iter().any(|total| *total >= self.target) {
            return None;
        }
        let narrowed: Vec<i32> =
            totals.iter().map(|total| (*total).clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32).collect();
        scoring::unique_max(&narrowed)
    }

    pub fn add(&mut self, hand: ScorePadHand) {
        if self.winner().is_none() {
            self.hands.push(hand);
        }
    }

    pub fn undo(&mut self) {
        self.hands.pop();
    }

    /// The same sides and target, from nothing.
    pub fn restart(&mut self) {
        self.hands.clear();
    }
}
