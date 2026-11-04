# A Rust server for every online game

Proposal, 2026-10-30. Nothing here is built. It replaces the Cloudflare Worker in `Server/`
with one Rust server on the Oracle Cloud ARM box. That server hosts every online table for
iOS and Android, on one ladder.

## The ten decisions

1. **The server is the host.** It deals with `scopa-rules`, runs the bots, owns the clock,
   early leave and forfeits, and sends each seat only its own `PlayerView`. Ratings are
   applied when the game ends, so phones stop reporting results.
2. **Today's wire stays.** The room socket's frames and Swift's `GameMessage`/`Envelope`
   JSON do not change. The server names itself as the host in `welcome`, so every phone is a
   guest. The 1.4 and 1.5 builds already know how to be one.
3. **The Worker becomes a proxy, not a second backend.** It forwards HTTP and WebSockets to
   the new domain. Old builds keep working on the same data, and no forced update is needed.
4. **SQLite, not Postgres.** D1 is SQLite, so the schema and queries port verbatim. `players`
   becomes the account table and keeps Game Center ids as account ids: no row is rewritten.
5. **Accounts are identities pointing at one player.** The identities are Game Center, Play
   Games v2 and a guest key. Old builds keep signing each request. New builds trade one
   signature for a bearer session.
6. **Phones only host Nearby and on-device games.** Game Center stops being a transport for
   ranked and cross-play. On iOS its invite sheet can still carry a room code.
7. **Three new crates.** `scopa-wire` holds the shapes, with golden fixtures written by Swift.
   `scopa-table` is `HostCoordinator` as a pure state machine. `scopa-server` is the axum
   binary. Each room and the queue is an actor, which is what a Durable Object was.
8. **Ranked gets an idle limit.** Ranked tables deal with `TurnClock.off` today
   (`TurnClock.swift:5`), so an opponent can stall forever. Free early leaves get a daily cap.
9. **The platform rivalry is a monthly tug-of-war (a Palio)** over cross-platform ranked
   games only. A win pulls the rope by the ladder points it earned, so an upset pulls
   hardest. It shows in the season board, the match-found moment and the summary. No lobby
   buttons are added, and the iOS app never names the other platform (guideline 2.3.10).
10. **Parity first, cross-play second.** M1 and M2 replace the Worker with nothing visible
    changing. M3 puts Android at server-hosted friend tables, the first cross-play. Push
    comes last.

## 1. What is online today

The Worker (`Server/src/index.ts`, about 30 routes, 116 tests) holds the boards, the ladder,
the account sync, presence, referral codes, coupons and gifts. It also runs two Durable
Object kinds: an opaque relay (`room.ts`) and one ranked `Line` (`rankedline.ts`).

| Mode | Meets through | Who deals |
|---|---|---|
| Friend table (code or link) | Worker room | the phone that opened it |
| Friend table via Game Center invite | GC invite whose group carries the room code (`Relay.inviteGroup`) | the opener's phone |
| Ranked 1v1 / 2v2 | Worker queue, GC `findMatch` as fallback | the phone that waited longer |
| Ranked against the house | nobody (`seatRankedStranger`) | the phone, reported on trust |
| Ranked duo | GC invite to a held table, then the queue as a pair (`follow`) | the leader's phone |
| Stake games | GC pool `wager/<stake>`, bots fill to four | a phone |
| "Find a table" with strangers | GC automatch (`OnlineSheet.swift:207`) | a phone |

## 2. Authority: the server deals

| | Today (a phone hosts, the Worker relays) | Server hosts |
|---|---|---|
| Hidden hands | The host phone holds the deck; a modified host sees every hand | The deck never leaves the server, and `GameEvent` carries nothing hidden |
| Moves | The host validates guests; nobody validates the host | The server validates every seat |
| Empty and dropped chairs | Played by the host's phone | Played by the server with `BotStrength::house`, which never searches |
| Clock | Each phone auto-plays its own seat, if the clock is on; ranked has none | The server plays `automatic_move` after the clock plus grace, with an idle limit in ranked |
| Result | Reports must agree, or one stands alone 10 min; a disagreement settles nothing; house games trusted | Applied once, in one transaction, at `GameEnded`; the record is stored |
| Reconnect | Guests rejoin; if the host's app dies, the game dies (`RejoinTicket`) | Every phone is a guest, so anyone can rejoin, the opener included |
| Seat hijack | Socket is `?player=&name=`; a second socket "replaces" the first (`room.ts`) | Bearer token on v2 sockets; v1 ranked sockets accept only the ids the queue paired |
| Early leave | The host judges by `lastSeen` plus a 10 s allowance | One clock: the server's |

