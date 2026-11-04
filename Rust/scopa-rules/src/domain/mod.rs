//! The game itself: cards, rules, scoring, the bots, the coach and the review. One module
//! per Swift file, mostly.

pub mod auto_play;
pub mod bot;
pub mod bot_strength;
pub mod card;
pub mod cirulla;
pub mod coach;
pub mod daily_deal;
pub mod deck;
pub mod game_record;
pub mod game_state;
pub mod house_rule;
pub mod moves;
pub mod player;
pub mod player_view;
pub mod practice_deal;
pub mod ranking;
pub mod review;
pub mod rules;
pub mod scatouch;
pub mod score_pad;
pub mod scoring;
pub mod search;
pub mod table_rules;
pub mod torneo;

pub use auto_play::{automatic_move, automatic_move_for_view};
pub use bot::{Bot, ScoredMove};
pub use bot_strength::BotStrength;
pub use card::{Card, CardSet, Rank, Suit, rank_sum};
pub use cirulla::Declaration;
pub use coach::{Counsel, Note, Reading};
pub use game_record::{GameRecord, RecordedRound, Replay};
pub use game_state::{GameState, Phase, Round};
pub use house_rule::{HouseRule, HouseRules};
pub use moves::{GameEvent, Move, MoveError};
pub use player::{ConfigurationError, GameConfiguration, Player, PlayerId, TableOptions};
pub use player_view::{Opponent, PlayerView};
pub use practice_deal::PracticeDeal;
pub use ranking::{League, Standing};
pub use review::{GameReview, MoveReview, Summary, Verdict};
pub use scatouch::SwapError;
pub use score_pad::{ScorePad, ScorePadHand};
pub use scoring::{RoundScore, ScoreCategory};
pub use table_rules::{BotLevel, PrimieraRule, TieRule, TurnClock};
pub use torneo::{Torneo, TorneoStep};
