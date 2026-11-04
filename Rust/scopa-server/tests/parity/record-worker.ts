// Records what the Worker in Server/ answers to a scripted session of every non-room /v1 route,
// into Rust/scopa-wire/tests/golden/worker-v1.json, so scopa-server/tests/parity.rs can replay
// the same session against the Rust server and compare, and scopa-wire hold its types to it.
//
//   node --experimental-strip-types Rust/scopa-server/tests/parity/record-worker.ts
//
// Run from the repository root. It drives the Worker's own code through Server/test/worker.ts,
// over node's SQLite and the real schema, and changes nothing in Server/. Requests are kept as
// templates, so the replay can sign its own identities and use its own today:
//   {"$identity": "G:anna", ...overrides}  a fresh Game Center signature for that player
//   "$today", "$season"                     the UTC day and month the step runs in
//   "$ago:<hours>"                          an ISO instant that many hours ago, to the second
// The same two words stand in for today and this season in the recorded answers, and every
// other ISO instant is "<time>", so a replay on another day still compares.

import { writeFileSync } from "node:fs";
import { call, identity, ladder } from "../../../../Server/test/worker.ts";

const { default: worker } = await import("../../../../Server/src/index.ts");

type Template = unknown;
interface Step {
  name: string;
  method?: string;
  path?: string;
  headers?: Record<string, string>;
  body?: Template;
  rawBody?: string;
  sql?: string;
}

const NEW = { "X-Scopa-Ladder": "2" };
const id = (player: string, overrides: Record<string, unknown> = {}) => ({ $identity: player, ...overrides });
const GAME = (n: number) => `6f1c2a8e-0000-4000-8000-${String(n).padStart(12, "0")}`;
const GIFT = (n: number) => `0a1b2c3d-0000-4000-8000-${String(n).padStart(12, "0")}`;

