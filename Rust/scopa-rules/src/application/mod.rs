//! What a table on one phone does with the rules: the session that holds a game, the help
//! a player gets picking a card, and how the screen reads a batch of events.

pub mod assist_level;
pub mod event_digest;
pub mod game_session;
pub mod hand_selection;
pub mod local_seat;

pub use assist_level::AssistLevel;
pub use event_digest::EventDigest;
pub use game_session::GameSession;
pub use hand_selection::{Action, HandSelection, HandTap};
pub use local_seat::LocalSeat;
