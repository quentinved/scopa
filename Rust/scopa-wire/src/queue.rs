//! The ranked queue's polls, as `ScopaRelay/RankedQueue.swift` sends them about every 1.5 s.

use serde::{Deserialize, Serialize};

/// What a ranked search plays: alone against one or three, or as a pair of friends.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum Format {
    #[serde(rename = "1v1")]
    OneOnOne,
    #[serde(rename = "2v2")]
    TwoOnTwo,
    #[serde(rename = "duo")]
    Duo,
}

impl Format {
    pub fn parse(raw: &str) -> Option<Format> {
        match raw {
            "1v1" => Some(Format::OneOnOne),
            "2v2" => Some(Format::TwoOnTwo),
            "duo" => Some(Format::Duo),
            _ => None,
        }
    }
}

/// `POST /v1/ranked/queue`. A duo's leader names its teammate.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Seek {
    pub player: String,
    pub name: String,
    pub format: Format,
    /// The same for every poll of one search, so a new search never inherits a pairing.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub search: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub teammate: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub teammate_name: Option<String>,
}

/// `POST /v1/ranked/queue/follow`: a duo's second phone following its leader's search.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Follow {
    pub player: String,
    pub leader: String,
}

/// `POST /v1/ranked/queue/leave`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Leave {
    pub player: String,
}

/// Where two paired searches sit.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Pairing {
    pub code: String,
    /// The player id that deals: whoever waited longer.
    pub host: String,
    /// The host's format, which both phones play.
    pub format: Format,
    pub opponent: String,
    /// A duo's whole other side, their leader first. Absent for a solo pairing.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub opponents: Option<Vec<String>>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SeekAnswer {
    /// Others waiting who could be paired with this search: pairs for a pair.
    pub searching: u32,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub pairing: Option<Pairing>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FollowAnswer {
    pub searching: u32,
    /// Whether the leader is in the line with this phone as its teammate.
    pub in_line: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub pairing: Option<Pairing>,
}
