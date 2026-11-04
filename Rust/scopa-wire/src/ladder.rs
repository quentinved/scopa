//! The `/v1` request and answer bodies: boards, the ladder, the account, codes, gifts, the
//! campaign and the wheel, as the Worker in `Server/` answered them.
//!
//! JSON keeps the Worker's distinctions: a key it wrote as `null` is an `Option` written as
//! `null`, and a key it left out is skipped. `grand` and a board row's `place` are both:
//! absent for a build that does not know Gran Maestro, `null` below it.

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::swift::present;

// MARK: Identity

/// A Game Center signature, made on the phone, over player id, bundle id, timestamp and salt.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Identity {
    /// Stable across every game from this developer. What the ladder keys on.
    #[serde(rename = "gamePlayerID")]
    pub game_player_id: String,
    /// Scoped to the team. Apple signs one of the two, so both are tried.
    #[serde(rename = "teamPlayerID", default, skip_serializing_if = "Option::is_none")]
    pub team_player_id: Option<String>,
    #[serde(rename = "bundleID")]
    pub bundle_id: String,
    #[serde(rename = "publicKeyURL")]
    pub public_key_url: String,
    /// Base64.
    pub signature: String,
    /// Base64.
    pub salt: String,
    /// Seconds or milliseconds since 1970, as Game Center gave it.
    pub timestamp: f64,
    #[serde(rename = "displayName", default, skip_serializing_if = "Option::is_none")]
    pub display_name: Option<String>,
}

/// `{"error": "…"}`, the body of every refusal.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Refusal {
    pub error: String,
}

/// `{"ok": true}`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Done {
    pub ok: bool,
}

// MARK: The ladder

/// Where a rating stands, in the words the player sees. `league` is 0 for Bronze, 6 for Gran
/// Maestro; `progress` is points into the division, or past Gran Maestro's floor.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Standing {
    pub league: u8,
    pub division: i64,
    pub progress: i64,
    pub step: i64,
    pub title: String,
}

/// A Gran Maestro's points and place this season.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Grand {
    pub points: i64,
    pub place: Option<i64>,
    pub campione: bool,
}

/// The run the last game broke, while an ad can still put it back.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct KeepableRun {
    #[serde(rename = "gameID")]
    pub game_id: Option<String>,
    pub run: i64,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct House {
    pub played_today: i64,
    pub per_day: i64,
    pub win: i64,
    pub loss: i64,
}

/// A finished season not paid for yet.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Finish {
    pub season: String,
    pub rating: i64,
    pub games: i64,
    pub wins: i64,
    pub standing: Standing,
    #[serde(default, deserialize_with = "present", skip_serializing_if = "Option::is_none")]
    pub grand: Option<Option<Grand>>,
}

/// Where a player stands: every ranked route answers with this.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Rank {
    #[serde(rename = "playerID")]
    pub player_id: String,
    pub rating: i64,
    pub games: i64,
    pub wins: i64,
    pub standing: Standing,
    #[serde(default, deserialize_with = "present", skip_serializing_if = "Option::is_none")]
    pub grand: Option<Option<Grand>>,
    pub streak: i64,
    pub streak_bonus: i64,
    pub keepable_run: Option<KeepableRun>,
    pub last_change: Option<i64>,
    #[serde(rename = "lastGameID")]
    pub last_game_id: Option<String>,
    pub house: House,
    pub season: String,
    pub season_ends_at: String,
    pub finish: Option<Finish>,
}

/// One row of the season's board.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BoardRow {
    pub id: String,
    pub name: String,
    pub rating: i64,
    pub games: i64,
    pub wins: i64,
    pub standing: Standing,
    #[serde(default, deserialize_with = "present", skip_serializing_if = "Option::is_none")]
    pub place: Option<Option<i64>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub campione: Option<bool>,
}

/// One player's place on a board. `percentile` is only there with a rank.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct SeasonPlace {
    pub season: String,
    pub played: i64,
    pub rank: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub percentile: Option<i64>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SeasonBoard {
    pub season: String,
    pub season_ends_at: String,
    pub top: Vec<BoardRow>,
    pub you: Option<SeasonPlace>,
}

/// `POST /v1/ranked`: one phone's account of a game between people.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RankedPost {
    #[serde(rename = "gameID")]
    pub game_id: String,
    /// Every human at the table, by gamePlayerID.
    pub players: Vec<String>,
    /// The winner, from a build that predates sides.
    #[serde(rename = "winnerID")]
    pub winner_id: String,
    /// Everyone on the winning side.
    #[serde(rename = "winnerIDs", default, skip_serializing_if = "Option::is_none")]
    pub winner_ids: Option<Vec<String>>,
    pub identity: Identity,
}

/// `POST /v1/ranked/house`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct HousePost {
    #[serde(rename = "gameID")]
    pub game_id: String,
    pub won: bool,
    pub identity: Identity,
}

/// `POST /v1/ranked/keep-run`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KeepRunPost {
    #[serde(rename = "gameID")]
    pub game_id: String,
    pub identity: Identity,
}

/// `POST /v1/ranked/claim`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ClaimPost {
    pub season: String,
    pub identity: Identity,
}

/// `POST /v1/ranked/board/friends`: the ids Game Center gave the phone.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct FriendsPost {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub player: Option<String>,
    pub friends: Vec<String>,
}