What authority does not fix: assisted play (a bot advisor next to the app) and two accounts
farming each other. The Palio's per-pair cap addresses the second. The server's cost is
negligible (§8), and latency improves: phone → server → phones replaces phone → Worker →
host phone → Worker → phones.

## 3. Protocol

### Same socket, the server as host

`RelaySession` takes the host from `welcome.host` alone, not from the queue's pairing. If that
id is not one of the phones, every phone runs `GuestClient`. It sends `.join` until a lobby
comes, then plays and reacts. That is all a guest does, so **1.4 and 1.5 sit at a
server-hosted ranked table unchanged**. Frames stay as in `room.ts`: text, JSON, at most
64 KB going up, and the envelope carried as a string.

```jsonc
// down, once per connection; "present" must list the server (see below)
{"type":"welcome","you":"gc:G:1234","host":"srv","capacity":2,
 "present":[{"id":"srv","name":"Scopa"}],"mode":"hosted","proto":2}

// up: a guest's move, sealed exactly as today
{"to":"host","data":"{\"from\":\"gc:G:1234\",\"message\":{\"play\":{\"_0\":
  {\"seat\":1,\"card\":{\"rank\":7,\"suit\":\"coins\"},\"captures\":[{\"rank\":7,\"suit\":\"cups\"}]}}}}"}

// down: this seat's view; events go to everyone
{"type":"relay","from":"srv","data":"{\"from\":\"srv\",\"message\":{\"view\":{\"_0\":{…PlayerView…}}}}"}
{"type":"left","player":"a_01J…"}   {"type":"joined","player":"…","name":"…"}
```

The message shapes are Swift's synthesised `Codable`: `{"case":{"_0":…}}` for an unlabelled
payload, labelled keys (`reacted`), and `{}` for none (`{"forfeit":{}}`). `scopa-rules`
already writes these shapes for `GameEvent` and `Phase`.

**Three details old builds depend on:**

- **The server must list itself in `welcome.present`.** On a reconnect,
  `RelaySession.leftMeanwhile` treats a host missing from `present` as gone and synthesises
  `.leave(host)`. Before the deal, `Departure.of` turns that into `.leave`
  (`TableStore.swift:3290`), which throws the guest out of the waiting room.
- **`lobby.host` is a pseudo-player** `{id:"srv", name:<opener>}` that is not in `players`.
  A human dropping is then never "the host went", while "X's table" and "X closed the
  table" still read right.
- **`packedRecord` is raw DEFLATE.** Apple's `.zlib` is RFC 1951 with no header, so use
  `flate2::DeflateEncoder`. Pack only above `Wire.plainLimit` (40,000 bytes).

The server also does what the host phone did with timers:

- It deals the next round itself after about 10 s, since `RoundSummary` only gave the host
  that button. New builds may send `ready` to deal sooner.
- It holds its bots about 3 s for the match-found moment.
- It sets `gameID`, `houseStep` and `leftEarly` on the lobby, which guests already read
  (`TableStore.swift:3185`).

Old builds will still post `/v1/ranked` or `/v1/ranked/house` for a hosted game. The server
answers with the rank and ignores the report, because the `game_id` is already in
`ranked_games`, so `settleOnLadder` matches on its first poll.

### New messages, new builds only

A hosted friend table needs someone to set it up, so it gets an owner. Old builds drop an
envelope they cannot decode (`RelaySession.handle`). They are never owners anyway, since they
open v1 relay rooms.

```swift
// guest → server, from the table's owner
case configure(TableSettings)   // teams, turnClock, targetScore, primiera, ties, house
case addBot, removeBot(PlayerID), teamUp(PlayerID), start, playAgain
case ready                       // any seat: done with the round summary
case goTo(String)                // server → a duo party: the table the queue made (§6)
```

New optional fields, which old decoders ignore:

- `Lobby.owner` and `Lobby.hosted`
- `Player.platform`, stamped by the server from the session and never taken from a phone
- in the queue's `Pairing`: each opponent's `standing` and `platform`, plus `houseStep`.
  This retires the 2.5 s `lookUpRanks` wait.

### Versioning

