use serde::{Deserialize, Serialize};

/// How much the interface does for the player. It never changes the rules, only the help.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum AssistLevel {
    /// Everything the beginner gets, and a coach on top of it: every card in hand weighed
    /// before it is played, and every move the other side makes told back with what it did.
    Coached,
    /// Outlines what can be taken, fills in the only possible take, names it, and warns before a wrong one.
    Beginner,
    /// No outlines, no filling in, no warning. A wrong take is played and refused by the rules.
    #[default]
    Normal,
}

impl AssistLevel {
    pub const ALL: [AssistLevel; 3] = [AssistLevel::Coached, AssistLevel::Beginner, AssistLevel::Normal];

    pub fn title(self) -> &'static str {
        match self {
            AssistLevel::Coached => "Coached",
            AssistLevel::Beginner => "Beginner",
            AssistLevel::Normal => "Normal",
        }
    }

    pub fn detail(self) -> &'static str {
        match self {
            AssistLevel::Coached => "Talks you through your three cards, and through what the bot just did",
            AssistLevel::Beginner => "Outlines what you can take and fills in the obvious ones",
            AssistLevel::Normal => "You work out the take yourself, with no warning before a wrong one",
        }
    }

    /// Below normal the table shows which cards a take could use.
    pub fn highlights_captures(self) -> bool {
        self != AssistLevel::Normal
    }

    /// And has the single possible take filled in.
    pub fn fills_single_capture(self) -> bool {
        self != AssistLevel::Normal
    }

    /// And stops a take the rules would refuse before it is sent.
    pub fn checks_before_sending(self) -> bool {
        self != AssistLevel::Normal
    }

    /// Only the coached level says anything about *why* a card is the one to play.
    pub fn explains(self) -> bool {
        self == AssistLevel::Coached
    }
}
