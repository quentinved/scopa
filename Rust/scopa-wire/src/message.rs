//! Everything a table says, host to guests and back: `GameMessage` inside an `Envelope`, as
//! `ScopaCore/Application/Ports/GameTransport.swift` declares them.
//!
//! Swift's synthesised `Codable` writes a case as `{"case": {"_0": payload}}`, a labelled case
//! with its labels, and a bare case as `{"case": {}}`. A phone drops an envelope it cannot
//! decode, so a case is only ever sent to a build that knows it.

use std::io::{Read, Write};

use flate2::Compression;
use flate2::read::DeflateDecoder;
use flate2::write::DeflateEncoder;
use scopa_rules::{
    GameEvent, GameRecord, HouseRules, Move, MoveError, Player, PlayerId, PlayerView, PrimieraRule, TieRule, TurnClock,
};
use serde::{Deserialize, Deserializer, Serialize, Serializer};

use crate::swift::{empty, unlabelled, unlabelled_bytes};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum GameMessage {
    // Guest to host.
    Join(#[serde(with = "unlabelled")] Player),
    Leave(#[serde(with = "unlabelled")] PlayerId),
    Play(#[serde(with = "unlabelled")] Move),
    React(#[serde(with = "unlabelled")] Reaction),
    /// Walking out of a ranked game on purpose.
    #[serde(with = "empty")]
    Forfeit,

    // Host to guests.
    Lobby(#[serde(with = "unlabelled")] Lobby),
    #[serde(with = "empty")]
    JoinRefused,
    View(#[serde(with = "unlabelled")] PlayerView),
    Events(#[serde(with = "unlabelled")] Vec<GameEvent>),
    Rejected(#[serde(with = "unlabelled")] MoveError),
    PlayerLeft(#[serde(with = "unlabelled")] PlayerId),
    Reacted {
        player: PlayerId,
        reaction: Reaction,
    },
    /// The whole game, once it has ended.
    Record(#[serde(with = "unlabelled")] GameRecord),
    /// Somebody whose device had gone is back in their seat.
    PlayerReturned(#[serde(with = "unlabelled")] PlayerId),
    /// The host put the table away on purpose.
    #[serde(with = "empty")]
    TableClosed,
    /// `Record` as raw DEFLATE, for a game too long to go plain. See `message_for`.
    PackedRecord(#[serde(with = "unlabelled_bytes")] Vec<u8>),
}

/// One message plus its sender. What every transport delivers.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Envelope {
    pub from: PlayerId,
    pub message: GameMessage,
}

/// The most an envelope can weigh and go out as it is: a room's frame is at most 64 KB and
/// carries the envelope as an escaped string. Swift's `Wire.plainLimit`.
pub const PLAIN_LIMIT: usize = 40_000;

/// The finished game as it goes on the wire: plain while it fits, packed once it would not.
pub fn message_for(record: &GameRecord, from: &PlayerId) -> GameMessage {
    let plain = GameMessage::Record(record.clone());
    let envelope = Envelope { from: from.clone(), message: plain };
    let fits = serde_json::to_vec(&envelope).map(|json| json.len() <= PLAIN_LIMIT).unwrap_or(true);
    if fits {
        return envelope.message;
    }
    pack(record).map(GameMessage::PackedRecord).unwrap_or(envelope.message)
}

/// The record as `packedRecord` carries it. Apple's `.zlib` is RFC 1951 with no header.
pub fn pack(record: &GameRecord) -> Option<Vec<u8>> {
    let json = serde_json::to_vec(record).ok()?;
    let mut encoder = DeflateEncoder::new(Vec::new(), Compression::default());
    encoder.write_all(&json).ok()?;
    encoder.finish().ok()
}

/// The record inside `packedRecord`, or `None` if it does not read.
pub fn unpack(packed: &[u8]) -> Option<GameRecord> {
    let mut json = Vec::new();
    DeflateDecoder::new(packed).read_to_end(&mut json).ok()?;
    serde_json::from_slice(&json).ok()
}

/// A small fixed set of things to say without typing.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Reaction {
    Bravo,
    Ouch,
    Thinking,
    Laugh,
    Cheers,
    Mamma,
    Perfetto,
    Sleepy,
    Fortuna,
    Fire,
    Respect,
    No,
    Clever,
    Careful,
    Taught,
    Patience,
    Told,
    Masked,
    Carnival,
    Unmasked,
    Confetti,
}

impl Reaction {
    pub const ALL: [Reaction; 21] = [
        Reaction::Bravo,
        Reaction::Ouch,
        Reaction::Thinking,
        Reaction::Laugh,
        Reaction::Cheers,
        Reaction::Mamma,
        Reaction::Perfetto,
        Reaction::Sleepy,
        Reaction::Fortuna,
        Reaction::Fire,
        Reaction::Respect,
        Reaction::No,
        Reaction::Clever,
        Reaction::Careful,
        Reaction::Taught,
        Reaction::Patience,
        Reaction::Told,
        Reaction::Masked,
        Reaction::Carnival,
        Reaction::Unmasked,
        Reaction::Confetti,
    ];

    pub fn raw_value(self) -> &'static str {
        match self {
            Reaction::Bravo => "bravo",
            Reaction::Ouch => "ouch",
            Reaction::Thinking => "thinking",
            Reaction::Laugh => "laugh",
            Reaction::Cheers => "cheers",
            Reaction::Mamma => "mamma",
            Reaction::Perfetto => "perfetto",
            Reaction::Sleepy => "sleepy",
            Reaction::Fortuna => "fortuna",
            Reaction::Fire => "fire",
            Reaction::Respect => "respect",
            Reaction::No => "no",
            Reaction::Clever => "clever",
            Reaction::Careful => "careful",
            Reaction::Taught => "taught",
            Reaction::Patience => "patience",
            Reaction::Told => "told",
            Reaction::Masked => "masked",
            Reaction::Carnival => "carnival",
            Reaction::Unmasked => "unmasked",
            Reaction::Confetti => "confetti",
        }
    }

    pub fn from_raw_value(raw: &str) -> Option<Reaction> {
        Reaction::ALL.into_iter().find(|reaction| reaction.raw_value() == raw)
    }
}

impl Serialize for Reaction {
    fn serialize<S: Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {
        serializer.serialize_str(self.raw_value())
    }
}

/// A reaction this build has never heard of is a shrug, never an error: refusing it would
/// take the whole envelope down, and the game with it.
impl<'de> Deserialize<'de> for Reaction {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        let raw = String::deserialize(deserializer)?;
        Ok(Reaction::from_raw_value(&raw).unwrap_or(Reaction::Thinking))
    }
}

/// The table before the deal, and the settings it plays by. Written by the host.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Lobby {
    pub host: Player,
    /// Seat order. The host is always first.
    pub players: Vec<Player>,
    pub teams: bool,
    pub turn_clock: TurnClock,
    pub target_score: i64,
    pub primiera: PrimieraRule,
    pub ties: TieRule,
    pub house: HouseRules,
    #[serde(rename = "gameID", skip_serializing_if = "Option::is_none")]
    pub game_id: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub house_step: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub takes_forfeits: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub left_early: Option<PlayerId>,
}

impl Lobby {
    /// A table with only its host at it, on the default settings.
    pub fn new(host: Player) -> Lobby {
        Lobby {
            players: vec![host.clone()],
            host,
            teams: false,
            turn_clock: TurnClock::default(),
            target_score: 11,
            primiera: PrimieraRule::default(),
            ties: TieRule::default(),
            house: HouseRules::NONE,
            game_id: None,
            house_step: None,
            takes_forfeits: None,
            left_early: None,
        }
    }
}

/// Swift's `init(from:)`, by hand so a lobby from a build with fewer settings still reads:
/// a missing or null setting is the default, and an unknown house rule is dropped.
impl<'de> Deserialize<'de> for Lobby {
    fn deserialize<D: Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {
        #[derive(Deserialize)]
        #[serde(rename_all = "camelCase")]
        struct Raw {
            host: Player,
            players: Vec<Player>,
            teams: bool,
            turn_clock: Option<TurnClock>,
            target_score: Option<i64>,
            primiera: Option<PrimieraRule>,
            ties: Option<TieRule>,
            house: Option<HouseRules>,
            #[serde(rename = "gameID")]
            game_id: Option<String>,
            house_step: Option<i64>,
            takes_forfeits: Option<bool>,
            left_early: Option<PlayerId>,
        }
        let raw = Raw::deserialize(deserializer)?;
        Ok(Lobby {
            host: raw.host,
            players: raw.players,
            teams: raw.teams,
            turn_clock: raw.turn_clock.unwrap_or_default(),
            target_score: raw.target_score.unwrap_or(11),
            primiera: raw.primiera.unwrap_or_default(),
            ties: raw.ties.unwrap_or_default(),
            house: raw.house.unwrap_or(HouseRules::NONE),
            game_id: raw.game_id,
            house_step: raw.house_step,
            takes_forfeits: raw.takes_forfeits,
            left_early: raw.left_early,
        })
    }
}