- **Additive only, as today.** The server never sends a case to a build too old to know it.
- **Version header.** Every request carries `X-Scopa-Client: ios/1.6 (14)` or
  `android/0.3 (7)`, beside the existing `X-Scopa-Ladder`. Below a minimum the server answers
  `426 {"error":"update"}`, and the socket closes with code 4026. 1.6 must show that card:
  `StoreVersion` can nag but cannot force.
- **Socket close codes:** 4000 table closed, 4001 unauthorised, 4009 full, 4026 update.
- **Route families.** `/v1/*` keeps today's JSON exactly. `/v2/rooms` and its socket are
  hosted rooms behind a bearer token. New routes go under `/v2`.

### The transition: proxy, not both, not a forced update

1.4 and 1.5 hardcode `scopa-ladder.quentin-vedrenne.workers.dev`. Running both backends would
split the ladder, and the app has no kill switch. At cutover the Worker becomes:

```ts
export default { fetch(req: Request) {
  const url = new URL(req.url); url.hostname = NEW_HOST;
  const fwd = new Request(url, req);
  fwd.headers.set("X-Forwarded-Host", new URL(req.url).host);
  fwd.headers.set("X-Client-IP", req.headers.get("CF-Connecting-IP") ?? "");
  return fetch(fwd);             // WebSocket upgrades pass through too
}};
```

- **Links:** invite links are built from the request origin (`${url.origin}/j/${code}`). For
  v1 callers the server must build them on the forwarded host, the only one an old
  entitlement knows.
- **Client IP:** trust the forwarded IP only with a shared secret header the proxy adds.
  Otherwise rate limits see every old build as one Cloudflare address.
- Retire the proxy once traffic from below 1.6 is near zero, counted by `X-Scopa-Client`.

## 4. Identity and accounts

**Model.** An account is a `players` row. Rows from D1 keep their id, the `gamePlayerID`, so
ratings, profiles, ledger, codes and gifts are untouched. New accounts get `a_<ULID>`. An
`identities(provider, subject) → account` table points at them:

- **`gc`:** verified as `gamecenter.ts` does. Fetch the certificate from `*.apple.com`, take
  the SPKI, and check RSA-PKCS1-SHA256 over id, bundle, timestamp and salt, trying both
  `teamPlayerID` and `gamePlayerID`. In Rust: `x509-cert` with `rsa`, or `ring`. Cache
  certificates by URL for a day.
- **`pgs`:** Play Games Services v2. The app calls `requestServerSideAccess(serverClientId)`;
  the server trades the code at Google's token endpoint, using an OAuth secret that lives
  only on the box, then reads `games/v1/players/me`. Prefer it to Sign in with Google: it is
  automatic like Game Center and gives a gamer name.
- **`guest`:** a 32-byte secret kept in the Keychain or Keystore; the server stores its hash.
  Guests can play friend tables. Ranked needs `gc` or `pgs`.

**Sessions.** `POST /v2/session {provider, proof}` returns `{token, account, expiresAt}`. The
token is opaque, stored hashed, lasts 30 days, and refreshes silently. Signed `/v1` routes
accept the old in-body `identity` or a bearer token through one extractor (`Caller`).

**Table ids.** Game Center accounts keep sitting down as `gc:<gamePlayerID>`; other accounts
sit as their account id. `/v1/players/{id}/rank` resolves both, as old builds'
`loadOpponentRanks` needs.

**Linking two devices.** Settings shows a six-character code valid for ten minutes. The other
device, signed in with its own identity, enters it, and its identity is re-pointed. Profile
and ledger then merge as they already do between an iPhone and an iPad. Android's `Profile.kt`
already writes `ScopaProfile`'s JSON: pin that with a shared fixture. If both accounts have
ranked games, the phone asks which to keep, and the other is marked `merged_into`.

**Friends across platforms.** Game Center friends cover iOS only, Play Games friends Android
only. Add a mutual `friendships` table. It fills from a tap on the end-of-game summary or on
Your record's rivals ("Add Marco"), or from a friend link. iOS keeps sending GC friend ids
with presence, and the server takes the union.

**Account deletion.** Apple (5.1.1(v)) and Google Play both require it once an app creates
accounts, and guest and Play Games accounts are created here. Add `DELETE /v2/account` and a
Settings row. Referral codes (`FriendCode.swift`) are not friendship and move over unchanged.

## 5. Data

**SQLite with sqlx, in WAL mode, one file on the box.**

