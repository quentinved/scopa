//! What crosses the wire between the phones and the Scopa server, in exactly the JSON the
//! iPhone app writes and reads.
//!
//! - `message`: `GameMessage`, `Envelope`, `Lobby` and `Reaction`, Swift's synthesised
//!   `Codable` shapes, held to fixtures written by Swift itself (`tests/golden`).
//! - `room`: the frames of a table's socket, which carry an envelope as an opaque string.
//! - `queue`: the ranked queue's polls and pairings.
//! - `ladder`: the `/v1` request and answer bodies, held to the Worker's own answers.
//!
//! Serde only, no I/O: the server writes these and the Android app reads them through
//! `scopa-mobile`, so neither re-implements Swift's JSON.

pub mod ladder;
pub mod message;
pub mod queue;
pub mod room;
mod swift;

pub use message::{Envelope, GameMessage, Lobby, PLAIN_LIMIT, Reaction};