const steps: Step[] = [
  // Plumbing.
  { name: "health", path: "/v1/health" },
  { name: "health with a trailing slash", path: "/v1//health/" },
  { name: "an unknown route", path: "/v1/nope" },
  { name: "a known path with the wrong method", path: "/v1/daily" },
  { name: "nobody online yet", path: "/v1/online" },

  // The daily deal.
  { name: "daily: anna", path: "/v1/daily", body: { day: "2026-10-01", mine: 11, theirs: 4, scope: 2, accuracy: 91, identity: id("G:anna") } },
  { name: "daily: a second post is ignored", path: "/v1/daily", body: { day: "2026-10-01", mine: 11, theirs: 0, scope: 5, identity: id("G:anna") } },
  { name: "daily: bruno without accuracy", path: "/v1/daily", body: { day: "2026-10-01", mine: 9, theirs: 9, scope: 0, identity: id("G:bruno") } },
  { name: "daily: carla", path: "/v1/daily", body: { day: "2026-10-01", mine: 11, theirs: 4, scope: 1, accuracy: 80, identity: id("G:carla") } },
  { name: "daily: a bad day", path: "/v1/daily", body: { day: "yesterday", mine: 1, theirs: 0, scope: 0, identity: id("G:anna") } },
  { name: "daily: a bad score", path: "/v1/daily", body: { day: "2026-10-02", mine: 41, theirs: 0, scope: 0, identity: id("G:anna") } },
  { name: "daily: a fractional score", path: "/v1/daily", body: { day: "2026-10-02", mine: 1.5, theirs: 0, scope: 0, identity: id("G:anna") } },
  { name: "daily: a bad accuracy", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0, accuracy: 101, identity: id("G:anna") } },
  { name: "daily: no identity", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0 } },
  { name: "daily: somebody else's signature", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0, identity: id("G:anna", { gamePlayerID: "G:bruno" }) } },
  { name: "daily: another app's signature", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0, identity: id("G:anna", { bundleID: "com.other.app" }) } },
  { name: "daily: a certificate from elsewhere", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0, identity: id("G:anna", { publicKeyURL: "https://evil.example.com/key.cer" }) } },
  { name: "daily: an old signature", path: "/v1/daily", body: { day: "2026-10-02", mine: 1, theirs: 0, scope: 0, identity: id("G:anna", { timestamp: 1_000_000_000_000 }) } },
  { name: "daily: not JSON", path: "/v1/daily", rawBody: "{nope" },
  { name: "daily: null", path: "/v1/daily", rawBody: "null" },
  { name: "daily: the board with carla's place", path: "/v1/daily/2026-10-01?player=G%3Acarla" },
  { name: "daily: the board alone", path: "/v1/daily/2026-10-01" },
  { name: "daily: somebody who did not play", path: "/v1/daily/2026-10-01?player=G:nobody" },
  { name: "daily: an empty day", path: "/v1/daily/2026-10-09?player=G:anna" },
  { name: "daily: a bad day on the board", path: "/v1/daily/2026-1-01" },

  // The week.
  { name: "weekly: anna", path: "/v1/weekly", body: { week: "2026-W40", count: 3, goal: 5, identity: id("G:anna") } },
  { name: "weekly: never walks back", path: "/v1/weekly", body: { week: "2026-W40", count: 2, goal: 5, identity: id("G:anna") } },
  { name: "weekly: bruno finishes", path: "/v1/weekly", body: { week: "2026-W40", count: 5, goal: 5, identity: id("G:bruno") } },
  { name: "weekly: dario", path: "/v1/weekly", body: { week: "2026-W40", count: 1, goal: 5, identity: id("G:dario") } },
  { name: "weekly: the board", path: "/v1/weekly/2026-W40?player=G:anna" },
  { name: "weekly: somebody who did not play", path: "/v1/weekly/2026-W40?player=G:zed" },
  { name: "weekly: a bad week", path: "/v1/weekly/2026-40" },
  { name: "weekly: a bad count", path: "/v1/weekly", body: { week: "2026-W40", count: -1, goal: 5, identity: id("G:anna") } },

  // Ranked between people.
  { name: "ranked: anna reports", path: "/v1/ranked", body: { gameID: GAME(1), players: ["G:anna", "G:bruno"], winnerID: "G:anna", identity: id("G:anna") } },
  { name: "ranked: bruno agrees, and it settles", path: "/v1/ranked", body: { gameID: GAME(1), players: ["G:bruno", "G:anna"], winnerID: "G:anna", identity: id("G:bruno") } },
  { name: "ranked: a duo, first report", path: "/v1/ranked", body: { gameID: GAME(2), players: ["G:anna", "G:bruno", "G:carla", "G:dario"], winnerID: "G:anna", winnerIDs: ["G:carla", "G:anna"], identity: id("G:anna") } },
  { name: "ranked: a duo, second report", path: "/v1/ranked", headers: NEW, body: { gameID: GAME(2), players: ["G:anna", "G:bruno", "G:carla", "G:dario"], winnerID: "G:carla", winnerIDs: ["G:anna", "G:carla"], identity: id("G:carla") } },
  { name: "ranked: a bad game id", path: "/v1/ranked", body: { gameID: "nope", players: ["G:anna", "G:bruno"], winnerID: "G:anna", identity: id("G:anna") } },
  { name: "ranked: one player", path: "/v1/ranked", body: { gameID: GAME(9), players: ["G:anna"], winnerID: "G:anna", identity: id("G:anna") } },
  { name: "ranked: a winner who was not there", path: "/v1/ranked", body: { gameID: GAME(9), players: ["G:anna", "G:bruno"], winnerID: "G:zed", identity: id("G:anna") } },
  { name: "ranked: everybody won", path: "/v1/ranked", body: { gameID: GAME(9), players: ["G:anna", "G:bruno"], winnerID: "G:anna", winnerIDs: ["G:anna", "G:bruno"], identity: id("G:anna") } },
  { name: "ranked: a reporter who was not there", path: "/v1/ranked", body: { gameID: GAME(9), players: ["G:anna", "G:bruno"], winnerID: "G:anna", identity: id("G:carla") } },
  { name: "ranked: anna's rank, old build", path: "/v1/players/G%3Aanna/rank" },
  { name: "ranked: anna's rank, new build", path: "/v1/players/G%3Aanna/rank", headers: NEW },
  { name: "ranked: somebody unranked", path: "/v1/players/G:nobody/rank" },

  // The house, and keeping a run.
  { name: "house: a win", path: "/v1/ranked/house", body: { gameID: GAME(3), won: true, identity: id("G:anna") } },
  { name: "house: the same game again pays nothing", path: "/v1/ranked/house", body: { gameID: GAME(3), won: true, identity: id("G:anna") } },
  { name: "house: a loss breaks a run of three", path: "/v1/ranked/house", headers: NEW, body: { gameID: GAME(4), won: false, identity: id("G:anna") } },
  { name: "house: a bad result", path: "/v1/ranked/house", body: { gameID: GAME(5), won: "yes", identity: id("G:anna") } },
  { name: "house: a bad game id", path: "/v1/ranked/house", body: { gameID: "x", won: true, identity: id("G:anna") } },
  { name: "keep-run: somebody else's game", path: "/v1/ranked/keep-run", body: { gameID: GAME(3), identity: id("G:anna") } },
  { name: "keep-run: the game that broke it", path: "/v1/ranked/keep-run", headers: NEW, body: { gameID: GAME(4), identity: id("G:anna") } },
  { name: "keep-run: twice keeps once", path: "/v1/ranked/keep-run", body: { gameID: GAME(4), identity: id("G:anna") } },
  { name: "keep-run: a bad game id", path: "/v1/ranked/keep-run", body: { gameID: "x", identity: id("G:anna") } },
  { name: "keep-run: no identity", path: "/v1/ranked/keep-run", body: { gameID: GAME(4) } },

  // Seasons.
  { name: "season: a finish owed", sql: "INSERT INTO season_finishes (season, player_id, rating, games, wins, claimed, finished_at) VALUES ('2026-08', 'G:anna', 640, 12, 8, 0, '2026-09-01T00:00:00.000Z')" },
  { name: "season: the finish shows", path: "/v1/players/G:anna/rank", headers: NEW },
  { name: "season: a bad claim", path: "/v1/ranked/claim", body: { season: "2026-8", identity: id("G:anna") } },
  { name: "season: claimed", path: "/v1/ranked/claim", body: { season: "2026-08", identity: id("G:anna") } },
  { name: "season: bruno played last season", sql: "UPDATE ratings SET season = '2000-01', rating = 840, floor = 600 WHERE player_id = 'G:bruno'" },
  { name: "season: bruno rolls over on his next look", path: "/v1/players/G:bruno/rank", headers: NEW },
  { name: "season: a Gran Maestro", sql: "INSERT INTO players (id, name, first_seen, last_seen) VALUES ('G:gm', 'gm', '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z'); INSERT INTO ratings (player_id, rating, floor, games, wins, season, streak, updated_at) VALUES ('G:gm', 5600, 5400, 30, 22, '$season', 0, '2026-01-01T00:00:00.000Z')" },
  { name: "season: the board, old build", path: "/v1/ranked/board?player=G:anna" },
  { name: "season: the board, new build", path: "/v1/ranked/board?player=G:gm", headers: NEW },
  { name: "season: the board for nobody", path: "/v1/ranked/board", headers: NEW },
  { name: "season: Gran Maestro's board", path: "/v1/ranked/board?tier=grand&player=G:gm", headers: NEW },
  { name: "season: Gran Maestro's board from below", path: "/v1/ranked/board?tier=grand&player=G:carla", headers: NEW },
  { name: "season: the friends' board, old build", path: "/v1/ranked/board/friends", body: { player: "G:anna", friends: ["G:carla", "G:gm", "G:stranger"] } },
  { name: "season: the friends' board, new build", path: "/v1/ranked/board/friends", headers: NEW, body: { player: "G:anna", friends: ["G:carla", "G:gm"] } },
  { name: "season: the friends' board without a player", path: "/v1/ranked/board/friends", headers: NEW, body: { friends: ["G:carla"] } },
  { name: "season: bad friends", path: "/v1/ranked/board/friends", body: { player: "G:anna", friends: "G:carla" } },
  { name: "season: a bad player", path: "/v1/ranked/board/friends", body: { player: 7, friends: [] } },
  { name: "season: the Gran Maestro's rank", path: "/v1/players/G:gm/rank", headers: NEW },

  // The account.
  { name: "profile: nothing there yet", path: "/v1/profile/read", body: { identity: id("G:anna") } },
  { name: "profile: the first write", path: "/v1/profile/write", body: { rev: 0, profile: { settings: { sound: true } }, ledger: [
    { key: "wheel/$today", entry: { key: "wheel/$today", date: "$ago:1", amount: 50, reason: { granted: { _0: "wheel" } } } },
    { key: "buy/felt.wine", entry: { key: "buy/felt.wine", date: "$ago:2", amount: -40, reason: { bought: { _0: "felt.wine" } } } },
  ], identity: id("G:anna") } },
  { name: "profile: another device at rev 0 is stale", path: "/v1/profile/write", body: { rev: 0, profile: { settings: {} }, ledger: [
    { key: "gift/thanks", entry: { key: "gift/thanks", date: "$ago:3", amount: 500, reason: { granted: { _0: "gift" } } } },
  ], identity: id("G:anna") } },
  { name: "profile: written over rev 1", path: "/v1/profile/write", body: { rev: 1, profile: { settings: { sound: false } }, since: 3, identity: id("G:anna") } },
  { name: "profile: only the ledger", path: "/v1/profile/write", body: { rev: 2, profile: null, ledger: [], identity: id("G:anna") } },
  { name: "profile: read from the start", path: "/v1/profile/read", body: { since: 0, identity: id("G:anna") } },
  { name: "profile: read on from 2", path: "/v1/profile/read", body: { since: 2, identity: id("G:anna") } },
  { name: "profile: a bad cursor reads from the start", path: "/v1/profile/read", body: { since: "12", identity: id("G:anna") } },
  { name: "profile: a bad rev", path: "/v1/profile/write", body: { rev: -1, identity: id("G:anna") } },
  { name: "profile: a list is not a profile", path: "/v1/profile/write", body: { rev: 2, profile: [1], identity: id("G:anna") } },
  { name: "profile: an entry with no key", path: "/v1/profile/write", body: { rev: 2, ledger: [{ entry: {} }], identity: id("G:anna") } },
  { name: "profile: no identity", path: "/v1/profile/read", body: {} },
  { name: "profile: bruno's wheel turned up a felt", path: "/v1/profile/write", body: { rev: 0, ledger: [
    { key: "wheel/$today", entry: { key: "wheel/$today", date: "$ago:3", amount: 0, reason: { granted: { _0: "wheel" } } } },
    { key: "wheel/$today/item", entry: { key: "wheel/$today/item", date: "$ago:3", amount: 0, reason: { bought: { _0: "felt.notte" } } } },
  ], identity: id("G:bruno") } },
  { name: "profile: carla's jackpot", path: "/v1/profile/write", body: { rev: 0, ledger: [
    { key: "wheel/$today", entry: { key: "wheel/$today", date: "$ago:5", amount: 2500, reason: { granted: { _0: "wheel" } } } },
  ], identity: id("G:carla") } },

  // The wheel.
  { name: "wheel: anna's strip, bruno a friend", path: "/v1/wheel/today", body: { player: "G:anna", friends: ["G:bruno"] } },
  { name: "wheel: everybody's strip", path: "/v1/wheel/today", body: {} },
  { name: "wheel: bad friends", path: "/v1/wheel/today", body: { friends: [""] } },
  { name: "wheel: not JSON", path: "/v1/wheel/today", rawBody: "nope" },

  // Friends online.
  { name: "presence: anna is first", path: "/v1/presence", body: { friends: ["G:bruno"], identity: id("G:anna") } },
  { name: "presence: bruno sees anna", path: "/v1/presence", body: { friends: ["G:anna", "G:anna", "G:bruno"], identity: id("G:bruno") } },
  { name: "presence: anna sees bruno", path: "/v1/presence", body: { friends: ["G:bruno"], identity: id("G:anna") } },
  { name: "presence: carla is not on anna's list", path: "/v1/presence", body: { friends: ["G:anna"], identity: id("G:carla") } },
  { name: "presence: bruno leaves", path: "/v1/presence/leave", body: { identity: id("G:bruno") } },
  { name: "presence: anna alone", path: "/v1/presence", body: { friends: ["G:bruno", "G:carla"], identity: id("G:anna") } },
  { name: "presence: bad friends", path: "/v1/presence", body: { friends: [7], identity: id("G:anna") } },
  { name: "presence: no identity", path: "/v1/presence", body: { friends: [] } },
  { name: "presence: everyone lately", path: "/v1/online" },

  // Friend codes.
  { name: "codes: two friends of the house", sql: "INSERT INTO friend_codes (code, owner, pack, denari, created_at) VALUES ('ROMANE', 'Romane', 'reliquia', 0, '2026-09-30'), ('HUGO', 'Hugo', NULL, 500, '2026-09-30')" },
  { name: "codes: anna uses Romane's", path: "/v1/codes/redeem", body: { code: " romane ", identity: id("G:anna") } },
  { name: "codes: the same code again", path: "/v1/codes/redeem", body: { code: "ROMANE", identity: id("G:anna") } },
  { name: "codes: somebody else's", path: "/v1/codes/redeem", body: { code: "Hugo", identity: id("G:anna") } },
  { name: "codes: bruno uses Hugo's", path: "/v1/codes/redeem", body: { code: "hu-go", identity: id("G:bruno") } },
  { name: "codes: no such code", path: "/v1/codes/redeem", body: { code: "NOPE", identity: id("G:anna") } },
  { name: "codes: not a code", path: "/v1/codes/redeem", body: { code: "!!!", identity: id("G:anna") } },

  // Coupons.
  { name: "coupons: three", sql: "INSERT INTO coupons (code, denari, packs, items, max_uses, expires_at, disabled_at, note, created_at) VALUES ('NATALE', 500, 'velluto, legendary', 'felt.notte,wand.magic', NULL, NULL, NULL, 'xmas', '2026-09-30'), ('ONE', 100, '', '', 1, NULL, NULL, NULL, '2026-09-30'), ('OLD', 100, '', '', NULL, '2026-09-01T23:59:59Z', NULL, NULL, '2026-08-01')" },
  { name: "coupons: anna takes Natale", path: "/v1/coupons/redeem", body: { code: "natale", device: "phone-a", identity: id("G:anna") } },
  { name: "coupons: again on the same phone", path: "/v1/coupons/redeem", body: { code: "NATALE", device: "phone-a", identity: id("G:anna") } },
  { name: "coupons: again on another phone", path: "/v1/coupons/redeem", body: { code: "NATALE", device: "ipad", identity: id("G:anna") } },
  { name: "coupons: the last use", path: "/v1/coupons/redeem", body: { code: "ONE", identity: id("G:bruno") } },
  { name: "coupons: used up", path: "/v1/coupons/redeem", body: { code: "ONE", device: "x".repeat(65), identity: id("G:carla") } },
  { name: "coupons: expired", path: "/v1/coupons/redeem", body: { code: "OLD", identity: id("G:carla") } },
  { name: "coupons: unknown", path: "/v1/coupons/redeem", body: { code: "PASQUA", identity: id("G:carla") } },
  { name: "coupons: not a code", path: "/v1/coupons/redeem", body: { code: 7, identity: id("G:carla") } },
  { name: "coupons: no identity", path: "/v1/coupons/redeem", body: { code: "NATALE" } },

  // Gifts.
  { name: "gifts: open", path: "/v1/gifts" },
  { name: "gifts: anna gives bruno a card", path: "/v1/gifts/send", body: { id: GIFT(1), to: "G:bruno", card: "7c", day: "$today", identity: id("G:anna") } },
  { name: "gifts: the same gift again", path: "/v1/gifts/send", body: { id: GIFT(1).toUpperCase(), to: "G:bruno", card: "7c", day: "$today", identity: id("G:anna") } },
  { name: "gifts: one a day", path: "/v1/gifts/send", body: { id: GIFT(2), to: "G:carla", card: "3b", day: "$today", identity: id("G:anna") } },
  { name: "gifts: to nobody", path: "/v1/gifts/send", body: { id: GIFT(3), to: "G:nobody", card: "3b", day: "$today", identity: id("G:bruno") } },
  { name: "gifts: to yourself", path: "/v1/gifts/send", body: { id: GIFT(3), to: "G:bruno", card: "3b", day: "$today", identity: id("G:bruno") } },
  { name: "gifts: another's id", path: "/v1/gifts/send", body: { id: GIFT(1), to: "G:anna", card: "3b", day: "$today", identity: id("G:bruno") } },
  { name: "gifts: never the settebello", path: "/v1/gifts/send", body: { id: GIFT(3), to: "G:anna", card: "7d", day: "$today", identity: id("G:bruno") } },
  { name: "gifts: a day long gone", path: "/v1/gifts/send", body: { id: GIFT(3), to: "G:anna", card: "3b", day: "2020-01-01", identity: id("G:bruno") } },
  { name: "gifts: not JSON", path: "/v1/gifts/send", rawBody: "{" },
  { name: "gifts: waiting for bruno", path: "/v1/gifts/collect", body: { taken: [], identity: id("G:bruno") } },
  { name: "gifts: bruno has it", path: "/v1/gifts/collect", body: { taken: [GIFT(1).toUpperCase()], identity: id("G:bruno") } },
  { name: "gifts: bad taken", path: "/v1/gifts/collect", body: { taken: ["nope"], identity: id("G:bruno") } },

  // The campaign.
  { name: "campaign: anna on thirty-six", path: "/v1/campaign", body: { road: 36, stage: 9, stars: 20, mark: "sail", identity: id("G:anna") } },
  { name: "campaign: bruno on the old thirty", path: "/v1/campaign", body: { stage: 7, stars: 18, identity: id("G:bruno") } },
  { name: "campaign: carla on the second road", path: "/v1/campaign", body: { road: 60, stage: 45, stars: 120, mark: "crown", livery: "iride", cornice: "onde", identity: id("G:carla") } },
  { name: "campaign: dario at bruno's table", path: "/v1/campaign", body: { road: 60, stage: 13, stars: 18, identity: id("G:dario") } },
  { name: "campaign: elena on the third road", path: "/v1/campaign", body: { road: 114, stage: 90, stars: 250, mark: "medalGold", identity: id("G:elena") } },
  { name: "campaign: fabio at the third road's end", path: "/v1/campaign", body: { road: 114, stage: 114, stars: 300, identity: id("G:fabio") } },
  { name: "campaign: gina at the road's end", path: "/v1/campaign", body: { road: 120, stage: 120, stars: 360, mark: "crown", identity: id("G:gina") } },
  { name: "campaign: the board in thirty", path: "/v1/campaign/board?player=G:anna" },
  { name: "campaign: the board in thirty-six", path: "/v1/campaign/board?player=G:bruno&road=36" },
  { name: "campaign: the board in sixty", path: "/v1/campaign/board?road=60" },
  { name: "campaign: the board in 114", path: "/v1/campaign/board?player=G:elena&road=114" },
  { name: "campaign: the board in 120", path: "/v1/campaign/board?player=G:gina&road=120" },
  { name: "campaign: the board, a bad player", path: "/v1/campaign/board?player=" + "x".repeat(101) },
  { name: "campaign: friends in sixty", path: "/v1/campaign/board/friends", body: { player: "G:anna", friends: ["G:carla", "G:nobody"], road: 60 } },
  { name: "campaign: friends, none sent", path: "/v1/campaign/board/friends", body: { player: "G:anna" } },
  { name: "campaign: faces in sixty", path: "/v1/campaign/stages", body: { player: "G:dario", friends: ["G:carla"], road: 60 } },
  { name: "campaign: faces in 114", path: "/v1/campaign/stages", body: { player: "G:dario", friends: ["G:fabio"], road: 114 } },
  { name: "campaign: faces in 120", path: "/v1/campaign/stages", body: { player: "G:dario", friends: ["G:gina"], road: 120 } },
  { name: "campaign: friends in thirty-six", path: "/v1/campaign/board/friends", body: { player: "G:anna", friends: ["G:elena", "G:fabio"], road: 36 } },
  { name: "campaign: faces in thirty", path: "/v1/campaign/stages", body: {} },
  { name: "campaign: a bad stage", path: "/v1/campaign", body: { stage: 31, stars: 0, identity: id("G:anna") } },
  { name: "campaign: past sixty on the second road", path: "/v1/campaign", body: { road: 60, stage: 61, stars: 0, identity: id("G:dario") } },
  { name: "campaign: past the third road's end", path: "/v1/campaign", body: { road: 114, stage: 115, stars: 0, identity: id("G:elena") } },
  { name: "campaign: past the road's end", path: "/v1/campaign", body: { road: 120, stage: 121, stars: 0, identity: id("G:gina") } },
  { name: "campaign: more stars than tables", path: "/v1/campaign", body: { stage: 2, stars: 7, identity: id("G:anna") } },
  { name: "campaign: a bad look", path: "/v1/campaign", body: { stage: 2, stars: 3, mark: "<script>", identity: id("G:anna") } },
  { name: "campaign: no identity", path: "/v1/campaign", body: { stage: 2, stars: 3 } },

  // What a table can be refused before it is woken.
  { name: "rooms: not a code", path: "/v1/rooms/0O1I" },
  { name: "rooms: not a code, with a socket", path: "/v1/rooms/AB/socket" },
  { name: "rooms: no host", path: "/v1/rooms", body: { name: "Ada" } },
  { name: "rooms: no name", path: "/v1/rooms", body: { host: "gc:1", name: "  " } },

  // Pages.
  { name: "pages: privacy", path: "/privacy" },
  { name: "pages: support", path: "/support" },
  { name: "pages: an invitation", path: "/j/k7-qm" },
  { name: "pages: a link with no code", path: "/j" },
  { name: "pages: the association file", path: "/.well-known/apple-app-site-association" },
];