- D1 is SQLite: `json_each`, `json_patch`, `INSERT OR IGNORE` and `ON CONFLICT` all carry
  over, and the Worker's tests can run on the real schema.
- One box, tiny volumes, and backups are files.
- Postgres buys nothing until there are several servers.
- Commit sqlx's offline query data (`cargo sqlx prepare`), so CI builds without a database.

| D1 table | Becomes |
|---|---|
| `players` | the account table, plus `created_at`, `deleted_at`, `merged_into` |
| `ratings` | same, plus `house_losses`: house relief moves to the server from `HouseRelief.swift` |
| `season_finishes` | same, written by a job at 00:00 UTC on the 1st, which makes Campioni places exact |
| `ranked_games` | same: the settle log |
| `ranked_reports` | kept for phone-hosted v1 games only, dropped at the minimum-version cutoff |
| `house_games` | same, counted at the deal |
| `daily_results`, `weekly_results`, `campaign_progress`, `campaign_road` | same |
| `profiles`, `ledger_entries` | same, keyed by account, now cross-platform |
| `presence`, `presence_friends` | dropped: presence moves to memory, with no write per beat |
| `friend_codes`, `coupons` and their `_uses` | same; the tools call `ssh box scopa-server admin …` instead of wrangler |
| `card_gifts` | same; the recipient can be any account |

New tables (sketch):

```sql
CREATE TABLE identities (
  provider TEXT NOT NULL CHECK (provider IN ('gc','pgs','guest')),
  subject  TEXT NOT NULL,                 -- gamePlayerID, PGS player id, sha256(guest key)
  account  TEXT NOT NULL REFERENCES players(id),
  platform TEXT NOT NULL CHECK (platform IN ('ios','android')),
  created_at TEXT NOT NULL, last_seen TEXT NOT NULL,
  PRIMARY KEY (provider, subject));
CREATE TABLE sessions (token_hash BLOB PRIMARY KEY, account TEXT NOT NULL REFERENCES players(id),
  platform TEXT NOT NULL, client TEXT, created_at TEXT NOT NULL, expires_at TEXT NOT NULL);
CREATE TABLE link_codes (code TEXT PRIMARY KEY, account TEXT NOT NULL, expires_at TEXT NOT NULL);
CREATE TABLE friendships (a TEXT NOT NULL, b TEXT NOT NULL, since TEXT NOT NULL,
  PRIMARY KEY (a, b), CHECK (a < b));
CREATE TABLE games (                      -- every server-hosted game
  game_id TEXT PRIMARY KEY, kind TEXT NOT NULL,   -- friends | ranked | house | duo | stake
  format TEXT, seed INTEGER NOT NULL, started_at TEXT NOT NULL, ended_at TEXT,
  seats TEXT NOT NULL,                    -- JSON [{id, account, platform, side, bot}]
  outcome TEXT,                           -- finished | called_off | forfeit
  winner_side INTEGER, record BLOB);      -- zstd(GameRecord JSON), ~16 KB raw
CREATE TABLE table_snapshots (code TEXT PRIMARY KEY, game_id TEXT, lobby TEXT NOT NULL,
  record BLOB, updated_at TEXT NOT NULL); -- restored on start, so a deploy is a blip
CREATE TABLE early_exits (account TEXT NOT NULL, day TEXT NOT NULL, count INTEGER NOT NULL,
  PRIMARY KEY (account, day));
CREATE TABLE palio_games (game_id TEXT PRIMARY KEY, season TEXT NOT NULL,
  winner_platform TEXT NOT NULL, pull INTEGER NOT NULL, ios TEXT NOT NULL, android TEXT NOT NULL,
  day TEXT NOT NULL);
CREATE TABLE push_tokens (account TEXT NOT NULL, platform TEXT NOT NULL, token TEXT NOT NULL,
  updated_at TEXT NOT NULL, PRIMARY KEY (account, token));   -- M7
```

**Determinism.** A table's seed decides all its randomness. Round *n* is dealt from
`SeededGenerator(hash(seed, n))` via `start_round_with`. Bot move *k* draws from
`SeededGenerator(hash(seed, "bot", k))`. The seed and the record then rebuild a table
exactly, both after a restart and for a disputed game.

