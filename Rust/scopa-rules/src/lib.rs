//! Scopa's rules, the bots that play them, the coach and the review: a port of the iPhone
//! app's `ScopaCore`, kept bit for bit in step with it.
//!
//! The same seed deals the same deck and the same bot makes the same move here as on the
//! iPhone, because a daily deal, a duplicate deal or a replayed record has to come out the
//! same on every phone, and a server may one day check records with this very code. So the
//! Swift standard library's randomness is reproduced exactly (`random`), every tie is broken
//! the way Swift breaks it, and the search adds its doubles up in the same order.
//!
//! JSON is whatever Swift's `JSONEncoder` writes for the same value, older builds' quirks
//! included, so a game saved on one phone reads on the other.
//!
//! No I/O and no platform code: the Android app reaches this through `scopa-mobile`.

pub mod application;
pub mod domain;
pub mod random;
mod swift;
mod wire;

pub use application::*;
pub use domain::*;
pub use random::{RandomNumberGenerator, SeededGenerator};
