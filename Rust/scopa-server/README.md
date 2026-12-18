# scopa-server

Scopa's game server: one Rust binary and one SQLite file on the Oracle Cloud ARM box,
replacing the Cloudflare Worker in `Server/`. The plan is `Docs/MultiplayerServer.md`; this
is its milestones M0–M2, a drop-in replacement for the Worker that nothing on a phone can
tell apart from it.

| Milestone | State |
|---|---|
| **M0** groundwork | `scopa-wire` (the wire, held to Swift's own fixtures and to the Worker's answers), this crate (axum, tokio, sqlx with bundled SQLite, migrations built in, `scopa.toml` + `SCOPA_*` env, JSON logs, `/health` and `/v1/health`, `/metrics` on loopback), the privacy, support and invitation pages, the AASA and `assetlinks.json`, the deploy kit in `deploy/` |
| **M1** ladder parity | every non-room `/v1` route, Game Center verification as `gamecenter.ts` did it, the 128 Worker tests ported, a 166-step replay of the Worker's own answers, `import-d1` |
| **M2** rooms and queue | v1 relay rooms as actors on `room.ts`'s wire, the ranked `Line` and its queue routes, rooms kept across restarts, the proxy Worker in `Server/proxy/`. Not yet done: the spike through Cloudflare and the cutover itself, which are the owner's (see `deploy/README.md`) |

## Run it here

```sh
cd Rust
CARGO_BUILD_JOBS=4 cargo test -p scopa-server -p scopa-wire        # 138 + 10 tests, a few seconds once built
SCOPA_LOG_FORMAT=pretty RUST_LOG=debug cargo run -p scopa-server     # serves 127.0.0.1:8080, ./scopa.db
curl localhost:8080/v1/health                                        # {"ok":true}
curl -X POST localhost:8080/v1/rooms -d '{"host":"gc:1","name":"Ada"}'
curl localhost:9090/metrics
```

`^C` stops it. Subcommands (`scopa-server --help`):

- `serve` (the default): migrate, put open tables back, serve. SIGTERM stops it cleanly.
- `migrate`: run the built-in migrations and stop.
- `backup <file>`: `VACUUM INTO`, a consistent copy while it serves.
- `import-d1 <export.sql|export.json> [--into <db>] [--force]`: the live D1 into a database file
  (below).

`--config <file>` (or `SCOPA_CONFIG`) reads settings; without it the defaults in
`scopa.toml` hold. Environment variables override the file: `SCOPA_LISTEN`,
`SCOPA_METRICS_LISTEN`, `SCOPA_DATABASE`, `SCOPA_PUBLIC_URL`, `SCOPA_PROXY_SECRET`,
`SCOPA_LOG_FORMAT`, `SCOPA_BUNDLE_ID`, `SCOPA_MAX_SIGNATURE_AGE_SECONDS`; `RUST_LOG` picks
the log level.

On the box: `deploy/README.md` (first-time setup of the instance, deploys, backups, the
restore drill and the cutover runbook). In short, after provisioning:

```sh
brew install zig && cargo install cargo-zigbuild                     # once
SCOPA_HOST=ubuntu@<box> Rust/scopa-server/deploy/deploy.sh            # build, copy, back up, restart, check
ssh ubuntu@<box> journalctl -u scopa-server -f
```

The cross-compile (`cargo zigbuild --release --target aarch64-unknown-linux-gnu.2.28 -p
scopa-server`) takes about two minutes on this Mac under load, and makes a 7.5 MB stripped
binary that needs glibc 2.28 at most (Oracle Linux 8+, Ubuntu 20.04+).

## Decide before going live

Every one of these is a key in `scopa.toml`, set to `Docs/MultiplayerServer.md`'s
recommendation and marked `DECIDE` there:

