# Scopa in Rust

The rules core of the iPhone app (`Packages/Scopa/Sources/ScopaCore`), ported to Rust for
the Android version (its app and UniFFI crates live on the `android-port` branch), and the
game server that replaces the Cloudflare Worker in `Server/`. The same seed deals the same
deck and the same bot makes the same move on both phones, so a daily deal, a duplicate deal
or a replayed record comes out the same everywhere.

## Crates

- **`scopa-rules`**: the game. Cards, rules and house rules, scoring, the bots and the
  search, the coach, the review, practice deals, the daily deal, the ladder, the score pad,
  the hand selection and the event digest. Pure: no FFI, no I/O. One module per Swift file,
  under the Swift names. Swift's standard-library randomness (`shuffle`, `next(upperBound:)`,
  `Double.random`, `randomElement`) is reproduced in `random.rs`, and Swift's tie-breaks
  (`max(by:)` keeps the first) in `swift.rs`. JSON is whatever Swift's `JSONEncoder` writes,
  older builds' quirks included.
- **`scopa-wire`**: what crosses the wire between the phones and the server, in the JSON the
  iPhone writes: `GameMessage`, `Envelope`, `Lobby` and `Reaction` (held to Swift's own
  `tests/golden/messages.json`), a table socket's frames, the ranked queue's polls, and every
  `/v1` body (held to the Worker's own answers in `tests/golden/worker-v1.json`). Serde only.
- **`scopa-server`**: the server, one binary for the Oracle Cloud ARM box: every `/v1` route
  the Worker answered, the relay tables and the ranked queue, SQLite, and the deploy kit. See
  `scopa-server/README.md` and `scopa-server/deploy/README.md`.

```sh
CARGO_BUILD_JOBS=4 cargo test
CARGO_BUILD_JOBS=4 cargo run -p scopa-server                    # the server on 127.0.0.1:8080
cargo zigbuild --release --target aarch64-unknown-linux-gnu.2.28 -p scopa-server   # for the box
```

## Golden fixtures

`scopa-rules/tests/golden/*.json` were written by Swift's own ScopaCore, and the Rust tests
must match them exactly: raw generator output, shuffled decks for every kind of table, whole
bot-against-bot games at every level and table size with every house rule (events, records,
final states and signatures), bot moves and the search's opinions to the bit, the coach,
every hand gesture, reviews, practice deals, the daily deal, the ladder, and every Codable
type's JSON, including what older builds sent and what Swift refuses.

`golden-gen/` is the SwiftPM executable that writes them. It depends on `../../Packages/Scopa`
by path and uses `@testable import`, so it is built with testing enabled. After any change
to ScopaCore that should change a fixture:

```sh
cd golden-gen
swift build -c release -Xswiftc -enable-testing
.build/release/golden-gen ../scopa-rules/tests/golden          # every fixture
.build/release/golden-gen ../scopa-rules/tests/golden games    # or only some
.build/release/golden-gen ../scopa-rules/tests/golden messages # the socket's messages, into ../scopa-wire/tests/golden
```

The Worker's answers in `scopa-wire/tests/golden/worker-v1.json` are recorded from the
Worker's own code (run from the repository root, it changes nothing in `Server/`):

```sh
node --experimental-strip-types Rust/scopa-server/tests/parity/record-worker.ts
```

Swift writes dictionaries keyed by an enum (`RoundScore`'s three) in hash order, which changes
from one launch to the next, so regenerated fixtures differ in that order alone; the tests
compare JSON by meaning, not by bytes.