**From D1.** First, compare the live D1's `sqlite_master` with `schema.sql`; the notes show
014 and 015 pending at times. Bring it level, minding 012's ordering trap and the `ALTER
TABLE`s that cannot run twice. Then:

1. Write routes answer 503 for a few minutes. Old builds read that as "the ladder is not
   answering".
2. `wrangler d1 export scopa --remote --output scopa-d1.sql`, kept out of the repo.
3. `sqlite3 scopa.db < scopa-d1.sql`, then drop any `_cf_*` tables.
4. `scopa-server migrate`: baseline (today's `schema.sql`), the new tables, and
   `identities` backfilled with `('gc', id)` for every player.
5. Copy to the box, start it, and flip the Worker to the proxy.

Live rooms and queue entries are lost, so pick a quiet hour.

**Backups:**

- Litestream streams the WAL to OCI Object Storage (S3-compatible, within the free 20 GB).
- A nightly `VACUUM INTO` compressed with zstd, kept 30 days.
- A monthly copy outside Oracle, so losing the account does not lose the backups.
- A `VACUUM INTO` before every deploy's migrations.
- Rehearse a restore once per milestone.

## 6. Matchmaking and rooms

The process has one actor per table and one for the queue: a tokio task that owns a
`scopa_table::Table` and an inbox, and runs `select!` over messages and the next deadline.
That is the Durable Object model, in-process.

| Mode | On the server |
|---|---|
| Friend table | `POST /v2/rooms`: the same four-letter code and `/j/CODE` link. The owner configures, adds bots, starts and plays again; ownership passes on if the owner leaves before the deal. v1 relay rooms stay for old builds, and cross-play too: an Android guest can sit at an old iPhone's relay table. |
| Ranked 1v1 / 2v2 | Port `Line` and its 21 tests unchanged; a pairing opens a **hosted** room. Old builds keep polling `/v1/ranked/queue`. Drop the GC fallback from new builds: it splits pools by build and cannot cross-play. |
| Against the house | New builds play it on the server at `BotStrength::house(house_step, house_losses)`, with bots named from `Presence.people`. Assert in a test that the house never searches, at every step. The 15-a-day limit is checked at the deal. Old builds keep their local game and the trusted `/v1/ranked/house` until the cutoff. |
| Duo | The leader opens a party room of two and invites by link, in-app invite or the GC sheet carrying the code. The party seeks as one. Paired, the server sends `goTo(code)`; otherwise house bots fill the table at the leader's word. Old builds keep the GC held table and `follow`, and still meet new pairs in the same `Line`. |
| Duo against duo | Two parties per table, partners opposite (`seatPartners`) |
| Stake | A queue format `stake/<tier>`, a 20 s search, bots up to four. Who writes the payout is an open question (§10). |
| GC "Find a table" | Retire it, or fold it into a casual queue (§10) |

**Clock and leaving, judged by one clock:**

- Turn: the table's clock plus 3 s, then the server plays `automatic_move`.
- Ranked with no clock: the server plays for a seat after 60 s. After three in a row, the
  bot covers the seat until a move or a `join` arrives.
- Drop: the seat is held all game. The bot plays it on its turn, and `playerReturned` goes
  out on return.
- Early leave: a human gone within 120 s of the first deal sets `lobby.leftEarly`. Nobody's
  rating or run moves, and the rest play on unrated. The 10 s allowance is no longer needed.
  The first three early leaves a day are free (`early_exits`); after that a leave is a loss.
  That closes the reroll abuse noted on 10-17.
- Forfeit past the window: that side loses at once, and the table plays on unrated.

**Countdown and match found.** The countdown stays a client timer: the house is offered at
5 s, and the search runs 30 s solo or 60 s for a duo, driven by the poll's `searching` as
today. The pairing now carries names, standings, platforms and `houseStep`. The 2.7 s moment
draws without a ladder lookup, while the server deals and holds its bots about 3 s.

**Presence and invites.** The heartbeat stays HTTP, every 60 s while the app is in front, so
no socket is held for it (battery). The server keeps it in memory, mutual as in
`presence.ts`. Answers gain friends' platforms and pending in-app invites
(`POST /v2/invites {to, room}`). An open app hears an invite within a beat; beat every 15 s
while a lobby sheet is up. Push for closed apps is M7.

**Links:**

- iOS: the AASA on the new domain, and the entitlement lists both domains.
- Android: `assetlinks.json` with the release key's fingerprint, and an `autoVerify` filter
  on `/j/*`.
- The `/j/` page gains the App Store link (id `6810455597`, blank in `invite.ts`) and the
  Play link.

## 7. Leaderboards and the Palio

**Ported as SQL, unchanged in shape:** the season board (top 50), Gran Maestro (top 100,
Campioni being the top 10 with at least 300 points), daily, weekly, campaign and the wheel
strip. `standing(rating, grand)` keeps its cap for builds without `X-Scopa-Ladder: 2`.

The server uses `scopa_rules::ranking` directly, which ends `ranking.ts`'s "change one,
change both" mirror. New builds read the friends board from `/v2`, built from friendships
plus the GC ids iOS sends. The `/v1` POST stays for old builds.

### Apple vs Android, made fair

iOS has far more players, so any total would measure installs. Count only games where the
platforms meet:

- **A counted game** is a finished ranked game with people on both sides, each side's humans
  on one platform, and the sides on different platforms. House bots take their human's
  platform. Called-off games and mixed duos do not count.
- **The pull** is the ladder points the winner earned, before the run bonus
  (`ranking::change(…, streak: 0)`). That is 20 for an even game, 30 for beating someone
  above you, 12 or 5 for beating someone below, capped at 40. Upsets pull hardest, and
  farming beginners barely moves the rope. The ladder already encodes this fairness, so
  there is nothing new to tune.
- **Anti-farming:** at most 3 counted games a day between the same two accounts.
- **The season** is the ranked month, and the rope shows each side's share of the pull.
  Every counted game has one player from each side, so ten thousand iPhones against fifty
  Androids still only counts their games together. Under 30 counted games the board says
  "too early to call", and nobody wins that month.
- **Extras and prize:** the top three pullers per side, your own pull, and a history line
  ("Mela 3, Verde 1"). The winners' players wear a small banner on their seat mark next
  month: cosmetic only, never a battle pass.

**Naming.** Guideline 2.3.10 forbids naming or showing other mobile platforms in the app,
unless there is approved interactive functionality. Cross-play arguably qualifies, but do
not bet a release on it. Make the sides two contrade of a Palio, **Mela** and **Verde**,
with banners in house colours and no logos. The iOS build never says "Android", and Android
names the sides the same way.

**Where it shows, without lobby buttons:**

- a "Palio" tab in `SeasonBoardSheet`, beside Everyone and Friends, behind the existing
  "The season's ladder" row in the Ranked sheet
- both banners on the match-found moment of a cross-platform table
- one summary line under the rank change ("+20 to the rope for Mela")
- one page in the season-end ceremony

## 8. Ops

**Scale.**

- **Today:** the notes show low thousands of ad requests over the measured window, an
  interstitial after every game, and friends repeatedly failing to meet in the queue. That is
  tens of concurrent players at peak.
- **Design target:** 1,000 sockets and 250 tables with no tuning.
- **Throughput spike** (scratch crate outside the repo, this Mac under load average ~12):
  - One thread plays **~1,380 whole two-seat games a second** at Gran Maestro house
    strength, record replay included: about 160 moves a game and 220k bot moves a second.
  - Adding a JSON `PlayerView` per seat per move, as `HostCoordinator` sends: 650 games a
    second for two seats, 380 for four.
  - Hard (searching) bots: ~10 games a second. The house never searches.
- **CPU:** a table moves every 2–3 s, so one A1 core covers thousands of tables even at a
  third of this Mac's speed.
- **Bandwidth:** about 450 KB per two-seat game and 950 KB per four-seat game, uncompressed,
  since every view repeats the configuration. A thousand games a day is under 1 GB, against
  10 TB a month free.

**Box.** Always Free, as I know the terms (check the current page):

- A1 quota: 4 OCPU and 24 GB in total, 200 GB of block storage, 20 GB of object storage,
  10 TB of egress a month.
- Run production on 2 OCPU / 12 GB; the rest can host staging or Belote.
- Oracle reclaims *idle* Always Free instances, and a quiet game server can look idle.
  Upgrade the tenancy to Pay As You Go, which still bills nothing within the limits.

**Domain.** A subdomain of yours, for example `scopa.quentinvedrenne.com`. Every place that
names the Worker today:

- `Scopa/Game/Ladder.swift:13`: `baseURL`, which also feeds `Relay` and `RankedQueue`
  (`TableStore.swift:1336`, `:1818`), `Coupon.swift:47`, `GiftPost.swift:50/60/80`,
  `FriendCode.swift:32` and `LobbyView.swift:603`
- `Scopa/Game/Postbox.swift:11`: the support page
- `Scopa/Scopa.entitlements:7`: `applinks:` (add the new domain, keep the old)
- `Tools/StoreMetadata/copy.swift:20,24`: privacy and support URLs pushed to App Store Connect
- `Docs/AppStoreSubmission.md:13,26,27`, and `Server/README.md:18`, which is generic
- derived from the host rather than written down: invite links (`url.origin`) and
  `Relay.link(to:)`

**Front door.**

- Cloudflare DNS, proxied: it hides the box, absorbs floods, carries WebSockets on the free
  plan, and re-points to a rebuilt box in a minute.
- Caddy on the box for automatic TLS, `reverse_proxy 127.0.0.1:8080`.
- The security list admits only Cloudflare's ranges.
- Clients already ping every 25 s, inside Cloudflare's 100 s idle cutoff.

**Process.**

- One systemd unit: a dedicated user, `StateDirectory=scopa`, `Restart=always`,
  `LimitNOFILE=65536`, `ProtectSystem=strict`, and secrets in an `EnvironmentFile` outside
  the repo.
- On SIGTERM the server snapshots every table and restores them on start. Phones reconnect
  within `RelaySession`'s backoff of 12 tries, about two minutes.

**Build and deploy.**

- **Verified here:** `cargo zigbuild --target aarch64-unknown-linux-gnu.2.28` builds the
  whole intended stack (axum with WebSockets, tokio, sqlx with bundled SQLite, reqwest with
  rustls, `scopa-rules`) in 72 s cold with three jobs, into a 5.3 MB binary.
- Recommended: a manual `deploy-server.yml` on GitHub's native `ubuntu-24.04-arm` runner,
  free for public repos, mirroring `deploy-worker.yml`. It runs the tests, builds, copies the
  binary over SSH with a forced-command key, and restarts.
- Migrations ship inside the binary (`sqlx::migrate!`) and run at start. That ends D1's
  "migration before code" ordering.

**Logs and metrics.**

- `tracing` writes JSON to journald.
- `/metrics` (Prometheus format) is served on localhost only: sockets, tables, queue length,
  games, settle latency and errors.
- An external uptime check hits `/v1/health`.

**Abuse.**

- Per-IP token buckets on HTTP (`tower_governor`).
- 64 KB frames and 5 messages a second per socket, down from 40.
- 4 sockets per account; room opens limited per IP; one queue poll a second.
- 10 code redemptions an hour per account: coupons are guessable words like NATALE.
- Guest names capped at 40 characters and checked against a short deny list.

**Push.** Later, in M7. Links, in-app invites and the GC sheet carry invites until then. It
needs an APNs `.p8` key (the `a2` crate), an FCM HTTP v1 service account, `push_tokens`, and a
permission prompt in each app.

## 9. Crates and milestones

```
Rust/
  scopa-rules/    unchanged
  scopa-wire/     GameMessage, Envelope, Lobby, Reaction, room frames, /v1 and /v2 bodies.
                  serde only; golden fixtures written by golden-gen from Swift
  scopa-table/    HostCoordinator as a pure state machine, no tokio:
                  Table::handle(now_ms, Input) -> Vec<Output>
                  Input  = Joined | Left | Message(from, GameMessage) | Tick
                  Output = Send(Recipient, GameMessage) | WakeAt(ms) | Ended(Result)
  scopa-server/   axum binary: http/ ws/ rooms/ queue/ ladder/ auth/ presence/ admin/
                  migrations/ (0001 = Server/schema.sql), deploy/ (unit, Caddyfile, litestream.yml)
  scopa-mobile/   + re-exports scopa-wire, so Android never re-implements Swift's JSON
```

The seams are where a milestone can stop. `scopa-wire` and `scopa-table` have no I/O and are
tested exhaustively; the server is plumbing. For each milestone, Claude scaffolds the types,
module skeletons and failing tests ported from TypeScript or Swift; you write the bodies;
Claude reviews.

| # | Milestone | Server | iOS | Android |
|---|---|---|---|---|
| M0 | Groundwork (S) | Box, Caddy, systemd, DNS, CI deploy. `/v1/health`, `/privacy`, `/support`, the AASA, `/j/`, assetlinks. `scopa-wire` with fixtures for every `GameMessage`. | none | none |
| M1 | Ladder parity (L) | Every non-room `/v1` route with identical JSON. Game Center verification and `Caller`. The baseline schema, the 116 Worker tests ported, the D1 import tool. Tested against a D1 copy. | none | none |
| M2 | Rooms, queue, cutover (M) | v1 relay rooms and `Line`. The proxy, proven first on a spare host with a relay game through it. The cutover runbook. **Rust is now the backend.** | 1.6: new `baseURL`, support URL, entitlement and store URLs; `X-Scopa-Client`; the update card | none |
| M3 | Hosted friend tables, first cross-play (L) | `scopa-table` (`HostCoordinator`, its tests, the reconnect races). `/v2/rooms`. Guest and GC sessions. Owner messages, auto-deal, clock, snapshots. | Open hosted rooms. A `RemoteHost` backend turns the owner's calls (`setTeams`, `addBot`, `startGame`…) into messages. "Next" for everyone (`ready`). | An OkHttp socket mirroring `RelaySession` (backoff, ping, rejoin), a guest client over `scopa-wire`, open/join by code and App Link, a guest session |
| M4 | Accounts across platforms (M) | Play Games exchange, linking, friendships, presence v2, in-app invites, account deletion | Bearer session; link-device and delete rows in Settings; friends merged with GC | Play Games v2 sign-in, profile and ledger sync (`Profile.kt` is ready), friends, presence |
| M5 | Hosted ranked (L) | Solo, house, duo party, duo against duo. Settle at game end. Early leave, forfeit and the idle limit. Old reports become no-ops. | Drop phone-hosted ranked, the GC fallback and the local house game. Duo through a party room. | Ranked search, ranks, boards (port the `Ladder` types), match found |
| M6 | Palio (S) | `palio_games`, pull, caps, board, season job | Palio tab, banners, summary line | same |
| M7 | Push and cleanup (M) | APNs, FCM, `push_tokens`. Raise the minimum version. Drop `ranked_reports` and the trust paths. | Notification permission, token, invites | FCM |

M1 is the biggest, about 3,700 lines of TypeScript to port. Split it by route family (boards,
ranked, account, codes and gifts) and each piece can merge on its own weekend.

## 10. Risks and open questions

1. **One box is a single point of failure.** Online play goes down with it, as it does in a
   Worker outage today, minus the GC fallback. *Recommend:* accept it. Pay As You Go,
   rehearsed restores, a rebuild script in `deploy/`, Cloudflare DNS to re-point quickly.
2. **The proxy is unproven.** WebSocket passthrough and the free plan's limits on long-lived
   proxied sockets need checking. *Recommend:* make it M2's first spike. If it fails, keep
   the Worker relaying rooms for old builds while the data moves.
3. **The `HostCoordinator` port must keep its behaviour:** pacing, holds, and 26 fixed races.
   *Recommend:* port Swift's tests to the state machine, then run the two-phone checklist on
   devices before M3 ships.
4. **Swift and serde could drift on the wire.** *Recommend:* golden-gen fixtures for every
   message, run in CI on both sides.
5. **Which domain, and where its DNS lives.** *Needs you;* the suggestion is
   `scopa.quentinvedrenne.com` behind Cloudflare.
6. **Who survives when both linked accounts have ranked history.** *Recommend:* the phone
   asks, and the other account is archived for 90 days, not deleted.
7. **The early-leave cap.** *Recommend:* 3 a day, then a leave counts as a loss.
8. **The ranked idle limit.** *Recommend:* 60 s, then the server plays the seat; after three
   in a row, the bot takes it.
9. **Stake games.** *Recommend:* move them to the server queue in M5 and let the server write
   the payout (`wager/<gameID>`). That changes who the economy trusts, so it is your call.
10. **GC "Find a table".** *Recommend:* retire it in M5. One queue fills faster than two.
11. **Palio naming.** *Recommend:* Mela and Verde, with no platform names in the iOS build.
    Confirm you accept losing the literal "Apple vs Android".
12. **Privacy.** There is new data: platform, a server-side friend graph, IP logs and push
    tokens. *Recommend:* update `privacy.ts`, the App Store labels and Play's Data safety
    form with M4, and keep IP logs 14 days.
13. **Belote on the same server.** *Recommend:* design for it (one database file per game,
    routed by host name), but build nothing until Scopa's cutover is done.
14. **The daily deal and campaign stay on trust.** *Recommend:* later, accept an optional
    `GameRecord` on `/v1/daily` and replay it from the day's seed. It is cheap with
    `scopa-rules`, and it closes the README's "a modified app could post a false margin".