const today = () => new Date().toISOString().slice(0, 10);
const season = () => new Date().toISOString().slice(0, 7);
const ago = (hours: number) => new Date(Date.now() - hours * 3_600_000).toISOString().replace(/\.\d{3}Z$/, "Z");

function resolve(template: Template): unknown {
  if (typeof template === "string") {
    if (template.startsWith("$ago:")) return ago(Number(template.slice(5)));
    return template.replaceAll("$today", today()).replaceAll("$season", season());
  }
  if (Array.isArray(template)) return template.map(resolve);
  if (template && typeof template === "object") {
    const { $identity, ...rest } = template as Record<string, unknown>;
    const resolved = Object.fromEntries(Object.entries(rest).map(([key, value]) => [key, resolve(value)]));
    return $identity ? { ...identity($identity as string), ...resolved } : resolved;
  }
  return template;
}

/** Today and this season by name, and every other instant as "<time>". */
function generalise(value: unknown): unknown {
  if (typeof value === "string") {
    if (/^\d{4}-\d{2}-\d{2}T[\d:.]+Z$/.test(value)) return "<time>";
    return value.replaceAll(today(), "$today").replaceAll(season(), "$season");
  }
  if (Array.isArray(value)) return value.map(generalise);
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, generalise(item)]));
  }
  return value;
}