| Key | Default | Question (§10) |
|---|---|---|
| `public_url` | `https://scopa.example.com` | 5: which domain, and its DNS on Cloudflare. Also in the `Caddyfile`, `Server/proxy/wrangler*.toml`, and, in 1.6, `Ladder.baseURL`, `Postbox.swift`, the entitlement and the store URLs |
| `links.app_store_url` | empty (the page says "on the App Store") | the `/j/` page's button, e.g. `https://apps.apple.com/app/id6810455597` |
| `links.android_cert_sha256` | empty | the Android release key's fingerprint, for App Links |
| `ranked.idle_limit_seconds`, `idle_turns_before_bot` | 60, 3 | 8: the ranked idle limit (used from M5) |
| `ranked.free_early_leaves_per_day` | 3 | 7: the early-leave cap (used from M5) |
| `palio.sides` | `["Mela", "Verde"]` | 11: the Palio's names; the iOS build never names the other platform (used from M6) |
| `clients.minimum_ios_build`, `minimum_android_build` | 0, 0 | when to send old builds the update card (426 / close 4026); 0 lets everyone in |

Also yours, outside this file: stake payouts (§10.9), the GC "Find a table" retirement
(§10.10), the privacy page update for M4 (§10.12; it is the Worker's text, byte for byte,
until then), and the proxy secret (made by `deploy/provision.sh`, never in the repository).

## What is the same, and what is not

The same, and tested to be (`tests/parity.rs`): every status, content type, cache header and
body of a 155-step session recorded from the Worker's own code by
`tests/parity/record-worker.ts` (into `scopa-wire/tests/golden/worker-v1.json`), every route
and refusal the app can meet included, and the pages byte for byte. The SQL is the Worker's
as written (D1 was SQLite), foreign keys enforced as D1 enforced them. The ladder maths is
`scopa_rules::ranking` itself, so `ranking.ts`'s "change one, change both" mirror is gone.
The relay speaks `room.ts`'s frames, including its quirks: a reconnect replaces the old
socket without a `left`, `welcome.present` lists everyone else, 40 frames a second per socket,
64 KB a frame, tables swept 30 minutes after the last person left and 12 hours after opening.

Different on purpose:

- **Presence is in memory**, as the design says: no write per beat. A restart forgets who is
  about until their next beat (a minute). A beat refreshes the player row only when its name
  changed or it is five minutes old, which keeps `/v1/online` counting the same.
- **Open tables survive a restart** (`relay_rooms`): a deploy is a blip, and phones come back
  to their seat within `RelaySession`'s backoff. The Worker's queue state does not survive
  (phones simply poll again).
- **A silent socket is closed after 90 s** (the app pings every 25 s); Cloudflare used to
  notice dead sockets for the Worker.
- **Invitation links follow the caller's host**: through the proxy, an old build's link stays
  on the Worker's host, the only one its entitlement opens.
- Added: `/health`, `/.well-known/assetlinks.json`, `/metrics` (loopback only), the
  `X-Scopa-Client` gate (off), a 4 MB body limit (413), and `import-d1`.
- A body the app never sends (a number where the Worker expected a string, say) may be
  refused with a different status than the Worker's TypeError gave; every body the app does
  send is answered the same.

## Moving the data from D1

