//! A table's socket and the two calls around it, as `ScopaRelay/Relay.swift` and
//! `RelaySession.swift` speak them.
//!
//! Frames are text, JSON, at most 64 KB going up. The envelope inside travels as a string the
//! relay never opens, so the rules of Scopa stay in whoever deals.

use serde::{Deserialize, Serialize};

/// Up: one sealed envelope for somebody.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Outbound {
    /// `all`, `host`, or `p:<player id>`. See `Address`.
    pub to: String,
    /// One `Envelope`, JSON, as the app encodes it.
    pub data: String,
}

/// Where an `Outbound` goes. Anything but `all` and `host` names a player, with or without
/// the `p:` in front, as the Worker read it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Address {
    All,
    Host,
    Player(String),
}

impl Address {
    pub fn parse(to: &str) -> Address {
        match to {
            "all" => Address::All,
            "host" => Address::Host,
            other => Address::Player(other.strip_prefix("p:").unwrap_or(other).to_string()),
        }
    }
}

/// Somebody at the table, as a welcome lists them.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Seat {
    pub id: String,
    pub name: String,
}

/// Down: what the room says, tagged by `type`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
pub enum Down {
    /// Once per connection. `present` is everyone else whose socket is in the room: a phone
    /// coming back treats a host missing from it as gone.
    Welcome {
        you: String,
        host: String,
        capacity: u32,
        present: Vec<Seat>,
    },
    /// An envelope from `from`, still sealed.
    Relay {
        from: String,
        data: String,
    },
    Joined {
        player: String,
        name: String,
    },
    Left {
        player: String,
    },
}

/// `POST /v1/rooms`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct OpenRoom {
    /// The opener's player id as the app knows it, not a Game Center id. They deal.
    pub host: String,
    pub name: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub capacity: Option<u32>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Opened {
    pub code: String,
    /// The `/j/CODE` page, on the host the caller knows.
    pub link: String,
}

/// `GET /v1/rooms/CODE`: what the join screen shows before it commits. A missing table is a
/// 404 with `{"open": false}`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct RoomStatus {
    pub open: bool,
    pub host: String,
    pub seated: u32,
    pub capacity: u32,
    /// Everyone sitting there now, by name.
    pub players: Vec<String>,
}