const env = ladder();
const recorded = [];
for (const step of steps) {
  if (step.sql) {
    for (const statement of step.sql.replaceAll("$season", season()).split(";")) await env.DB.prepare(statement).run();
    recorded.push(step);
    continue;
  }
  const method = step.method ?? (step.body !== undefined || step.rawBody !== undefined ? "POST" : "GET");
  const response = step.rawBody !== undefined
    ? await worker.fetch(new Request(`https://ladder.test${step.path}`, { method, body: step.rawBody, headers: step.headers }), env)
    : method === "GET"
      ? await call(env, step.path!, undefined, step.headers)
      : await call(env, step.path!, resolve(step.body), step.headers);
  const type = response.headers.get("content-type") ?? "";
  const text = await response.text();
  recorded.push({
    ...step,
    method,
    status: response.status,
    contentType: type,
    cacheControl: response.headers.get("cache-control"),
    ...(type.startsWith("application/json") ? { json: generalise(JSON.parse(text)) } : { text }),
  });
}
const out = new URL("../../../scopa-wire/tests/golden/worker-v1.json", import.meta.url);
writeFileSync(out, JSON.stringify({ recorded: new Date().toISOString(), steps: recorded }, null, 1) + "\n");
console.log(`recorded ${recorded.length} steps into ${out.pathname}`);