`import-d1` reads `wrangler d1 export` output (or JSON: `{"table": [rows]}`, each table's
value either the rows or `wrangler d1 execute --json`'s answer), drops Cloudflare's `_cf_*`
tables, brings an older schema level (001/004/014's columns where missing, then 012 for a
board still counted in thirty and 015 for one checked at thirty-six, in that order, from the
Worker's own files in `legacy/`), runs the migrations (0003 widens the board to the third
road's 114 tables as the Worker's 016 does, 0004 to La Superba's 120 as its 017 does, 0005
to the fourth road's 138 as its 018 does, and 0006 to Le Feste's 144 as its 019 does, whether
D1 ran them or not; rows past 114 wait outside the board while 0003, 0004 and 0005 run), checks
every table against a fresh baseline and `PRAGMA integrity_check`, reports rows per table and
orphaned rows, and only then renames the file into place. It never overwrites a file without
`--force`.

The owner exports (never run against production from here):

```sh
cd Server && npx wrangler@4 d1 export scopa --remote --output ~/scopa-d1.sql     # outside the repository
scopa-server import-d1 ~/scopa-d1.sql --into /var/lib/scopa/scopa.db              # on the box, server stopped
```

The whole cutover, proxy included, is in `deploy/README.md`.

## Layout

```
src/
  main.rs        CLI: serve, migrate, backup, import-d1
  http.rs        the router, the Worker's path habits, the version gate, client addresses, links
  state.rs       what routes share; config.rs, db.rs, time.rs, error.rs, body.rs, metrics.rs
  gamecenter.rs  Game Center signatures: Apple's certificate, SPKI, RSA PKCS#1 SHA-256 (ring)
  ladder/        one module per family: daily, weekly, ranked (+ season, granmaestro, ranking),
                 account, codes, coupons, gifts, campaign, wheel
  presence.rs    friends online, in memory
  rooms/         relay tables: code.rs, room.rs (the actor), mod.rs (registry, HTTP, sockets)
  queue/         the ranked queue: line.rs (pure, from rankedline.ts), mod.rs (routes)
  pages.rs       privacy, support, /j/, the association files; assets/ holds the pages
  import.rs      import-d1
migrations/      0001 = Server/schema.sql verbatim, 0002 = relay_rooms, 0003 = the Worker's 016
                 (the campaign's 114 tables), 0004 = the Worker's 017 (the campaign's 120
                 tables), 0005 = the Worker's 018 (the campaign's 138 tables), 0006 = the
                 Worker's 019 (the campaign's 144 tables); built into the binary
legacy/          the Worker's D1 migrations the import (and its tests) still use
deploy/          systemd, Caddy, deploy.sh, provision.sh, Litestream, backups, README
tests/           worker/ (the 128), parity.rs, tables.rs, import.rs, parity/record-worker.ts
```

Migrations are additive only, and a binary ignores migrations newer than itself, so a
rollback to the previous binary always starts.

Not done in this run, and worth doing before traffic grows: per-IP rate limits on HTTP and
room opens (§8 "Abuse"; only the relay's per-socket limit and the body limit exist), and the
`deploy-server.yml` GitHub workflow on an `ubuntu-24.04-arm` runner (§8 "Build and deploy";
`deploy.sh` does the same from the Mac).

## Next: M3, the first server-hosted tables

What M3 (hosted friend tables, Android's first cross-play) needs, in order:

1. **`scopa-table`**: `HostCoordinator` as a pure state machine (`Table::handle(now_ms, Input)
   -> Vec<Output>`), ported with its Swift tests and the 26 reconnect races. Everything it
   sends already has its shape in `scopa-wire::message` (`GameMessage`, `Envelope`, `Lobby`,
   `Reaction`, `packedRecord` as raw DEFLATE), held to Swift by `golden-gen messages`.
2. **Hosted rooms in this crate**: a second actor kind beside `rooms::room::Room` that owns a
   `scopa_table::Table`, with a `select!` over its inbox and the table's next deadline (deal
   after ~10 s, bots held ~3 s, the turn clock + 3 s); `welcome.host = "srv"` listed in
   `present`, `lobby.host` the `{id: "srv", name: <owner>}` pseudo-player; `table_snapshots`
   written on SIGTERM and read on start (the restore path in `rooms::Rooms::restore` is the
   model).
3. **Identity v2**: `identities`, `sessions` (hashed bearer tokens) and guest keys, with a
   `Caller` extractor that takes either today's in-body `identity` or a bearer token;
   `POST /v2/session`; `/v2/rooms` and its socket behind the token; close codes 4000, 4001,
   4009, 4026. The `players` table becomes the account table (`created_at`, `deleted_at`,
   `merged_into`), and `identities` is backfilled with `('gc', id)` for every player.
4. **The new optional fields** in `scopa-wire`: `Lobby.owner`, `Lobby.hosted`,
   `Player.platform` (stamped by the server), and the owner's messages (`configure`, `addBot`,
   `removeBot`, `teamUp`, `start`, `playAgain`, `ready`, `goTo`), each added to Swift and to
   `golden-gen messages` first so the fixtures keep both sides honest.
5. **Seeded determinism**: round *n* dealt from `SeededGenerator(hash(seed, n))`, bot move *k*
   from `hash(seed, "bot", k)`, the `games` table storing the seed and the zstd record.
6. On the phones: iOS opens hosted rooms through a `RemoteHost` backend; Android gets an OkHttp
   socket mirroring `RelaySession` and a guest client over `scopa-wire` (re-exported through
   `scopa-mobile`, additively).