// MARK: The daily deal and the week

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DailyPost {
    pub day: String,
    pub mine: i64,
    pub theirs: i64,
    pub scope: i64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub accuracy: Option<i64>,
    pub identity: Identity,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct DailyRow {
    pub id: String,
    pub name: String,
    pub margin: i64,
    pub mine: i64,
    pub theirs: i64,
    pub scope: i64,
    pub accuracy: Option<i64>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct DailyPlace {
    pub day: String,
    pub played: i64,
    pub rank: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub percentile: Option<i64>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct DailyBoard {
    pub day: String,
    pub top: Vec<DailyRow>,
    pub you: Option<DailyPlace>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct WeeklyPost {
    pub week: String,
    pub count: i64,
    pub goal: i64,
    pub identity: Identity,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WeeklyRow {
    pub id: String,
    pub name: String,
    pub count: i64,
    pub goal: i64,
    pub finished: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WeeklyPlace {
    pub week: String,
    pub played: i64,
    pub rank: Option<i64>,
    pub count: i64,
    pub goal: i64,
    pub finished: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct WeeklyBoard {
    pub week: String,
    pub top: Vec<WeeklyRow>,
    pub you: Option<WeeklyPlace>,
}

// MARK: The account

/// `POST /v1/profile/read`, and the identity-only bodies (`/v1/presence/leave`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ProfileRead {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub since: Option<i64>,
    pub identity: Identity,
}

/// One purse entry: its dedupe key, and the entry exactly as the app encodes it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LedgerPost {
    pub key: String,
    pub entry: Value,
}

/// `POST /v1/profile/write`. `profile` may be null to write only the ledger.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ProfileWrite {
    pub rev: i64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub profile: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ledger: Option<Vec<LedgerPost>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub since: Option<i64>,
    pub identity: Identity,
}

/// The account as a device needs it. A stale write answers 409 with this and `error`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Account {
    pub rev: i64,
    pub profile: Value,
    pub ledger: Vec<Value>,
    pub since: i64,
    pub more: bool,
}

// MARK: Presence

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PresencePost {
    pub identity: Identity,
    /// The `gamePlayerID` of every Game Center friend the app can see.
    pub friends: Vec<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct IdentityPost {
    pub identity: Identity,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Friend {
    pub id: String,
    pub name: String,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Presence {
    pub online: Vec<Friend>,
    /// How often to beat, in seconds.
    pub every: u32,
}

/// `GET /v1/online`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Online {
    pub online: i64,
}

// MARK: Codes

/// `POST /v1/codes/redeem` and `/v1/coupons/redeem`; `device` only for a coupon.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CodePost {
    pub code: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub device: Option<String>,
    pub identity: Identity,
}

/// A friend code's gift. The app pays only when `fresh`.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct FriendGift {
    pub owner: String,
    pub pack: Option<String>,
    pub denari: i64,
    pub fresh: bool,
}

/// A coupon's reward.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Reward {
    pub code: String,
    pub denari: i64,
    pub packs: Vec<String>,
    pub items: Vec<String>,
}

// MARK: Gifts

/// `GET /v1/gifts`: only says the server knows about them.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GiftsOpen {
    pub open: bool,
    pub per_day: i64,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GiftPost {
    pub id: String,
    pub to: String,
    pub card: String,
    pub day: String,
    pub identity: Identity,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct GiftSent {
    pub id: String,
    pub card: String,
    pub fresh: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CollectPost {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub taken: Option<Vec<String>>,
    pub identity: Identity,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct WaitingGift {
    pub id: String,
    pub from: String,
    pub card: String,
    pub sent_at: String,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Collected {
    pub gifts: Vec<WaitingGift>,
}

// MARK: The campaign

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CampaignPost {
    pub stage: i64,
    pub stars: i64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub mark: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub livery: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub cornice: Option<String>,
    /// 60 or 36 when the app counts that many tables; missing is the old thirty.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub road: Option<i64>,
    pub identity: Identity,
}

/// The unsigned lookups: the campaign's friends board and faces, and the wheel's strip.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Lookup {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub player: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub friends: Option<Vec<String>>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub road: Option<i64>,
}

/// A place on the campaign's board: all three keys, always.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Place {
    pub played: i64,
    pub rank: Option<i64>,
    pub percentile: Option<i64>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CampaignRow {
    pub id: String,
    pub name: String,
    pub stage: i64,
    pub stars: i64,
    pub mark: Option<String>,
    pub livery: Option<String>,
    pub cornice: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CampaignBoard {
    pub top: Vec<CampaignRow>,
    pub you: Option<Place>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Face {
    pub id: String,
    pub name: String,
    pub mark: Option<String>,
    pub livery: Option<String>,
    pub cornice: Option<String>,
    pub friend: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct StageFaces {
    pub stage: i64,
    /// Everyone at this table but the reader, which can be more than `faces` holds.
    pub count: i64,
    pub faces: Vec<Face>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Stages {
    pub stages: Vec<StageFaces>,
}

// MARK: The wheel

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "lowercase")]
pub enum Prize {
    Denari { denari: i64 },
    Pack,
    Item { item: String },
    Jackpot,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Turn {
    pub id: String,
    pub name: String,
    pub prize: Prize,
    /// When it was turned, as the phone wrote it.
    pub at: String,
    pub friend: bool,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Strip {
    pub turns: Vec<Turn>,
    pub jackpots_this_week: i64,
}
